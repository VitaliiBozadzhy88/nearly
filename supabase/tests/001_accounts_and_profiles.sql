begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select no_plan();

-- Own legal fixtures: independent of seed.sql.
update public.legal_documents set is_current = false;
insert into public.legal_documents (document, version, url, is_current) values
  ('terms','t1','https://example.test/t',true), ('privacy','t1','https://example.test/p',true),
  ('community_guidelines','t1','https://example.test/g',true);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a','a@example.test'),
  ('00000000-0000-0000-0000-00000000000b','b@example.test'),
  ('00000000-0000-0000-0000-00000000000c','c@example.test');

create function pg_temp.act_as(p text) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, true) $$;
create function pg_temp.accept_all() returns jsonb language sql as $$
  select public.accept_documents('{"terms":"t1","privacy":"t1","community_guidelines":"t1"}') $$;
create function pg_temp.make(p_birth date) returns jsonb language sql as $$
  select public.create_profile('  Anna   Maria ', p_birth, 'Copenhagen', 'Slow mornings.', 'dating', array['coffee','art','film']) $$;
grant execute on all functions in schema pg_temp to public;

-- ---- structural guarantees
select is_empty($$ select relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname in ('public','private') and c.relkind = 'r' and not c.relrowsecurity $$, 'RLS is enabled on every table');
select is_empty($$ select table_name, privilege_type from information_schema.role_table_grants
  where table_schema = 'public' and grantee in ('anon','authenticated') and privilege_type <> 'SELECT'
    and table_name in (select tablename from pg_tables where schemaname = 'public') $$, 'clients have no direct write grant on any table');
select is_empty($$ select table_name from information_schema.role_table_grants
  where table_schema in ('public','private') and grantee = 'anon' and table_name <> 'legal_documents' $$, 'anon can only read legal documents');
select is_empty($$ select p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname in ('public','private') and has_function_privilege('anon', p.oid, 'execute') $$, 'anon can execute no function');
select is_empty($$ select p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.prosecdef $$, 'no SECURITY DEFINER function in the exposed schema');
select is_empty($$ select p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'private' and p.prosecdef and not coalesce(p.proconfig::text like '%search_path=%', false) $$, 'definer functions pin search_path');

-- Argument names are part of the client contract (PostgREST matches JSON keys to them).
select is((select proargnames from pg_proc where oid = 'public.create_profile(text,date,text,text,text,text[])'::regprocedure),
  array['p_display_name','p_birth_date','p_city_label','p_bio','p_intent','p_interest_ids'], 'create_profile argument names');
select is((select proargnames from pg_proc where oid = 'public.update_profile(text,text,text,text,text[])'::regprocedure),
  array['p_display_name','p_city_label','p_bio','p_intent','p_interest_ids'], 'update_profile argument names');
select is((select proargnames from pg_proc where oid = 'public.accept_documents(jsonb)'::regprocedure),
  array['p_documents'], 'accept_documents argument name');

-- ---- anonymous
select set_config('role', 'anon', true);
select throws_ok('select public.get_my_account()', '42501', null, 'anon cannot read an account');
select throws_ok('select * from public.profiles_public', '42501', null, 'anon cannot read profiles');
select is((select count(*) from public.legal_documents)::int, 3, 'anon sees only current legal documents');

-- ---- consent
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
select is(public.get_my_account() ->> 'step', 'consent_required', 'new account must consent first');
select throws_ok($$ select pg_temp.make('1995-05-05') $$, 'P0001', 'step_consent_required', 'no profile before consent');
select throws_ok($$ select public.accept_documents('{"terms":"old"}') $$, 'P0001', 'consent_outdated', 'stale version rejected');
select throws_ok($$ select public.accept_documents('{"nonsense":"t1"}') $$, 'P0001', 'consent_outdated', 'unknown document rejected');
select throws_ok($$ select public.accept_documents('{}') $$, 'P0001', 'consent_invalid', 'empty consent rejected');
select is(public.accept_documents('{"terms":"t1"}') ->> 'step', 'consent_required', 'partial consent is not enough');
select is(pg_temp.accept_all() ->> 'step', 'profile_required', 'full consent unlocks profile');
select lives_ok('select pg_temp.accept_all()', 'consent is idempotent');

-- ---- validation
select throws_ok($$ select public.create_profile('A','1995-05-05','Copenhagen','','dating',array['coffee','art','film']) $$, 'P0001','display_name_invalid','short name');
select throws_ok($$ select public.create_profile('Anna 123','1995-05-05','Copenhagen','','dating',array['coffee','art','film']) $$, 'P0001','display_name_invalid','digits in name');
select throws_ok($$ select public.create_profile('Anna','1995-05-05','Copenhagen','call +45 12 34 56 78','dating',array['coffee','art','film']) $$, 'P0001','bio_contains_contact_info','phone in bio');
select throws_ok($$ select public.create_profile('Anna','1995-05-05','Copenhagen','find me @anna.k','dating',array['coffee','art','film']) $$, 'P0001','bio_contains_contact_info','handle in bio');
select throws_ok($$ select public.create_profile('Anna','1995-05-05','Copenhagen',repeat('a',501),'dating',array['coffee','art','film']) $$, 'P0001','bio_too_long','long bio');
select throws_ok($$ select public.create_profile('Anna','1995-05-05','Copenhagen','','casual',array['coffee','art','film']) $$, 'P0001','intent_invalid','unknown intent');
select throws_ok($$ select public.create_profile('Anna','1995-05-05','Copenhagen','',null,array['coffee','art','film']) $$, 'P0001','intent_invalid','null intent');
select throws_ok($$ select public.create_profile('Anna','1995-05-05','Copenhagen','','dating',array['coffee','coffee','film']) $$, 'P0001','interests_invalid','duplicate interests');
select throws_ok($$ select public.create_profile('Anna','1995-05-05','Copenhagen','','dating',array['coffee','art','nope']) $$, 'P0001','interests_invalid','unknown interest');
select throws_ok($$ select public.create_profile('Anna','1995-05-05','Copenhagen','','dating',null) $$, 'P0001','interests_invalid','null interests');
select throws_ok($$ select pg_temp.make('1850-01-01') $$, 'P0001','birth_date_invalid','implausible date');
select throws_ok($$ select pg_temp.make(current_date + 1) $$, 'P0001','birth_date_invalid','future date');

-- ---- happy path, 18th birthday today
select is(pg_temp.make(((now() at time zone 'utc')::date - interval '18 years')::date) ->> 'step', 'complete', 'exactly 18 is allowed');
select is(public.get_my_account() #>> '{profile,display_name}', 'Anna Maria', 'whitespace normalised');
select is(public.get_my_account() #>> '{profile,age}', '18', 'only derived age returned');
select is(public.get_my_account() #>> '{profile,moderation_status}', 'pending', 'profile starts unreviewed');
select ok(public.get_my_account()::text !~ 'birth', 'payload never mentions the birth date');
select throws_ok($$ select pg_temp.make('1990-01-01') $$, 'P0001','step_complete','cannot recreate to change birth date');

-- ---- direct access is denied
select throws_ok('select birth_date from public.profiles_private', '42501', null, 'owner cannot select private row directly');
select throws_ok($$ update public.profiles_public set moderation_status = 'approved' $$, '42501', null, 'cannot self-approve');
select throws_ok($$ insert into public.user_consents values (auth.uid(),'terms','t1') $$, '42501', null, 'cannot insert consent directly');
select throws_ok($$ select private.hit_rate_limit(auth.uid(),'x',1,'1 hour') $$, '42501', null, 'internal helpers not callable');
select throws_ok('select * from private.age_gate_locks', '42501', null, 'private tables not readable');

-- ---- isolation
select pg_temp.act_as('00000000-0000-0000-0000-00000000000b');
select is_empty('select * from public.profiles_public', 'B cannot see A profile');
select is_empty('select * from public.profile_interests', 'B cannot see A interests');
select is_empty('select * from public.user_consents', 'B cannot see A consents');

-- ---- under-age lock
select pg_temp.accept_all();
select is(pg_temp.make(((now() at time zone 'utc')::date - interval '18 years' + interval '1 day')::date) ->> 'step', 'under_age', 'one day short of 18 is locked');
select throws_ok($$ select pg_temp.make('1990-01-01') $$, 'P0001','step_under_age','cannot retry with another date');
reset role;
select is_empty($$ select 1 from public.profiles_private where user_id = '00000000-0000-0000-0000-00000000000b' $$, 'no birth date stored for a minor');

-- ---- moderation reset
update public.profiles_public set moderation_status = 'approved' where user_id = '00000000-0000-0000-0000-00000000000a';
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
select is(public.update_profile('Anna Maria','Copenhagen','Slow mornings.','long_term',array['coffee','art','dogs']) #>> '{profile,moderation_status}', 'approved', 'intent change keeps approval');
select is(public.get_my_account() #> '{profile,interest_ids}', '["coffee","art","dogs"]'::jsonb, 'interests replaced');
select is(public.update_profile('Anna Maria','Copenhagen','New text.','long_term',array['coffee','art','dogs']) #>> '{profile,moderation_status}', 'pending', 'new text needs review');

-- ---- suspension
reset role;
update public.profiles_private set account_status = 'suspended' where user_id = '00000000-0000-0000-0000-00000000000a';
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
select throws_ok($$ select public.update_profile('Anna','Copenhagen','','dating',array['coffee','art','dogs']) $$, 'P0001','step_suspended','suspended account cannot edit');
reset role;
update public.profiles_private set account_status = 'active' where user_id = '00000000-0000-0000-0000-00000000000a';

-- ---- rate limit
insert into private.rate_limit_hits (user_id, action)
  select '00000000-0000-0000-0000-00000000000a','update_profile' from generate_series(1,30);
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
select throws_ok($$ select public.update_profile('Anna','Copenhagen','','dating',array['coffee','art','dogs']) $$, 'P0001','rate_limited','edit rate limited');

-- ---- new legal version re-opens consent
reset role;
update public.legal_documents set is_current = false where document = 'terms';
insert into public.legal_documents values ('terms','t2','https://example.test/t2',true);
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
select is(public.get_my_account() ->> 'step', 'consent_required', 'republished terms require consent');
select is(jsonb_array_length(public.get_my_account() -> 'pending_documents'), 1, 'only the changed document is pending');
reset role;
update public.legal_documents set is_current = false where document = 'privacy';
select pg_temp.act_as('00000000-0000-0000-0000-00000000000c');
select is(public.get_my_account() ->> 'step', 'legal_unavailable', 'fails closed without published documents');

-- ---- deletion
select pg_temp.act_as('00000000-0000-0000-0000-00000000000a');
select lives_ok('select public.delete_my_account()', 'account deletes itself');
select throws_ok('select public.get_my_account()', '28000', 'not_authenticated', 'old token is useless after deletion');
reset role;
select is((select count(*) from auth.users)::int, 2, 'only the caller was deleted');
select is_empty($$ select 1 from public.profiles_private where user_id = '00000000-0000-0000-0000-00000000000a'
  union all select 1 from public.profiles_public where user_id = '00000000-0000-0000-0000-00000000000a'
  union all select 1 from public.profile_interests where user_id = '00000000-0000-0000-0000-00000000000a'
  union all select 1 from public.user_consents where user_id = '00000000-0000-0000-0000-00000000000a'
  union all select 1 from private.rate_limit_hits where user_id = '00000000-0000-0000-0000-00000000000a' $$, 'no personal rows remain');

select * from finish();
rollback;
