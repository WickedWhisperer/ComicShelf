-- Keep the append-only event store aligned with the current typed client
-- payload registry. Legacy entity labels remain accepted for stored events.
alter table public.sync_events
  drop constraint if exists sync_events_entity_type_check;

alter table public.sync_events
  add constraint sync_events_entity_type_check
  check (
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
      'setting',
      'library_category',
      'user_series_state',
      'user_issue_state',
      'reading_list',
      'reading_list_item',
      'reading_list_revision',
      'comic_bookmark'
    )
  );
