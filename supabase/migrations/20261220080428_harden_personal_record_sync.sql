-- Stage 9.3.2. Preserve the six-argument RPC and the legacy receipt rows.
-- A receipt without an independently recorded request is not proof of a retry.
create schema bunly_sync_private;
revoke all on schema bunly_sync_private from public, anon, authenticated;
grant usage on schema bunly_sync_private to authenticated;

revoke insert, update, delete, truncate on public.sync_operation_receipts
  from public, anon, authenticated;
drop policy own_insert on public.sync_operation_receipts;

-- Bind the first valid request, including a conflict, to its operation UUID.
-- Keep request bodies out of the Data API. Legacy receipts stay unbound.
create table bunly_sync_private.requests (
  user_id uuid not null references auth.users(id) on delete cascade,
  operation_id uuid not null,
  entity_table text not null,
  record_id uuid not null,
  base_revision bigint not null check (base_revision >= 0),
  is_delete boolean not null,
  payload jsonb not null,
  primary key (user_id, operation_id)
);
alter table bunly_sync_private.requests enable row level security;
revoke all on bunly_sync_private.requests from public, anon, authenticated;
grant select (user_id, operation_id) on bunly_sync_private.requests to authenticated;
create policy own_binding on bunly_sync_private.requests for select to authenticated
  using (user_id = (select auth.uid()));
create index sync_receipts_record_idx
  on public.sync_operation_receipts (user_id, entity_table, record_id);

-- Read content, revision and tombstone from one snapshot. A hard-deleted legacy
-- record can have a revision and deleted_at but no remaining business row.
create function public.bunly_read_personal_records(
  p_entity_table text,
  p_record_id text default null,
  p_after_record_id text default null,
  p_limit integer default 500
) returns table(record_id text, revision bigint, deleted_at timestamptz, server_record jsonb)
language plpgsql stable security invoker set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_id text := p_record_id::uuid::text;
  v_after text := p_after_record_id::uuid::text;
begin
  if v_uid is null then
    raise exception 'unauthenticated' using errcode = '42501';
  end if;
  if p_entity_table is null or p_entity_table not in ('profiles','notes','saved_grammar','progress')
     or p_limit is null or p_limit not between 1 and 500
     or (v_id is not null and v_after is not null) then
    raise exception 'invalid_input' using errcode = '22023';
  end if;

  return query
  select r.record_id, r.revision, r.deleted_at,
    case r.entity_table
      when 'profiles' then (select to_jsonb(p) from public.profiles p where p.user_id = v_uid and p.user_id::text = r.record_id)
      when 'notes' then (select to_jsonb(n) from public.notes n where n.user_id = v_uid and n.id = r.record_id::uuid)
      when 'saved_grammar' then (select to_jsonb(s) from public.saved_grammar s where s.user_id = v_uid and s.grammar_id = r.record_id::uuid)
      when 'progress' then (select to_jsonb(g) from public.progress g where g.user_id = v_uid and g.grammar_id = r.record_id::uuid)
    end
  from public.record_revisions r
  where r.user_id = v_uid and r.entity_table = p_entity_table
    and (v_id is null or r.record_id = v_id)
    and (v_after is null or r.record_id > v_after)
  order by r.record_id
  limit p_limit;
end;
$$;
revoke all on function public.bunly_read_personal_records(text,text,text,integer) from public, anon, authenticated;
grant execute on function public.bunly_read_personal_records(text,text,text,integer) to authenticated;

-- Old Flutter clients still use table writes. Serialize them with the RPC and
-- fence each record once a verified RPC write succeeds. Never wait for an
-- advisory lock while the legacy UPDATE/DELETE may already hold a row lock.
create function bunly_sync_private.guard_legacy_write() returns trigger
language plpgsql security invoker set search_path = '' as $$
declare
  v_row jsonb;
  v_key text;
  v_id text;
  v_uid uuid;
begin
  if current_user = 'authenticated' then
    v_key := case tg_table_name when 'notes' then 'id' when 'profiles' then 'user_id' else 'grammar_id' end;
    v_row := case when tg_op = 'DELETE' then to_jsonb(old) else to_jsonb(new) end;
    v_uid := auth.uid();
    v_id := v_row->>v_key;
    if v_uid is null or (v_row->>'user_id')::uuid is distinct from v_uid
       or (tg_op = 'UPDATE' and (old.user_id <> v_uid or to_jsonb(old)->>v_key is distinct from v_id)) then
      raise exception 'invalid_record_owner_or_key' using errcode = '42501';
    end if;
    if not pg_try_advisory_xact_lock(hashtextextended('sync:' || v_uid::text || ':' || tg_table_name || ':' || v_id, 0)) then
      raise exception 'record_busy' using errcode = '40001';
    end if;
    if exists (
      select 1 from public.sync_operation_receipts r
      join bunly_sync_private.requests b using (user_id, operation_id)
      where r.user_id = v_uid and r.entity_table = tg_table_name and r.record_id = v_id
    ) then
      raise exception 'sync_rpc_required' using errcode = '42501';
    end if;
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;
revoke all on function bunly_sync_private.guard_legacy_write() from public, anon, authenticated;

do $$
declare
  t text;
begin
  foreach t in array array['profiles','notes','saved_grammar','progress'] loop
    execute format('create trigger guard_legacy_write before insert or update or delete on public.%I
                    for each row execute function bunly_sync_private.guard_legacy_write()', t);
  end loop;
end;
$$;

-- Only this non-exposed function writes bindings and receipts. Derive the owner
-- from the session, restrict every business write and never accept a caller UID.
create function bunly_sync_private.apply_record(
  p_operation_id uuid, p_entity_table text, p_record_id text,
  p_base_revision bigint, p_delete boolean, p_payload jsonb
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_id uuid;
  v_request bunly_sync_private.requests%rowtype;
  v_receipt public.sync_operation_receipts%rowtype;
  v_revision bigint;
  v_deleted timestamptz;
  v_record jsonb;
  v_result jsonb;
begin
  if v_uid is null then
    raise exception 'unauthenticated' using errcode = '42501';
  end if;
  if p_operation_id is null or p_entity_table is null
     or p_entity_table not in ('profiles','notes','saved_grammar','progress')
     or p_record_id is null or p_base_revision is null or p_base_revision < 0
     or p_delete is null or jsonb_typeof(p_payload) is distinct from 'object' then
    raise exception 'invalid_input' using errcode = '22023';
  end if;
  v_id := p_record_id::uuid;
  if p_entity_table = 'profiles' and v_id <> v_uid then
    raise exception 'forbidden_profile_owner' using errcode = '42501';
  end if;

  -- Serialize same-ID requests even when they name two different records.
  perform pg_advisory_xact_lock(hashtextextended('op:' || v_uid::text || ':' || p_operation_id::text, 0));
  select * into v_request from bunly_sync_private.requests
    where user_id = v_uid and operation_id = p_operation_id;
  if found and (v_request.entity_table, v_request.record_id, v_request.base_revision,
                v_request.is_delete, v_request.payload)
       is distinct from (p_entity_table, v_id, p_base_revision, p_delete, p_payload) then
    return jsonb_build_object('status', 'operation_mismatch');
  end if;

  select * into v_receipt from public.sync_operation_receipts
    where user_id = v_uid and operation_id = p_operation_id;
  if found then
    if v_request.operation_id is null then
      return jsonb_build_object('status','legacy_receipt_unverified');
    end if;
    return jsonb_build_object('status','duplicate_ack','revision',v_receipt.resulting_revision,
                              'record',v_receipt.response_payload);
  end if;

  if p_delete and p_entity_table in ('profiles','progress') then
    raise exception 'delete_not_supported' using errcode = '22023';
  end if;
  if p_delete or p_entity_table = 'saved_grammar' then
    if p_payload <> '{}'::jsonb then raise exception 'invalid_input' using errcode = '22023'; end if;
  elsif p_entity_table = 'notes' then
    if p_payload - array['grammar_id','content'] <> '{}'::jsonb
       or jsonb_typeof(p_payload->'grammar_id') is distinct from 'string'
       or jsonb_typeof(p_payload->'content') is distinct from 'string'
       or char_length(btrim(p_payload->>'content')) not between 1 and 2000 then
      raise exception 'invalid_input' using errcode = '22023';
    end if;
    perform (p_payload->>'grammar_id')::uuid;
  elsif p_entity_table = 'progress' then
    if p_payload - 'status' <> '{}'::jsonb or p_payload->>'status' is null
       or p_payload->>'status' not in ('new','learning','review','mastered') then
      raise exception 'invalid_input' using errcode = '22023';
    end if;
  else
    if p_payload - array['display_name','jlpt_level','goal','daily_minutes'] <> '{}'::jsonb
       or jsonb_typeof(p_payload->'display_name') is distinct from 'string'
       or jsonb_typeof(p_payload->'goal') is distinct from 'string'
       or jsonb_typeof(p_payload->'daily_minutes') is distinct from 'number'
       or char_length(p_payload->>'display_name') > 100 or char_length(p_payload->>'goal') > 500
       or p_payload->>'jlpt_level' is null or p_payload->>'jlpt_level' not in ('N4','N5')
       or (p_payload->>'daily_minutes')::integer not between 1 and 1440 then
      raise exception 'invalid_input' using errcode = '22023';
    end if;
  end if;

  perform pg_advisory_xact_lock(hashtextextended('sync:' || v_uid::text || ':' || p_entity_table || ':' || v_id::text, 0));
  select s.revision, s.deleted_at, s.server_record into v_revision, v_deleted, v_record
    from public.bunly_read_personal_records(p_entity_table, v_id::text) s;
  if not found then v_revision := 0; end if;

  if v_request.operation_id is null then
    insert into bunly_sync_private.requests
      (user_id, operation_id, entity_table, record_id, base_revision, is_delete, payload)
    values (v_uid, p_operation_id, p_entity_table, v_id, p_base_revision, p_delete, p_payload);
  end if;

  -- A prior binding without a receipt means conflict. Replays may refresh
  -- the comparison but must never apply an old decision as revisions advance.
  -- Keeping text after deletion requires a new note ID.
  if v_request.operation_id is not null or p_base_revision <> v_revision or
     (p_entity_table = 'notes' and v_deleted is not null) then
    return jsonb_build_object('status','conflict','current_revision',v_revision,
                              'server_record',v_record,'deleted_at',v_deleted);
  end if;

  if p_entity_table = 'notes' then
    if p_delete then
      update public.notes n set deleted_at = clock_timestamp()
        where n.id = v_id and n.user_id = v_uid and v_revision > 0
        returning to_jsonb(n) into v_result;
      if not found then raise exception 'note_not_found' using errcode = '22023'; end if;
    elsif v_revision = 0 then
      insert into public.notes as n (id, user_id, grammar_id, content)
        values (v_id, v_uid, (p_payload->>'grammar_id')::uuid, p_payload->>'content')
        on conflict (id) do nothing returning to_jsonb(n) into v_result;
      if not found then raise exception 'note_id_unavailable' using errcode = '42501'; end if;
    else
      update public.notes n
        set grammar_id = (p_payload->>'grammar_id')::uuid, content = p_payload->>'content'
        where n.id = v_id and n.user_id = v_uid and n.deleted_at is null
        returning to_jsonb(n) into v_result;
    end if;
  elsif p_entity_table = 'profiles' then
    insert into public.profiles as p (user_id, display_name, jlpt_level, goal, daily_minutes)
    values (v_uid, p_payload->>'display_name', p_payload->>'jlpt_level',
            p_payload->>'goal', (p_payload->>'daily_minutes')::integer)
    on conflict (user_id) do update set
      display_name = excluded.display_name, jlpt_level = excluded.jlpt_level,
      goal = excluded.goal, daily_minutes = excluded.daily_minutes
    where p.user_id = v_uid and v_revision > 0
    returning to_jsonb(p) into v_result;
  elsif p_entity_table = 'saved_grammar' then
    insert into public.saved_grammar as s (user_id, grammar_id, deleted_at)
    values (v_uid, v_id, case when p_delete then clock_timestamp() end)
    on conflict (user_id, grammar_id) do update set deleted_at = excluded.deleted_at
    where s.user_id = v_uid and v_revision > 0
    returning to_jsonb(s) into v_result;
  else
    insert into public.progress as g (user_id, grammar_id, status)
    values (v_uid, v_id, p_payload->>'status')
    on conflict (user_id, grammar_id) do update set status = excluded.status
    where g.user_id = v_uid and v_revision > 0
    returning to_jsonb(g) into v_result;
  end if;

  -- The existing revision trigger is the sole incrementer. Roll back the
  -- entire transaction if the write and its revision cannot be paired.
  select r.revision into v_revision
    from public.record_revisions r
    where r.user_id = v_uid and r.entity_table = p_entity_table
      and r.record_id = v_id::text and r.revision = p_base_revision + 1;
  if v_result is null or v_revision is null then
    raise exception 'revision_inconsistent' using errcode = '40001';
  end if;
  insert into public.sync_operation_receipts
    (user_id, operation_id, entity_table, record_id, resulting_revision, response_payload)
  values (v_uid, p_operation_id, p_entity_table, v_id::text, v_revision, v_result);
  return jsonb_build_object('status','applied','revision',v_revision,'record',v_result);
end;
$$;
revoke all on function bunly_sync_private.apply_record(uuid,text,text,bigint,boolean,jsonb)
  from public, anon, authenticated;
grant execute on function bunly_sync_private.apply_record(uuid,text,text,bigint,boolean,jsonb)
  to authenticated;

create or replace function public.bunly_sync_personal_record(
  p_operation_id uuid, p_entity_table text, p_record_id text, p_base_revision bigint,
  p_delete boolean default false, p_payload jsonb default '{}'::jsonb
) returns jsonb
language sql security invoker set search_path = '' as $$
  select bunly_sync_private.apply_record(
    p_operation_id, p_entity_table, p_record_id, p_base_revision, p_delete, p_payload
  );
$$;
revoke all on function public.bunly_sync_personal_record(uuid,text,text,bigint,boolean,jsonb)
  from public, anon, authenticated;
grant execute on function public.bunly_sync_personal_record(uuid,text,text,bigint,boolean,jsonb)
  to authenticated;
