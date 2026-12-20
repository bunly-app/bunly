begin;
create extension if not exists pgtap with schema extensions;
select no_plan();

insert into auth.users (id, email) values
  ('23000000-0000-0000-0000-000000000001','sync-a@example.test'),
  ('23000000-0000-0000-0000-000000000002','sync-b@example.test');

-- A pre-migration receipt has no trusted binding. Never infer the original
-- mutation from what the record happens to look like today.
insert into public.sync_operation_receipts
  (user_id, operation_id, entity_table, record_id, resulting_revision, response_payload)
values ('23000000-0000-0000-0000-000000000001','43000000-0000-0000-0000-000000000099',
        'notes','33000000-0000-0000-0000-00000000000a',1,'{}');

select ok(not has_function_privilege('anon',
  'public.bunly_read_personal_records(text,text,text,integer)','EXECUTE'), 'anonymous users cannot pull');
select ok(not has_function_privilege('anon',
  'bunly_sync_private.apply_record(uuid,text,text,bigint,boolean,jsonb)','EXECUTE'), 'anonymous users cannot apply');
select ok(not has_table_privilege('authenticated','public.sync_operation_receipts','INSERT'),
          'clients cannot manufacture receipts');
select ok(not has_column_privilege('authenticated','bunly_sync_private.requests','payload','SELECT'),
          'request bodies stay private');

set local role authenticated;
select set_config('request.jwt.claims','{}',true);
select throws_ok($$select * from public.bunly_read_personal_records('notes')$$,
  '42501','unauthenticated','reading requires an owner');
select throws_ok($$select public.bunly_sync_personal_record(gen_random_uuid(),'notes',
  '33000000-0000-0000-0000-00000000000a',0)$$,
  '42501','unauthenticated','writing requires an owner');

select set_config('request.jwt.claims','{"sub":"23000000-0000-0000-0000-000000000001"}',true);
select throws_ok($$insert into public.sync_operation_receipts
  (user_id,operation_id,entity_table,record_id,resulting_revision,response_payload)
  values(auth.uid(),gen_random_uuid(),'notes','n',1,'{}')$$, '42501', null,
  'even the owner cannot insert a receipt');
select is(public.bunly_sync_personal_record('43000000-0000-0000-0000-000000000099',
  'notes','33000000-0000-0000-0000-00000000000a',0,false,
  '{"grammar_id":"10000000-0000-0000-0000-000000000001","content":"draft"}')->>'status',
  'legacy_receipt_unverified','an unbound receipt never acknowledges a new request');

-- Short helper for the same note. Always executes with the caller's privileges.
reset role;
create function pg_temp.save_note(op int, base bigint, body text, deletion boolean default false)
returns jsonb language sql security invoker as $$
  select public.bunly_sync_personal_record(
    ('43000000-0000-0000-0000-' || lpad(op::text,12,'0'))::uuid,
    'notes','33000000-0000-0000-0000-00000000000a',base,deletion,
    case when deletion then '{}'::jsonb else
      jsonb_build_object('grammar_id','10000000-0000-0000-0000-000000000001','content',body) end);
$$;
set local role authenticated;

select is(public.bunly_sync_personal_record('43000000-0000-0000-0000-000000000001',
  'notes','33000000-0000-0000-0000-00000000000A',0,false,
  '{"content":"draft","grammar_id":"10000000-0000-0000-0000-000000000001"}')->>'status',
  'applied','canonicalize the record UUID before locking and looking up revisions');
select is(pg_temp.save_note(1,0,'draft')->>'status','duplicate_ack',
          'same request with reordered JSON and canonical UUID is a replay');
select is(pg_temp.save_note(1,0,'changed')->>'status','operation_mismatch','reject altered content');
select is(pg_temp.save_note(1,1,'draft')->>'status','operation_mismatch','reject an altered base');
select is(pg_temp.save_note(1,0,null,true)->>'status','operation_mismatch','reject altered delete flag');
select is(public.bunly_sync_personal_record('43000000-0000-0000-0000-000000000001',
  'saved_grammar','10000000-0000-0000-0000-000000000001',0)->>'status',
  'operation_mismatch','same ID cannot acknowledge another entity');
select is((select revision from public.bunly_read_personal_records('notes')),1::bigint,
          'neither a duplicate nor a mismatch advances the revision');
select throws_ok($$update public.notes set content='legacy update'$$,
  '42501','sync_rpc_required','legacy update cannot overwrite an RPC-managed note');
select throws_ok($$delete from public.notes$$,
  '42501','sync_rpc_required','legacy delete cannot remove an RPC-managed note');
select throws_ok($$update public.notes set id=gen_random_uuid()$$,
  '42501',null,'changing a record ID cannot bypass the write guard');

select is(pg_temp.save_note(8,2,'future')->>'status','conflict','unobserved base cannot be applied');
select is(pg_temp.save_note(2,1,'A')->>'revision','2','first editor saves revision 2');
select is(pg_temp.save_note(8,2,'future')->>'status','conflict',
          'replaying a rejected intent cannot apply it when the base later matches');
select is(pg_temp.save_note(3,1,'B')->>'status','conflict','second editor must review');
select is(pg_temp.save_note(3,1,'B')->>'current_revision','2','conflict carries the actual revision');
select is(pg_temp.save_note(3,1,'B')#>>'{server_record,content}','A','conflict carries matching content');
select is(pg_temp.save_note(3,2,'B')->>'status','operation_mismatch','a decision needs a new UUID');
select is(pg_temp.save_note(4,2,'B')->>'revision','3','explicit decision uses the version just read');
select is(pg_temp.save_note(1,0,'draft')->>'revision','1','delayed replay returns its original receipt');
select is((select server_record->>'content' from public.bunly_read_personal_records('notes',
  '33000000-0000-0000-0000-00000000000A')),'B','delayed replay did not replace current content');
select is(pg_temp.save_note(5,3,null,true)->>'revision','4','soft delete increments once');
select is(pg_temp.save_note(5,3,null,true)->>'status','duplicate_ack','delete replay is idempotent');
select is(pg_temp.save_note(6,3,'stale')->>'status','conflict','edit against stale tombstone base fails');
select is(pg_temp.save_note(7,4,'revive')->>'status','conflict','current revision cannot revive a note');
select is(pg_temp.save_note(9,4,null,true)->>'status','conflict',
          'a new decision against an already deleted note does not bump its revision');
select ok((select revision=4 and deleted_at is not null and
  deleted_at=(server_record->>'deleted_at')::timestamptz from public.bunly_read_personal_records('notes')),
  'pull returns tombstone and revision from the same snapshot');
select is((select count(*)::int from public.sync_operation_receipts),5,
          'four acknowledged mutations plus the unverified legacy receipt only');

-- Other personal entities retain their own keys, revisions and deletion rules.
select is(public.bunly_sync_personal_record(gen_random_uuid(),'profiles',auth.uid()::text,1,false,
  '{"display_name":"A","jlpt_level":"N4","goal":"read","daily_minutes":20}')->>'revision',
  '2','signup profile starts at revision 1');
select throws_ok($$select public.bunly_sync_personal_record(gen_random_uuid(),'profiles',
  auth.uid()::text,2,false,'{"goal":"partial"}')$$, '22023','invalid_input',
  'partial profiles cannot erase omitted fields');
select is((select server_record->>'display_name' from public.bunly_read_personal_records('profiles')),
  'A','partial input did not change the profile');
select throws_ok($$select public.bunly_sync_personal_record(gen_random_uuid(),'progress',
  '10000000-0000-0000-0000-000000000001',0,true)$$,'22023','delete_not_supported',
  'progress is not deletable');
select is(public.bunly_sync_personal_record(gen_random_uuid(),'progress',
  '10000000-0000-0000-0000-000000000001',0,false,'{"status":"learning"}')->>'status',
  'applied','progress accepts a valid status');
select is(public.bunly_sync_personal_record(gen_random_uuid(),'progress',
  '10000000-0000-0000-0000-000000000001',0,false,'{"status":"review"}')->>'status',
  'conflict','progress also checks the base revision');
select is(public.bunly_sync_personal_record(gen_random_uuid(),'saved_grammar',
  '10000000-0000-0000-0000-000000000001',0)->>'revision','1','save grammar');
select is(public.bunly_sync_personal_record(gen_random_uuid(),'saved_grammar',
  '10000000-0000-0000-0000-000000000001',1,true)->>'revision','2','unsave grammar');
select is(public.bunly_sync_personal_record(gen_random_uuid(),'saved_grammar',
  '10000000-0000-0000-0000-000000000001',2)->>'revision','3','explicit re-save is allowed');
select is(public.bunly_sync_personal_record(gen_random_uuid(),'saved_grammar',
  '10000000-0000-0000-0000-000000000002',0)->>'revision','1','second independent grammar ID');
select is((select record_id from public.bunly_read_personal_records('saved_grammar',null,null,1)),
  '10000000-0000-0000-0000-000000000001','first page is stable');
select is((select record_id from public.bunly_read_personal_records('saved_grammar',null,
  '10000000-0000-0000-0000-000000000001',1)), '10000000-0000-0000-0000-000000000002',
  'next page excludes its cursor');
select throws_ok($$select * from public.bunly_read_personal_records('notes',null,null,501)$$,
  '22023','invalid_input','page size is bounded');
select throws_ok($$select public.bunly_sync_personal_record(gen_random_uuid(),'practice_attempts',
  '10000000-0000-0000-0000-000000000001',0)$$, '22023','invalid_input',
  'attempts cannot use the mutable record API');
select throws_ok($$select public.bunly_sync_personal_record(gen_random_uuid(),'notes',
  '33000000-0000-0000-0000-00000000000a',4,false,
  '{"grammar_id":"10000000-0000-0000-0000-000000000001","content":"x","force_resolve":true}')$$,
  '22023','invalid_input','client flags cannot override a conflict');

-- A legacy record can switch to the RPC without changing the ID. A rollback
-- must restore all three: business row, revision and ability to retry.
insert into public.notes(id,user_id,grammar_id,content)
values ('33000000-0000-0000-0000-00000000000b',auth.uid(),
        '10000000-0000-0000-0000-000000000001','old');
savepoint before_write;
select public.bunly_sync_personal_record('43000000-0000-0000-0000-000000000011',
  'notes','33000000-0000-0000-0000-00000000000b',1,false,
  '{"grammar_id":"10000000-0000-0000-0000-000000000001","content":"new"}');
rollback to before_write;
select ok((select revision=1 and server_record->>'content'='old'
  from public.bunly_read_personal_records('notes','33000000-0000-0000-0000-00000000000b')),
  'rollback restores the legacy note and revision');
select is(public.bunly_sync_personal_record('43000000-0000-0000-0000-000000000011',
  'notes','33000000-0000-0000-0000-00000000000b',1,false,
  '{"grammar_id":"10000000-0000-0000-0000-000000000001","content":"new"}')->>'status',
  'applied','rollback also removed the binding and receipt');
select throws_ok($$update public.notes set content='legacy'
  where id='33000000-0000-0000-0000-00000000000b'$$, '42501','sync_rpc_required',
  'legacy writes stop after an existing record switches to the RPC');

select set_config('request.jwt.claims','{"sub":"23000000-0000-0000-0000-000000000002"}',true);
select is((select count(*)::int from public.bunly_read_personal_records('notes')),0,'B cannot read A notes');
select is((select count(*)::int from public.sync_operation_receipts),0,'B cannot see A receipts');
select is((select count(operation_id)::int from bunly_sync_private.requests),0,'B cannot see A bindings');
select throws_ok($$select pg_temp.save_note(1,0,'other owner')$$,'42501',null,
  'B cannot take over an existing note UUID, even when deleted');
select is(public.bunly_sync_personal_record('43000000-0000-0000-0000-000000000001','progress',
  '10000000-0000-0000-0000-000000000001',0,false,'{"status":"review"}')->>'status',
  'applied','operation IDs are scoped to the owner');

select * from finish();
rollback;
