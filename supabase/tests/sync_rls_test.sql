begin;

create extension if not exists pgtap with schema extensions;
select plan(7);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password,
  email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
  created_at, updated_at
) values
  (
    '00000000-0000-0000-0000-000000000000',
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    'authenticated',
    'authenticated',
    'sync-owner-a@example.test',
    '',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{}'::jsonb,
    now(),
    now()
  ),
  (
    '00000000-0000-0000-0000-000000000000',
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
    'authenticated',
    'authenticated',
    'sync-owner-b@example.test',
    '',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{}'::jsonb,
    now(),
    now()
  );

insert into public.devices (user_id, id, label, platform) values
  (
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    '11111111-1111-4111-8111-111111111111',
    'Owner A phone',
    'android'
  ),
  (
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
    '22222222-2222-4222-8222-222222222222',
    'Owner B phone',
    'android'
  );

insert into public.sync_events (
  user_id, device_id, event_id, entity_type, entity_id,
  operation, payload, schema_version
) values
  (
    'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    '11111111-1111-4111-8111-111111111111',
    '33333333-3333-4333-8333-333333333333',
    'bookmark',
    'bookmark-a',
    'upsert',
    '{"pageIndex":4}'::jsonb,
    1
  ),
  (
    'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
    '22222222-2222-4222-8222-222222222222',
    '44444444-4444-4444-8444-444444444444',
    'bookmark',
    'bookmark-b',
    'upsert',
    '{"pageIndex":8}'::jsonb,
    1
  );

set local role authenticated;
select set_config(
  'request.jwt.claim.sub',
  'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  true
);
select set_config('request.jwt.claim.role', 'authenticated', true);

select is(
  (select count(*)::integer from public.devices),
  1,
  'owner A sees only owner A device'
);

select is(
  (select count(*)::integer from public.sync_events),
  1,
  'owner A sees only owner A events'
);

select lives_ok(
  $$
    select public.push_sync_events(
      '11111111-1111-4111-8111-111111111111',
      '[{
        "eventId":"55555555-5555-4555-8555-555555555555",
        "deviceId":"11111111-1111-4111-8111-111111111111",
        "entityType":"bookmark",
        "entityId":"bookmark-a-2",
        "operation":"upsert",
        "payload":{"pageIndex":5},
        "schemaVersion":1
      }]'::jsonb
    )
  $$,
  'owner A can append through the authenticated transport RPC'
);

select lives_ok(
  $$
    select public.push_sync_events(
      '11111111-1111-4111-8111-111111111111',
      '[{
        "eventId":"77777777-7777-4777-8777-777777777777",
        "deviceId":"11111111-1111-4111-8111-111111111111",
        "entityType":"reading_list_revision",
        "entityId":"event-order-1",
        "operation":"upsert",
        "payload":{"revision":1,"items":[]},
        "schemaVersion":1
      }]'::jsonb
    )
  $$,
  'owner A can append a revisioned reading-list snapshot through the RPC'
);

select throws_ok(
  $$
    select public.push_sync_events(
      '22222222-2222-4222-8222-222222222222',
      '[{
        "eventId":"66666666-6666-4666-8666-666666666666",
        "deviceId":"22222222-2222-4222-8222-222222222222",
        "entityType":"bookmark",
        "entityId":"forged-bookmark",
        "operation":"upsert",
        "payload":{},
        "schemaVersion":1
      }]'::jsonb
    )
  $$,
  '42501',
  null,
  'owner A cannot append using owner B device'
);

select throws_ok(
  $$
    update public.sync_events
    set payload = '{"changed":true}'::jsonb
    where event_id = '33333333-3333-4333-8333-333333333333'
  $$,
  '42501',
  null,
  'clients cannot update accepted immutable events'
);

reset role;
set local role authenticated;
select set_config(
  'request.jwt.claim.sub',
  'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
  true
);
select set_config('request.jwt.claim.role', 'authenticated', true);

select is(
  (select count(*)::integer from public.sync_events),
  1,
  'owner B sees only owner B events'
);

select * from finish();
rollback;
