begin;

create extension if not exists pgtap with schema extensions;
select plan(4);

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password,
  email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
  created_at, updated_at
) values (
  '00000000-0000-0000-0000-000000000000',
  'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  'authenticated',
  'authenticated',
  'transport-owner@example.test',
  '',
  now(),
  '{"provider":"email","providers":["email"]}'::jsonb,
  '{}'::jsonb,
  now(),
  now()
);

insert into public.devices (user_id, id, label, platform) values (
  'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  '11111111-1111-4111-8111-111111111111',
  'Transport test device',
  'android'
);

set local role authenticated;
select set_config(
  'request.jwt.claim.sub',
  'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  true
);
select set_config('request.jwt.claim.role', 'authenticated', true);

select is(
  public.push_sync_events(
    '11111111-1111-4111-8111-111111111111',
    '[{
      "eventId":"22222222-2222-4222-8222-222222222222",
      "deviceId":"11111111-1111-4111-8111-111111111111",
      "entityType":"comic_bookmark",
      "entityId":"fingerprint:abc",
      "operation":"upsert",
      "payload":{"pageIndex":7},
      "createdAt":"2026-12-14T12:00:00Z",
      "schemaVersion":1
    }]'::jsonb
  ),
  1,
  'push appends one event for the registered device'
);

select is(
  public.push_sync_events(
    '11111111-1111-4111-8111-111111111111',
    '[{
      "eventId":"22222222-2222-4222-8222-222222222222",
      "deviceId":"11111111-1111-4111-8111-111111111111",
      "entityType":"comic_bookmark",
      "entityId":"fingerprint:abc",
      "operation":"upsert",
      "payload":{"pageIndex":7},
      "createdAt":"2026-12-14T12:00:00Z",
      "schemaVersion":1
    }]'::jsonb
  ),
  0,
  'replayed event IDs are idempotently ignored'
);

select is(
  jsonb_array_length(
    public.pull_sync_events(
      '11111111-1111-4111-8111-111111111111',
      0,
      50
    )->'events'
  ),
  1,
  'pull returns the event in a bounded page'
);

select throws_ok(
  $$select public.pull_sync_events(
    '11111111-1111-4111-8111-111111111111', 0, 101
  )$$,
  '22023',
  null,
  'pull rejects a page limit above the hard maximum'
);

select * from finish();
rollback;
