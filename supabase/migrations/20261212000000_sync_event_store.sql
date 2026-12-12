-- ComicShelf optional sync event store.
-- Apply only after reviewing the project-specific Supabase Auth configuration.
-- The client receives no UPDATE/DELETE privileges on immutable sync events.

create table if not exists public.sync_devices (
  user_id uuid not null references auth.users(id) on delete cascade,
  id uuid not null,
  label text not null default 'ComicShelf device',
  platform text not null check (platform in ('android', 'ios', 'macos', 'windows', 'linux', 'web', 'unknown')),
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  primary key (user_id, id)
);

create table if not exists public.sync_events (
  server_revision bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  device_id uuid not null,
  event_id uuid not null,
  entity_type text not null check (
    entity_type in (
      'library_series',
      'library_issue',
      'category',
      'series_state',
      'issue_state',
      'read_session',
      'bookmark',
      'personal_list',
      'personal_list_entry',
      'metadata_override',
      'setting'
    )
  ),
  entity_id text not null,
  operation text not null check (operation in ('upsert', 'delete')),
  payload jsonb not null default '{}'::jsonb,
  schema_version integer not null check (schema_version > 0),
  created_at timestamptz not null default now(),
  constraint sync_events_idempotent unique (user_id, event_id),
  constraint sync_events_device_owner
    foreign key (user_id, device_id)
    references public.sync_devices(user_id, id)
    on delete cascade,
  constraint sync_events_payload_size
    check (pg_column_size(payload) <= 262144)
);

create index if not exists sync_events_user_revision
  on public.sync_events(user_id, server_revision);

create index if not exists sync_events_user_entity
  on public.sync_events(user_id, entity_type, entity_id);

alter table public.sync_devices enable row level security;
alter table public.sync_events enable row level security;

revoke all on table public.sync_devices from anon, authenticated;
revoke all on table public.sync_events from anon, authenticated;

grant select on table public.sync_devices to authenticated;
grant insert (user_id, id, label, platform)
  on table public.sync_devices to authenticated;
grant update (label, platform)
  on table public.sync_devices to authenticated;
grant select on table public.sync_events to authenticated;
grant insert (
  user_id, device_id, event_id, entity_type, entity_id,
  operation, payload, schema_version
) on table public.sync_events to authenticated;

create policy "Users can read their own sync devices"
  on public.sync_devices for select
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "Users can register their own sync devices"
  on public.sync_devices for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

create policy "Users can update their own sync devices"
  on public.sync_devices for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "Users can read their own sync events"
  on public.sync_events for select
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "Users can append their own sync events"
  on public.sync_events for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

-- Intentionally no UPDATE or DELETE policies/grants for sync_events.
