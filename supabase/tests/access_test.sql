-- Attacks and rules of the server functions. Runs in one transaction that is
-- rolled back. Any failed check aborts with an error.
\set ON_ERROR_STOP on
begin;

insert into auth.users (id) values
  ('00000000-0000-0000-0000-00000000000a'),
  ('00000000-0000-0000-0000-00000000000b'),
  ('00000000-0000-0000-0000-00000000000c');

create schema t;
grant usage on schema t to public;
create table t.vars (name text primary key, value text);
grant all on t.vars to public;

-- Runs p_sql as a signed-in user and returns the result as text.
create function t.run(p_user text, p_sql text) returns text
language plpgsql as $$
declare
  v text;
begin
  perform set_config('request.jwt.claims', case when p_user is null then '' else
    jsonb_build_object('sub', '00000000-0000-0000-0000-00000000000' || p_user)::text
  end, true);
  execute format('set local role %I', case when p_user is null then 'anon' else 'authenticated' end);
  execute p_sql into v;
  reset role;
  return v;
end
$$;

create function t.ok(p_ok boolean, p_what text) returns void
language plpgsql as $$
begin
  if p_ok is not true then raise exception 'FAILED: %', p_what; end if;
  raise notice 'ok  %', p_what;
end
$$;

-- The statement must fail with a permission error, not with any other one.
create function t.denied(p_user text, p_sql text, p_what text) returns void
language plpgsql as $$
begin
  begin
    perform t.run(p_user, p_sql);
  exception when insufficient_privilege then
    reset role;
    raise notice 'ok  denied: %', p_what;
    return;
  end;
  raise exception 'FAILED: allowed: %', p_what;
end
$$;

create function t.op(p_type text, p_id text, p_base int, p_payload jsonb, p_deleted boolean default false, p_op uuid default gen_random_uuid())
returns jsonb language sql as $$
  select jsonb_build_object('op_id', p_op, 'type', p_type, 'id', p_id,
    'base_version', p_base, 'payload', p_payload, 'deleted', p_deleted)
$$;

create function t.push(p_user text, p_group text, variadic p_ops jsonb[]) returns jsonb
language sql as $$
  select t.run(p_user, format('select public.sg_push(%L, %L)', p_group, to_jsonb(p_ops)))::jsonb
$$;

create function t.expense(p_amount bigint, p_shares jsonb, p_extra jsonb default '{}') returns jsonb
language sql as $$
  select jsonb_build_object('title', 'Dinner', 'note', '', 'date', '2026-12-24',
    'amount', p_amount, 'currency', 'EUR', 'rate', null, 'mode', 'equal',
    'payers', jsonb_build_object('ma', p_amount), 'inputs', '{}'::jsonb,
    'shares', p_shares) || p_extra
$$;

\set g1 '''11111111-1111-1111-1111-111111111111'''
\set g2 '''22222222-2222-2222-2222-222222222222'''

-- A owns group 1, C owns group 2, B is a stranger at first.
select t.run('a', format('select public.sg_create_group(%L, %L)', :g1, 'ma'));
select t.run('a', format('select public.sg_create_group(%L, %L)', :g1, 'ma'));
select t.ok((select count(*) from sg_memberships where group_id = :g1) = 1, 'creating twice is harmless');
select t.run('c', format('select public.sg_create_group(%L, %L)', :g2, 'mc'));
select t.ok(
  t.push('a', :g1,
    t.op('group', :g1, 0, '{"name":"Trip","currency":"EUR"}'),
    t.op('member', 'ma', 0, '{"name":"Anna","removed":false}'),
    t.op('member', 'mb', 0, '{"name":"Ben","removed":false}'),
    t.op('expense', 'e1', 0, t.expense(1000, '{"ma":500,"mb":500}'))
  ) @> '[{"status":"accepted"},{"status":"accepted"},{"status":"accepted"},{"status":"accepted"}]',
  'owner can write');
select t.push('c', :g2,
  t.op('group', :g2, 0, '{"name":"Secret","currency":"EUR"}'),
  t.op('member', 'mc', 0, '{"name":"Cem","removed":false}'));

-- -------------------------------------------------- tables are out of reach
select t.denied(u, format(q, tab), format('%s on %s as %s', split_part(q, ' ', 1), tab, coalesce(u, 'anon')))
from unnest(array['sg_memberships','sg_entries','sg_changes','sg_invites','sg_recovery_codes','sg_attempts']) tab,
  unnest(array['a', null]) u,
  unnest(array['select count(*) from public.%I', 'delete from public.%I', 'insert into public.%I default values']) q;
select t.denied('a', 'select count(created_by) from public.sg_groups', 'reading creator ids');
select t.denied('a', 'update public.sg_groups set seq = 0', 'changing the counter');
select t.denied(null, 'select count(id) from public.sg_groups', 'groups as anon');
select t.ok(t.run('a', 'select count(id) from public.sg_groups') = '1', 'a member sees the counter of the own group only');
select t.ok(t.run('b', 'select count(id) from public.sg_groups') = '0', 'a stranger sees no group');

-- ------------------------------------------------ functions check the caller
select t.denied(null, format('select public.sg_pull(%L, 0)', :g1), 'pull as anon');
select t.denied(null, 'select public.sg_my_groups()', 'my groups as anon');
select t.denied(null, 'select public.sg_create_recovery_code()', 'recovery code as anon');
select t.denied('b', format(q, :g1), 'stranger: ' || q) from unnest(array[
  'select public.sg_pull(%L, 0)',
  'select public.sg_push(%L, ''[]'')',
  'select public.sg_create_group(%L, null)',
  'select public.sg_list_access(%L)',
  'select public.sg_list_invites(%L)',
  'select public.sg_create_invite(%L)',
  'select public.sg_set_my_member(%L, ''ma'')',
  'select public.sg_leave_group(%L)',
  'select public.sg_delete_group(%L)',
  'select public.sg_revoke_invite(%L, gen_random_uuid())',
  'select public.sg_remove_access(%L, gen_random_uuid())'
]) q;
select t.denied('b', 'select public.sg_pull(gen_random_uuid(), 0)', 'an unknown group looks like a foreign one');
select t.denied('a', q, 'helper: ' || q) from unnest(array[
  'select sg_private.random_code(5)',
  'select sg_private.enter(gen_random_uuid())',
  'select sg_private.throttled(''x'', 1)'
]) q;
select t.ok(
  not exists (
    select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where (n.nspname = 'sg_private' or p.proname like 'sg\_%')
      and not coalesce(p.proconfig @> array['search_path=""'], false)
  ), 'every function has an empty search path');

-- An entry of another group cannot be reached by its id.
select t.push('a', :g1, t.op('member', 'mc', 0, '{"name":"Fake","removed":false}'));
select t.ok((select payload ->> 'name' from sg_entries where group_id = :g2 and id = 'mc') = 'Cem', 'same id in another group stays untouched');

-- ------------------------------------------------------------ validation
select t.ok(
  t.push('a', :g1, t.op(typ, coalesce(eid, 'bad'), 0, body, del)) -> 0 ->> 'reason' = expected,
  'rejected: ' || expected || ' ' || left(body::text, 60))
from (values
  ('expense', null, t.expense(1000, '{"ma":500,"mb":499}'), false, 'invalid_shares'),
  ('expense', null, t.expense(1000, '{"ma":1500,"mb":-500}'), false, 'invalid_shares'),
  ('expense', null, t.expense(1000, '{"ma":500,"stranger":500}'), false, 'invalid_shares'),
  ('expense', null, t.expense(1000, '{"ma":499.5,"mb":500.5}'), false, 'invalid_shares'),
  ('expense', null, t.expense(1000, '{}'), false, 'invalid_shares'),
  ('expense', null, t.expense(1000, '[1000]'), false, 'invalid_shares'),
  ('expense', null, t.expense(1000, '{"ma":1000}', '{"payers":{"ma":1}}'), false, 'invalid_payers'),
  ('expense', null, t.expense(0, '{"ma":0}'), false, 'invalid_amount'),
  ('expense', null, t.expense(1000000000000, '{"ma":1000000000000}'), false, 'invalid_amount'),
  ('expense', null, t.expense(1000, '{"ma":1000}', '{"amount":"1000"}'), false, 'invalid_amount'),
  ('expense', null, t.expense(1000, '{"ma":1000}', '{"currency":"euro"}'), false, 'invalid_amount'),
  ('expense', null, t.expense(1000, '{"ma":1000}', '{"currency":"USD","rate":{"from":"USD","to":"EUR","value":"-1"}}'), false, 'invalid_rate'),
  ('expense', null, t.expense(1000, '{"ma":1000}', '{"currency":"USD","rate":{"from":"USD","to":"EUR","value":"9999999999999"}}'), false, 'invalid_rate'),
  ('expense', null, t.expense(1000, '{"ma":1000}', '{"currency":"USD","rate":{"from":"GBP","to":"EUR","value":"1.2"}}'), false, 'invalid_rate'),
  ('expense', null, t.expense(1000, '{"ma":1000}', '{"currency":"USD","rate":{"from":"USD","to":"JPY","value":"1.2"}}'), false, 'invalid_rate'),
  ('expense', null, t.expense(1000, '{"ma":1000}', '{"currency":"USD","rate":{"value":"1.2"}}'), false, 'invalid_rate'),
  ('expense', null, t.expense(1000, '{"ma":1000}', '{"new_field":1e400}'), false, 'invalid_number'),
  ('expense', null, t.expense(1000, '{"ma":1000}', '{"new_field":[{"deep":[-1e16]}]}'), false, 'invalid_number'),
  ('member', null, '{"name":"x","score":1e400}', false, 'invalid_number'),
  ('member', null, ('{"name":"x","deep":' || repeat('[', 5000) || repeat(']', 5000) || '}')::jsonb, false, 'too_deep'),
  ('recurring', null, '{"unit":"week","every":999999999999,"start":"2026-12-24"}', false, 'invalid_schedule'),
  ('expense', null, t.expense(1000, '{"ma":1000}', '{"date":"soon"}'), false, 'invalid_date'),
  ('expense', null, t.expense(1000, '{"ma":1000}', jsonb_build_object('title', repeat('x', 201))), false, 'invalid_title'),
  ('expense', null, t.expense(1000, '{"ma":1000}', jsonb_build_object('x', repeat('x', 40000))), false, 'too_large'),
  ('expense', repeat('i', 65), t.expense(1000, '{"ma":1000}'), false, 'invalid_id'),
  ('payment', null, '{"from":"ma","to":"ma","amount":5,"currency":"EUR","date":"2026-12-24","note":""}', false, 'invalid_people'),
  ('payment', null, '{"from":"ma","to":"zz","amount":5,"currency":"EUR","date":"2026-12-24","note":""}', false, 'invalid_people'),
  ('recurring', null, '{"unit":"day","every":1,"start":"2026-12-24"}', false, 'invalid_schedule'),
  ('recurring', null, '{"unit":"week","every":1,"start":"2026-12-24","template":{"amount":1}}', false, 'invalid_amount'),
  ('member', null, '{"name":""}', false, 'invalid_name'),
  ('member', null, 'null', false, 'invalid_payload'),
  ('group', '22222222-2222-2222-2222-222222222222', '{"name":"x","currency":"EUR"}', false, 'invalid_id'),
  ('anything', null, '{}', false, 'invalid_type')
) v (typ, eid, body, del, expected);
select t.ok(t.push('a', :g1, t.op('group', :g1, 1, '{"name":"Trip","currency":"EUR","icon":5}')) -> 0 ->> 'reason' = 'invalid_icon', 'rejected: a symbol that is no text');
select t.ok(t.push('a', :g1, t.op('expense', 'usd', 0, t.expense(1000, '{"ma":1000}', '{"currency":"USD","rate":{"from":"USD","to":"EUR","value":"0.85"},"new_field":{"a":[1.5,null]}}'))) -> 0 ->> 'status' = 'accepted', 'a fitting rate and unknown fields are fine');
select t.ok(t.push('a', :g1, t.op('member', 'mb', 1, '{"name":"Ben"}', true)) -> 0 ->> 'reason' = 'not_deletable', 'members cannot be deleted');
select t.ok(t.push('a', :g1, t.op('group', :g1, 1, '{"name":"Trip","currency":"USD"}')) -> 0 ->> 'reason' = 'currency_locked', 'currency is fixed once there are expenses');
-- Without entries the currency may change. An entry with a rate into the old one
-- cannot come back then.
select t.run('c', format('select public.sg_create_group(%L, null)', '33333333-3333-3333-3333-333333333333'));
select t.push('c', '33333333-3333-3333-3333-333333333333',
  t.op('group', '33333333-3333-3333-3333-333333333333', 0, '{"name":"x","currency":"EUR"}'),
  t.op('member', 'ma', 0, '{"name":"Anna"}'),
  t.op('expense', 'gbp', 0, t.expense(100, '{"ma":100}', '{"currency":"GBP","rate":{"from":"GBP","to":"EUR","value":"1.17"}}')),
  t.op('expense', 'gbp', 1, t.expense(100, '{"ma":100}', '{"currency":"GBP","rate":{"from":"GBP","to":"EUR","value":"1.17"}}'), true));
select t.ok(t.push('c', '33333333-3333-3333-3333-333333333333',
  t.op('group', '33333333-3333-3333-3333-333333333333', 1, '{"name":"x","currency":"JPY"}')) -> 0 ->> 'status' = 'accepted', 'the currency of an empty group can change');
select t.ok(t.push('c', '33333333-3333-3333-3333-333333333333',
  t.op('expense', 'gbp', 2, t.expense(100, '{"ma":100}', '{"currency":"GBP","rate":{"from":"GBP","to":"EUR","value":"1.17"}}'))) -> 0 ->> 'reason' = 'invalid_rate', 'an entry with a rate into the old currency stays out');
select t.run('c', format('select public.sg_delete_group(%L)', '33333333-3333-3333-3333-333333333333'));
select t.ok(t.push('a', :g1, t.op('expense', 'ghost', 3, t.expense(100, '{"ma":100}'))) -> 0 ->> 'reason' = 'unknown_entry', 'cannot update what never existed');

-- ---------------------------------------------------- versions and repeats
\set op '''99999999-9999-9999-9999-999999999999'''
select t.ok(t.push('a', :g1, t.op('expense', 'e1', 1, t.expense(2000, '{"ma":2000}'), false, :op)) @> '[{"status":"accepted","version":2}]', 'update');
select t.ok(t.push('a', :g1, t.op('expense', 'e1', 1, t.expense(2000, '{"ma":2000}'), false, :op)) @> '[{"status":"accepted","version":2}]', 'the same operation again');
select t.ok((select count(*) from sg_changes where group_id = :g1 and entry_id = 'e1') = 2, 'was stored once');
select t.ok(t.push('a', :g1, t.op('expense', 'e1', 1, t.expense(3000, '{"ma":3000}'))) -> 0 @> '{"status":"conflict","current":{"version":2,"payload":{"amount":2000}}}', 'an outdated change gets the current state');
select t.ok(t.push('a', :g1, t.op('expense', 'e1', 2, t.expense(2000, '{"ma":2000}'), true)) @> '[{"status":"accepted","version":3}]', 'delete');
select t.ok(
  (select seq from sg_groups where id = :g1) = (select max(seq) from sg_changes where group_id = :g1)
  and (select count(*) = max(seq) from sg_changes where group_id = :g1), 'numbers have no gaps');
select t.ok(jsonb_array_length((t.run('a', format('select public.sg_pull(%L, 2, 2)', :g1))::jsonb) -> 'changes') = 2, 'pull pages');

-- ------------------------------------------------------------ invitations
insert into t.vars select 'inv', t.run('a', format('select public.sg_create_invite(%L, 7, 1)', :g1));
create function t.code() returns text language sql as $$ select (value::jsonb) ->> 'code' from t.vars where name = 'inv' $$;
grant execute on function t.code() to public;
select t.ok(t.code() ~ '^[0-9A-HJKMNP-TV-Z]{12}$', 'code has 12 characters');
select t.ok(not exists (select 1 from sg_invites where encode(token_hash, 'escape') like '%' || t.code() || '%'), 'the code itself is not stored');
select t.ok(t.run('b', 'select public.sg_preview_invite(''0000-0000-0000'')')::jsonb = '{"status":"invalid"}', 'a guessed code is worthless');
select t.ok((t.run('b', format('select public.sg_preview_invite(%L)', lower(t.code())))::jsonb - 'expires_at') = '{"status":"ok","group_name":"Trip","member_count":3}', 'the preview shows name and count, nothing else');
select t.denied('b', format('select public.sg_pull(%L, 0)', :g1), 'a preview gives no access');
select t.ok(t.run('b', format('select public.sg_redeem_invite(%L)', t.code()))::jsonb ->> 'status' = 'ok', 'join');
select t.ok(t.run('b', format('select public.sg_redeem_invite(%L)', t.code()))::jsonb ->> 'status' = 'ok', 'joining twice is harmless');
select t.ok(t.run('c', format('select public.sg_redeem_invite(%L)', t.code()))::jsonb ->> 'status' = 'used_up', 'the limit counts');
select t.ok((t.run('b', format('select public.sg_pull(%L, 0)', :g1))::jsonb ->> 'cursor')::int > 0, 'members can read');
select t.run('b', format('select public.sg_set_my_member(%L, %L)', :g1, 'mb'));
select t.push('b', :g1, t.op('expense', 'e2', 0, t.expense(100, '{"mb":100}')));
select t.ok((select member_id from sg_changes where group_id = :g1 and entry_id = 'e2') = 'mb', 'the author comes from the server');
select t.ok(t.run('b', format('select string_agg(coalesce(member_id, ''?''), '','' order by member_id) from public.sg_list_access(%L)', :g1)) = 'ma,mb', 'members see who has access');

update sg_invites set uses = 0, expires_at = now() - interval '1 second';
select t.ok(t.run('c', format('select public.sg_redeem_invite(%L)', t.code()))::jsonb ->> 'status' = 'expired', 'expired');
update sg_invites set expires_at = now() + interval '1 day';
select t.run('a', format('select public.sg_revoke_invite(%L, id) from public.sg_list_invites(%L)', :g1, :g1));
select t.ok(t.run('c', format('select public.sg_redeem_invite(%L)', t.code()))::jsonb ->> 'status' = 'revoked', 'revoked');

-- --------------------------------------------------------- losing access
select t.denied('b', format('select public.sg_remove_access(%L, id) from public.sg_list_access(%L) where not is_me', :g1, :g1), 'a member cannot throw out the owner');
select t.denied('b', format('select public.sg_delete_group(%L)', :g1), 'a member cannot delete the group');
insert into t.vars select 'inv2', t.run('b', format('select public.sg_create_invite(%L)', :g1));
insert into t.vars select 'inv_of_a', t.run('a', format('select public.sg_create_invite(%L)', :g1));
select t.run('a', format('select public.sg_remove_access(%L, id) from public.sg_list_access(%L) where not is_me', :g1, :g1));
select t.denied('b', format('select public.sg_pull(%L, 0)', :g1), 'a removed member cannot read');
select t.denied('b', format('select public.sg_push(%L, ''[]'')', :g1), 'a removed member cannot write');
select t.ok(t.run('b', 'select count(id) from public.sg_groups') = '0', 'a removed member gets no more signals');
select t.ok(t.run('b', format('select public.sg_redeem_invite(%L)', (select value::jsonb ->> 'code' from t.vars where name = 'inv2')))::jsonb ->> 'status' = 'revoked', 'and cannot come back with an old invitation');
select t.ok(t.run('b', format('select public.sg_redeem_invite(%L)', (select value::jsonb ->> 'code' from t.vars where name = 'inv_of_a')))::jsonb ->> 'status' = 'revoked', 'nor with one of somebody else');

-- ------------------------------------------------- recovery, second device
insert into t.vars values ('rec', t.run('a', 'select public.sg_create_recovery_code()'));
select t.ok(length(value) = 20, 'recovery code has 20 characters') from t.vars where name = 'rec';
select t.ok(t.run('b', 'select public.sg_redeem_recovery_code(''00000000000000000000'')')::jsonb ->> 'status' = 'invalid', 'wrong recovery code');
select t.ok(t.run('b', format('select public.sg_redeem_recovery_code(%L)', value))::jsonb ->> 'status' = 'ok', 'right recovery code') from t.vars where name = 'rec';
select t.ok(t.run('b', 'select string_agg(member_id || role, '','') from public.sg_my_groups()') = 'maowner', 'the new device is the same person');
insert into t.vars values ('rec2', t.run('a', 'select public.sg_create_recovery_code()'));
select t.ok(t.run('c', format('select public.sg_redeem_recovery_code(%L)', value))::jsonb ->> 'status' = 'invalid', 'a new code replaces the old one') from t.vars where name = 'rec';

-- C joins as Ben and adds a second device. Removing Ben has to end both.
insert into auth.users (id) values ('00000000-0000-0000-0000-00000000000d');
insert into t.vars select 'inv3', t.run('a', format('select public.sg_create_invite(%L)', :g1));
select t.run('c', format('select public.sg_redeem_invite(%L)', value::jsonb ->> 'code')) from t.vars where name = 'inv3';
select t.run('c', format('select public.sg_set_my_member(%L, %L)', :g1, 'mb'));
insert into t.vars values ('rec3', t.run('c', 'select public.sg_create_recovery_code()'));
select t.run('d', format('select public.sg_redeem_recovery_code(%L)', value)) from t.vars where name = 'rec3';
select t.ok((t.run('d', format('select public.sg_pull(%L, 0)', :g1))::jsonb ->> 'cursor')::int > 0, 'the second device has access');
select t.run('a', format('select public.sg_remove_access(%L, (select id from public.sg_list_access(%L) where member_id = ''mb'' limit 1))', :g1, :g1));
select t.denied(u, format('select public.sg_pull(%L, 0)', :g1), 'removing a person ends every device: ' || u) from unnest(array['c', 'd']) u;
select t.ok(t.run('a', format('select count(*) from public.sg_list_access(%L)', :g1)) = '2', 'both devices of the owner are still there');
delete from sg_attempts;

-- What somebody calls themselves decides nothing. M joins, adds a second device
-- and a second user with an own invitation, and calls one of them Ben. The real
-- Ben is C.
insert into auth.users (id) values
  ('00000000-0000-0000-0000-000000000001'), ('00000000-0000-0000-0000-000000000002'),
  ('00000000-0000-0000-0000-000000000003'), ('00000000-0000-0000-0000-000000000004');
select t.push('a', :g1, t.op('member', 'mm', 0, '{"name":"M","removed":false}'));
create function t.join(p_user text, p_inviter text, p_member text) returns void language plpgsql as $$
declare g uuid := '11111111-1111-1111-1111-111111111111';
begin
  perform t.run(p_user, format('select public.sg_redeem_invite(%L)',
    t.run(p_inviter, format('select public.sg_create_invite(%L)', g))::jsonb ->> 'code'));
  if p_member is not null then
    perform t.run(p_user, format('select public.sg_set_my_member(%L, %L)', g, p_member));
  end if;
end
$$;
select t.join('c', 'a', 'mb');
select t.join('1', 'a', 'mm');
select t.run('2', format('select public.sg_redeem_recovery_code(%L)', t.run('1', 'select public.sg_create_recovery_code()')));
select t.run('2', format('select public.sg_set_my_member(%L, ''mb'')', :g1));
select t.join('3', '1', null);
select t.join('4', '3', 'mb');
create function t.reads(p_user text) returns boolean language plpgsql as $$
begin
  perform t.run(p_user, 'select public.sg_pull(''11111111-1111-1111-1111-111111111111'', 0)');
  return true;
exception when others then
  if sqlerrm not like '%sg_denied%' then raise; end if;
  return false;
end
$$;
select t.ok((select bool_and(t.reads(u)) from unnest(array['c', '1', '2', '3', '4']) u), 'everybody reads');
select t.ok(t.run('a', format('select count(*) from public.sg_list_access(%1$L) x join public.sg_list_access(%1$L) y on x.invited_by = y.person where x.person <> y.person', :g1))::int >= 4, 'the list shows by whose invitation somebody came');
savepoint before_removal;
select t.run('a', format('select public.sg_remove_access(%L, %L)', :g1, (select id from sg_memberships where user_id::text like '%01' and group_id = :g1)));
select t.ok(not t.reads('1') and not t.reads('2'), 'a second device goes too, whatever name it chose');
select t.ok(t.reads('c'), 'the person whose name was taken stays');
select t.ok(t.reads('3'), 'invited people stay unless the owner says otherwise');
rollback to before_removal;
select t.run('a', format('select public.sg_remove_access(%L, %L, true)', :g1, (select id from sg_memberships where user_id::text like '%01' and group_id = :g1)));
select t.ok(not exists (select 1 from unnest(array['1', '2', '3', '4']) u where t.reads(u)), 'with the invited ones the whole chain goes');
select t.ok(t.reads('a') and t.reads('b') and t.reads('c'), 'nobody else is affected');
rollback to before_removal;
-- 1 invited 3, 3 invited 4. The one in between leaves first.
select t.run('3', format('select public.sg_leave_group(%L)', :g1));
select t.run('a', format('select public.sg_remove_access(%L, %L, true)', :g1, (select id from sg_memberships where user_id::text like '%01' and group_id = :g1)));
select t.ok(not t.reads('4'), 'the chain holds when somebody in between has left');
rollback to before_removal;
insert into t.vars select 'back', t.run('3', format('select public.sg_create_invite(%L)', :g1));
select t.run('3', format('select public.sg_leave_group(%L)', :g1));
select t.ok(t.run('3', format('select public.sg_redeem_invite(%L)', value::jsonb ->> 'code'))::jsonb ->> 'status' = 'revoked', 'nobody comes back with an own invitation') from t.vars where name = 'back';
insert into t.vars select 'two', t.run('1', format('select public.sg_create_invite(%L)', :g1));
select t.run('2', format('select public.sg_leave_group(%L)', :g1));
select t.ok(t.run('3', format('select public.sg_redeem_invite(%L)', value::jsonb ->> 'code'))::jsonb ->> 'status' = 'ok', 'an invitation stays as long as one device of the person is there') from t.vars where name = 'two';
rollback to before_removal;
select t.run('a', format('select public.sg_remove_access(%L, %L, true)', :g1, (select id from sg_memberships where user_id::text like '%01' and group_id = :g1)));
select t.run('a', format('select public.sg_remove_access(%L, %L, true)', :g1, (select id from sg_memberships where user_id::text like '%0c' and group_id = :g1)));
delete from sg_attempts;

-- ------------------------------------------------------------- guessing
do $$
begin
  for i in 1..30 loop perform t.run('c', 'select public.sg_preview_invite(''1111-1111-1111'')'); end loop;
end
$$;
select t.ok(t.run('c', format('select public.sg_redeem_invite(%L)', t.code()))::jsonb ->> 'status' = 'throttled', 'guessing is slowed down');

-- ------------------------------------------------------ leaving, deleting
savepoint before_deleting;
select t.join('1', 'a', null);
delete from auth.users where id::text like '00000000-%0a' or id::text like '00000000-%0b';
select t.ok((select string_agg(role, ',') from sg_memberships where group_id = :g1) = 'owner', 'a group whose owner was deleted by hand gets a new one');
delete from auth.users where id::text like '00000000-%01';
select t.ok(not exists (select 1 from sg_groups where id = :g1), 'and goes with the last person');
rollback to before_deleting;
savepoint full_group;
update sg_groups set bytes = 20000000 where id = :g1;
select t.ok(t.push('a', :g1, t.op('member', 'more', 0, '{"name":"More"}')) -> 0 ->> 'reason' = 'group_full', 'a group has a largest size');
rollback to full_group;
select t.run('a', format('select public.sg_leave_group(%L)', :g1));
select t.denied('a', format('select public.sg_pull(%L, 0)', :g1), 'after leaving');
select t.ok((select count(*) from sg_groups where id = :g1) = 1, 'the group stays for the others');
select t.run('b', 'select public.sg_delete_account()');
select t.ok(not exists (select 1 from auth.users where id::text like '00000000-%b'), 'the account is gone');
select t.ok(not exists (select 1 from sg_groups where id = :g1) and not exists (select 1 from sg_changes where group_id = :g1), 'and so is a group nobody uses');
select t.ok(exists (select 1 from sg_groups where id = :g2), 'other groups are untouched');

rollback;
\echo ALL SERVER CHECKS PASSED
