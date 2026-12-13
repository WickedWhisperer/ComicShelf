-- Bounded, authenticated transport primitives for the append-only sync log.
-- Client calls these RPCs with its user JWT. No service-role credential is needed.
-- Pull cursors are returned to the client; the client persists the cursor in the
-- same SQLite transaction as remote event application. A failed local apply can
-- therefore safely retry the same page.

create or replace function public.push_sync_events(
  p_device_id uuid,
  p_events jsonb
)
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user_id uuid := auth.uid();
  v_count integer := 0;
begin
  if v_user_id is null then
    raise exception 'authentication_required' using errcode = '28000';
  end if;

  if p_device_id is null
     or jsonb_typeof(p_events) is distinct from 'array' then
    raise exception 'invalid_sync_batch' using errcode = '22023';
  end if;

  if jsonb_array_length(p_events) < 1
     or jsonb_array_length(p_events) > 50 then
    raise exception 'invalid_sync_batch' using errcode = '22023';
  end if;

  -- Serialize per-user pushes and pulls so a page cursor cannot skip an
  -- earlier identity value that is still uncommitted in another transaction.
  perform pg_advisory_xact_lock(hashtextextended(v_user_id::text, 0));

  if not exists (
    select 1 from public.devices d
    where d.user_id = v_user_id and d.id = p_device_id
  ) then
    raise exception 'device_not_registered' using errcode = '42501';
  end if;

  if exists (
    select 1
    from jsonb_array_elements(p_events) e(value)
    where jsonb_typeof(e.value) is distinct from 'object'
       or e.value->>'deviceId' is distinct from p_device_id::text
       or nullif(e.value->>'eventId', '') is null
       or nullif(e.value->>'entityType', '') is null
       or nullif(e.value->>'entityId', '') is null
       or (e.value->>'operation' is distinct from 'upsert'
        and e.value->>'operation' is distinct from 'delete')
       or jsonb_typeof(e.value->'payload') is distinct from 'object'
       or (e.value->>'operation' = 'delete' and e.value->'payload' <> '{}'::jsonb)
       or coalesce((e.value->>'schemaVersion')::integer, 0) < 1
       or pg_column_size(e.value->'payload') > 262144
  ) then
    raise exception 'invalid_sync_event' using errcode = '22023';
  end if;

  insert into public.sync_events (
    user_id, device_id, event_id, entity_type, entity_id,
    operation, payload, schema_version, created_at
  )
  select
    v_user_id,
    p_device_id,
    e."eventId",
    e."entityType",
    e."entityId",
    e.operation,
    e.payload,
    e."schemaVersion",
    coalesce(e."createdAt", now())
  from jsonb_to_recordset(p_events) as e(
    "eventId" uuid,
    "deviceId" uuid,
    "entityType" text,
    "entityId" text,
    operation text,
    payload jsonb,
    "createdAt" timestamptz,
    "schemaVersion" integer
  )
  on conflict (user_id, event_id) do nothing;

  get diagnostics v_count = row_count;

  update public.devices
  set last_seen_at = now()
  where user_id = v_user_id and id = p_device_id;

  return v_count;
end;
$$;

create or replace function public.pull_sync_events(
  p_device_id uuid,
  p_after_revision bigint,
  p_limit integer default 50
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user_id uuid := auth.uid();
  v_events jsonb;
  v_next_cursor bigint;
begin
  if v_user_id is null then
    raise exception 'authentication_required' using errcode = '28000';
  end if;

  if p_device_id is null
     or p_after_revision is null
     or p_after_revision < 0
     or p_limit is null
     or p_limit < 1
     or p_limit > 100 then
    raise exception 'invalid_sync_cursor_or_limit' using errcode = '22023';
  end if;

  -- Wait for any in-flight push by this user before choosing a high-water mark.
  perform pg_advisory_xact_lock(hashtextextended(v_user_id::text, 0));

  if not exists (
    select 1 from public.devices d
    where d.user_id = v_user_id and d.id = p_device_id
  ) then
    raise exception 'device_not_registered' using errcode = '42501';
  end if;

  with page as (
    select
      server_revision,
      event_id,
      device_id,
      entity_type,
      entity_id,
      operation,
      payload,
      schema_version,
      created_at
    from public.sync_events
    where user_id = v_user_id
      and server_revision > p_after_revision
    order by server_revision asc
    limit p_limit
  )
  select
    coalesce(
      jsonb_agg(
        jsonb_build_object(
          'serverRevision', server_revision,
          'eventId', event_id,
          'deviceId', device_id,
          'entityType', entity_type,
          'entityId', entity_id,
          'operation', operation,
          'payload', payload,
          'schemaVersion', schema_version,
          'createdAt', created_at
        ) order by server_revision
      ),
      '[]'::jsonb
    ),
    coalesce(max(server_revision), p_after_revision)
  into v_events, v_next_cursor
  from page;

  update public.devices
  set last_seen_at = now()
  where user_id = v_user_id and id = p_device_id;

  return jsonb_build_object(
    'events', v_events,
    'nextCursor', v_next_cursor
  );
end;
$$;

-- Force authenticated clients through the serialized RPC; direct table inserts could
-- otherwise bypass per-user cursor serialization and idempotent batch validation.
revoke insert on table public.sync_events from authenticated;
revoke insert (
  user_id, device_id, event_id, entity_type, entity_id,
  operation, payload, schema_version
) on table public.sync_events from authenticated;

revoke all on function public.push_sync_events(uuid, jsonb) from public, anon;
revoke all on function public.pull_sync_events(uuid, bigint, integer) from public, anon;
grant execute on function public.push_sync_events(uuid, jsonb) to authenticated;
grant execute on function public.pull_sync_events(uuid, bigint, integer) to authenticated;

comment on function public.push_sync_events(uuid, jsonb) is
  'Append up to 50 idempotent sync events for the authenticated user and registered device.';
comment on function public.pull_sync_events(uuid, bigint, integer) is
  'Return a bounded page of the authenticated user event log after a server revision; client commits nextCursor atomically with local application.';
