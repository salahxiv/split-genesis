-- Split Genesis: groups, change log, access, invitations.
--
-- Clients never touch a table directly. Row level security is on everywhere and
-- there is a single policy (members may see the change counter of their groups,
-- which Realtime needs). Everything else goes through the functions below, which
-- check membership themselves.

create schema if not exists sg_private;
revoke all on schema sg_private from public;

-- ---------------------------------------------------------------- tables

create table public.sg_groups (
  id uuid primary key,
  -- Number of the last change. Counted under a row lock, so there are no gaps
  -- a client could miss.
  seq bigint not null default 0,
  -- Size of all changes together.
  bytes bigint not null default 0,
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now()
);

create table public.sg_memberships (
  id uuid not null unique default gen_random_uuid(),
  group_id uuid not null references public.sg_groups (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  -- Which person of the group this user is. Null until chosen. Everybody picks
  -- this for themselves, so it is good for names but never for rights.
  member_id text,
  -- The same for all devices that were added with one recovery code.
  person uuid not null default gen_random_uuid(),
  -- The person whose invitation was used, null for whoever created the group.
  invited_by uuid,
  role text not null default 'member' check (role in ('owner', 'member')),
  joined_at timestamptz not null default now(),
  primary key (group_id, user_id)
);
create index sg_memberships_user on public.sg_memberships (user_id);

-- Current state, one document per expense, payment, member, ...
create table public.sg_entries (
  group_id uuid not null references public.sg_groups (id) on delete cascade,
  type text not null,
  id text not null,
  version integer not null,
  deleted boolean not null,
  payload jsonb not null,
  primary key (group_id, type, id)
);

-- Everything that ever happened. Serves three purposes: clients fetch what is
-- new, repeated operations are recognised, and people can see who did what.
create table public.sg_changes (
  group_id uuid not null references public.sg_groups (id) on delete cascade,
  seq bigint not null,
  op_id uuid not null,
  type text not null,
  entry_id text not null,
  version integer not null,
  deleted boolean not null,
  payload jsonb not null,
  user_id uuid references auth.users (id) on delete set null,
  member_id text,
  at timestamptz not null default now(),
  primary key (group_id, seq),
  unique (group_id, op_id)
);
create index sg_changes_user on public.sg_changes (user_id);
create index sg_changes_entry
  on public.sg_changes (group_id, type, entry_id, version);

create table public.sg_invites (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.sg_groups (id) on delete cascade,
  -- Only the hash is stored. A leaked database does not leak invitations.
  token_hash bytea not null unique,
  created_by uuid references auth.users (id) on delete set null,
  person uuid not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  max_uses integer not null,
  uses integer not null default 0,
  revoked_at timestamptz
);
create index sg_invites_group on public.sg_invites (group_id);
create index sg_invites_user on public.sg_invites (created_by);

create table public.sg_recovery_codes (
  user_id uuid primary key references auth.users (id) on delete cascade,
  code_hash bytea not null unique,
  created_at timestamptz not null default now()
);

create table public.sg_attempts (
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null,
  window_start timestamptz not null,
  count integer not null,
  primary key (user_id, kind)
);

alter table public.sg_groups enable row level security;
alter table public.sg_memberships enable row level security;
alter table public.sg_entries enable row level security;
alter table public.sg_changes enable row level security;
alter table public.sg_invites enable row level security;
alter table public.sg_recovery_codes enable row level security;
alter table public.sg_attempts enable row level security;

revoke all on
  public.sg_groups, public.sg_memberships, public.sg_entries,
  public.sg_changes, public.sg_invites, public.sg_recovery_codes,
  public.sg_attempts
from public, anon, authenticated;

-- --------------------------------------------------------------- helpers

create function sg_private.is_member(p_group_id uuid) returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.sg_memberships m
    where m.group_id = p_group_id and m.user_id = (select auth.uid())
  )
$$;

-- Realtime tells members that something changed; the content comes by sg_pull.
grant usage on schema sg_private to authenticated;
grant select (id, seq) on public.sg_groups to authenticated;
create policy sg_groups_members on public.sg_groups
  for select to authenticated using (sg_private.is_member(id));

create function sg_private.uid() returns uuid
language plpgsql stable set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'sg_denied' using errcode = '42501';
  end if;
  return auth.uid();
end
$$;

-- Locks the group and returns the caller's membership. Unknown groups and
-- groups of other people look exactly the same.
create function sg_private.enter(p_group_id uuid)
returns public.sg_memberships
language plpgsql set search_path = ''
as $$
declare
  v_member public.sg_memberships;
begin
  perform 1 from public.sg_groups where id = p_group_id for update;
  select * into v_member from public.sg_memberships
    where group_id = p_group_id and user_id = sg_private.uid();
  if not found then
    raise exception 'sg_denied' using errcode = '42501';
  end if;
  return v_member;
end
$$;

-- p_length characters without I, L, O and U, five random bits each.
create function sg_private.random_code(p_length integer) returns text
language plpgsql volatile set search_path = ''
as $$
declare
  v_code text := '';
  v_bytes bytea;
begin
  while length(v_code) < p_length loop
    -- The first six bytes of a version 4 UUID are entirely random.
    v_bytes := substr(uuid_send(gen_random_uuid()), 1, 6);
    for i in 0..5 loop
      v_code := v_code || substr(
        '0123456789ABCDEFGHJKMNPQRSTVWXYZ', (get_byte(v_bytes, i) & 31) + 1, 1
      );
    end loop;
  end loop;
  return substr(v_code, 1, p_length);
end
$$;

-- Accepts what people type: lower case, spaces, dashes, O for 0, I or L for 1.
create function sg_private.code_hash(p_code text) returns bytea
language sql immutable set search_path = ''
as $$
  select sha256(convert_to(
    translate(
      regexp_replace(upper(left(coalesce(p_code, ''), 100)), '[^0-9A-Z]', '', 'g'),
      'OIL', '011'
    ), 'UTF8'
  ))
$$;

-- True if the caller tried too often. Callers must return normally (not raise)
-- afterwards, otherwise the counter would be rolled back.
create function sg_private.throttled(p_kind text, p_max integer)
returns boolean
language plpgsql set search_path = ''
as $$
declare
  v_count integer;
begin
  insert into public.sg_attempts as a (user_id, kind, window_start, count)
  values (sg_private.uid(), p_kind, now(), 1)
  on conflict (user_id, kind) do update set
    count = case when a.window_start < now() - interval '15 minutes'
      then 1 else a.count + 1 end,
    window_start = case when a.window_start < now() - interval '15 minutes'
      then now() else a.window_start end
  returning count into v_count;
  return v_count > p_max;
end
$$;

create function sg_private.is_amount(p jsonb, p_min numeric) returns boolean
language sql immutable set search_path = ''
as $$
  select case when jsonb_typeof(p) = 'number'
    then (p #>> '{}')::numeric between p_min and 999999999999
      and (p #>> '{}')::numeric % 1 = 0
    else false end
$$;

create function sg_private.is_text(p jsonb, p_min integer, p_max integer)
returns boolean
language sql immutable set search_path = ''
as $$
  select case when jsonb_typeof(p) = 'string'
    then char_length(p #>> '{}') between p_min and p_max else false end
$$;

-- {member: amount, ...} naming only people of the group and adding up to p_total.
create function sg_private.is_distribution(
  p_group_id uuid, p jsonb, p_total jsonb
) returns boolean
language plpgsql stable set search_path = ''
as $$
begin
  if jsonb_typeof(p) is distinct from 'object' then return false; end if;
  if exists (
    select 1 from jsonb_each(p) e where not sg_private.is_amount(e.value, 0)
  ) then return false; end if;
  if (select sum((e.value #>> '{}')::numeric) from jsonb_each(p) e)
    is distinct from (p_total #>> '{}')::numeric then return false; end if;
  return not exists (
    select 1 from jsonb_object_keys(p) k where not exists (
      select 1 from public.sg_entries m
      where m.group_id = p_group_id and m.type = 'member' and m.id = k
    )
  );
end
$$;

create function sg_private.is_money(p jsonb) returns boolean
language sql immutable set search_path = ''
as $$
  select sg_private.is_amount(p -> 'amount', 1)
    and coalesce(p ->> 'currency' ~ '^[A-Z]{3}$', false)
$$;

-- No rate at all, or one from the currency of the entry into the one of the
-- group. A rate for other currencies would silently falsify every balance.
create function sg_private.is_rate(p_group_id uuid, p jsonb) returns boolean
language sql stable set search_path = ''
as $$
  select coalesce(jsonb_typeof(p -> 'rate'), 'null') = 'null' or coalesce(
    p -> 'rate' ->> 'value' ~ '^\d{1,12}(\.\d{1,30})?$'
      and p -> 'rate' ->> 'from' = p ->> 'currency'
      and p -> 'rate' ->> 'to' = (
        select g.payload ->> 'currency' from public.sg_entries g
        where g.group_id = p_group_id and g.type = 'group'
      ),
    false
  )
$$;

-- Returns why a document is not acceptable, or null if it is fine. Fields the
-- server does not know are allowed, so newer apps can add some.
create function sg_private.problem(
  p_group_id uuid, p_type text, p_id text, p jsonb, p_deleted boolean
) returns text
language plpgsql stable set search_path = ''
as $$
begin
  if p_id is null or char_length(p_id) not between 1 and 64 then
    return 'invalid_id';
  end if;
  if jsonb_typeof(p) is distinct from 'object' then return 'invalid_payload'; end if;
  if octet_length(p::text) > 30000 then return 'too_large'; end if;
  -- Also in fields the server does not know: a number that a phone cannot hold
  -- would stop every device of the group from reading further.
  if jsonb_path_exists(p, 'strict $.** ? (@.type() == "number"
    && (@ > 1000000000000000 || @ < -1000000000000000))') then
    return 'invalid_number';
  end if;
  if jsonb_path_exists(p, 'strict $.**{10}') then return 'too_deep'; end if;

  if p_type = 'group' then
    if p_id <> p_group_id::text then return 'invalid_id'; end if;
    if p_deleted then return 'not_deletable'; end if;
    if not sg_private.is_text(p -> 'name', 1, 100) then return 'invalid_name'; end if;
    if p ? 'icon' and not sg_private.is_text(p -> 'icon', 0, 40) then
      return 'invalid_icon';
    end if;
    if not coalesce(p ->> 'currency' ~ '^[A-Z]{3}$', false) then
      return 'invalid_currency';
    end if;
    -- Stored rates point to this currency.
    if exists (
      select 1 from public.sg_entries g
      where g.group_id = p_group_id and g.type = 'group'
        and g.payload ->> 'currency' <> p ->> 'currency'
    ) and exists (
      select 1 from public.sg_entries e
      where e.group_id = p_group_id
        and e.type in ('expense', 'payment', 'recurring') and not e.deleted
    ) then return 'currency_locked'; end if;
    return null;
  end if;

  if p_type = 'member' then
    -- Members stay part of the history; they are marked as removed instead.
    if p_deleted then return 'not_deletable'; end if;
    if not sg_private.is_text(p -> 'name', 1, 60) then return 'invalid_name'; end if;
    return null;
  end if;

  if p_type not in ('expense', 'payment', 'recurring') then return 'invalid_type'; end if;
  if p_deleted then return null; end if;

  if p_type = 'recurring' then
    if not coalesce(p ->> 'unit' in ('week', 'month', 'year'), false)
      or not sg_private.is_amount(p -> 'every', 1)
      or (p ->> 'every')::numeric > 1000
      or not coalesce(p ->> 'start' ~ '^\d{4}-\d\d-\d\d$', false)
    then return 'invalid_schedule'; end if;
    return sg_private.problem(p_group_id, 'expense', p_id, p -> 'template', false);
  end if;

  if not sg_private.is_money(p) then return 'invalid_amount'; end if;
  if not sg_private.is_rate(p_group_id, p) then return 'invalid_rate'; end if;
  if not coalesce(p ->> 'date' ~ '^\d{4}-\d\d-\d\d$', false) then
    return 'invalid_date';
  end if;
  if not sg_private.is_text(p -> 'note', 0, 4000) then return 'invalid_note'; end if;

  if p_type = 'payment' then
    if not coalesce(p ->> 'from' <> p ->> 'to', false) or (
      select count(*) from public.sg_entries m
      where m.group_id = p_group_id and m.type = 'member'
        and m.id in (p ->> 'from', p ->> 'to')
    ) <> 2 then return 'invalid_people'; end if;
    return null;
  end if;

  if not sg_private.is_text(p -> 'title', 0, 200) then return 'invalid_title'; end if;
  if not sg_private.is_distribution(p_group_id, p -> 'payers', p -> 'amount') then
    return 'invalid_payers';
  end if;
  if not sg_private.is_distribution(p_group_id, p -> 'shares', p -> 'amount') then
    return 'invalid_shares';
  end if;
  return null;
end
$$;

create function sg_private.change_json(c public.sg_changes) returns jsonb
language sql immutable set search_path = ''
as $$
  select jsonb_build_object(
    'seq', c.seq, 'op_id', c.op_id, 'type', c.type, 'id', c.entry_id,
    'version', c.version, 'deleted', c.deleted, 'payload', c.payload,
    'member_id', c.member_id, 'at', c.at
  )
$$;

-- ------------------------------------------------------------------ sync

create function public.sg_create_group(p_group_id uuid, p_member_id text)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := sg_private.uid();
begin
  if (select count(*) from public.sg_memberships where user_id = v_uid) >= 100 then
    raise exception 'sg_too_many_groups' using errcode = '54000';
  end if;
  insert into public.sg_groups (id, created_by) values (p_group_id, v_uid)
    on conflict do nothing;
  if found then
    insert into public.sg_memberships (group_id, user_id, member_id, role)
      values (p_group_id, v_uid, left(p_member_id, 64), 'owner');
  elsif not sg_private.is_member(p_group_id) then
    raise exception 'sg_denied' using errcode = '42501';
  end if;
end
$$;

-- Applies up to 200 changes in order. Each one gets its own answer:
--   accepted  stored now, or stored earlier under the same op_id
--   conflict  somebody else was faster; contains the current state
--   rejected  not valid, sending it again is pointless
create function public.sg_push(p_group_id uuid, p_ops jsonb) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_me public.sg_memberships := sg_private.enter(p_group_id);
  v_seq bigint;
  v_bytes bigint;
  v_op jsonb;
  v_op_id uuid;
  v_type text;
  v_id text;
  v_deleted boolean;
  v_version integer;
  v_current public.sg_changes;
  v_problem text;
  v_results jsonb := '[]';
begin
  if jsonb_typeof(p_ops) is distinct from 'array'
    or jsonb_array_length(p_ops) > 200 then
    raise exception 'sg_invalid_request' using errcode = '22023';
  end if;
  select seq, bytes into v_seq, v_bytes
    from public.sg_groups where id = p_group_id;

  for v_op in select value from jsonb_array_elements(p_ops) loop
    v_op_id := (v_op ->> 'op_id')::uuid;
    v_type := v_op ->> 'type';
    v_id := v_op ->> 'id';
    v_deleted := coalesce((v_op ->> 'deleted')::boolean, false);

    select version into v_version from public.sg_changes
      where group_id = p_group_id and op_id = v_op_id;
    if found then
      v_results := v_results || jsonb_build_object(
        'op_id', v_op_id, 'status', 'accepted', 'version', v_version);
      continue;
    end if;

    select c.* into v_current
      from public.sg_entries e join public.sg_changes c
        on c.group_id = e.group_id and c.type = e.type
          and c.entry_id = e.id and c.version = e.version
      where e.group_id = p_group_id and e.type = v_type and e.id = v_id;
    v_version := case when found then v_current.version else 0 end;
    if coalesce((v_op ->> 'base_version')::integer, 0) <> v_version then
      if v_version = 0 then
        v_results := v_results || jsonb_build_object(
          'op_id', v_op_id, 'status', 'rejected', 'reason', 'unknown_entry');
      else
        v_results := v_results || jsonb_build_object(
          'op_id', v_op_id, 'status', 'conflict',
          'current', sg_private.change_json(v_current));
      end if;
      continue;
    end if;

    v_problem := sg_private.problem(
      p_group_id, v_type, v_id, v_op -> 'payload', v_deleted);
    -- 20 MB are roughly 30,000 changes.
    if v_problem is null and (v_seq >= 100000 or v_bytes >= 20000000) then
      v_problem := 'group_full';
    end if;
    if v_problem is not null then
      v_results := v_results || jsonb_build_object(
        'op_id', v_op_id, 'status', 'rejected', 'reason', v_problem);
      continue;
    end if;

    v_seq := v_seq + 1;
    v_bytes := v_bytes + octet_length((v_op -> 'payload')::text);
    v_version := v_version + 1;
    insert into public.sg_changes (
      group_id, seq, op_id, type, entry_id, version, deleted, payload, user_id,
      member_id
    ) values (
      p_group_id, v_seq, v_op_id, v_type, v_id, v_version, v_deleted,
      v_op -> 'payload', v_me.user_id, v_me.member_id
    );
    insert into public.sg_entries (group_id, type, id, version, deleted, payload)
      values (p_group_id, v_type, v_id, v_version, v_deleted, v_op -> 'payload')
      on conflict (group_id, type, id) do update set
        version = excluded.version, deleted = excluded.deleted,
        payload = excluded.payload;
    v_results := v_results || jsonb_build_object(
      'op_id', v_op_id, 'status', 'accepted', 'version', v_version);
  end loop;

  update public.sg_groups set seq = v_seq, bytes = v_bytes
    where id = p_group_id and seq <> v_seq;
  return v_results;
end
$$;

create function public.sg_pull(
  p_group_id uuid, p_after bigint, p_limit integer default 500
) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_changes jsonb;
  v_cursor bigint;
begin
  perform sg_private.uid();
  if not sg_private.is_member(p_group_id) then
    raise exception 'sg_denied' using errcode = '42501';
  end if;
  select coalesce(jsonb_agg(sg_private.change_json(c) order by c.seq), '[]'),
      coalesce(max(c.seq), p_after)
    into v_changes, v_cursor
    from (
      select * from public.sg_changes
      where group_id = p_group_id and seq > p_after
      order by seq limit least(greatest(p_limit, 1), 500)
    ) c;
  return jsonb_build_object(
    'changes', v_changes, 'cursor', v_cursor,
    'has_more', exists (
      select 1 from public.sg_changes
      where group_id = p_group_id and seq > v_cursor
    )
  );
end
$$;

-- ---------------------------------------------------------------- access

create function public.sg_my_groups()
returns table (group_id uuid, member_id text, role text)
language sql stable security definer set search_path = ''
as $$
  select m.group_id, m.member_id, m.role from public.sg_memberships m
  where m.user_id = sg_private.uid()
$$;

create function public.sg_set_my_member(p_group_id uuid, p_member_id text)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_me public.sg_memberships := sg_private.enter(p_group_id);
begin
  if not exists (
    select 1 from public.sg_entries
    where group_id = p_group_id and type = 'member' and id = p_member_id
  ) then
    raise exception 'sg_unknown_member' using errcode = '22023';
  end if;
  update public.sg_memberships set member_id = p_member_id
    where group_id = p_group_id and person = v_me.person;
end
$$;

-- Who has access and by whose invitation. The ids are only good for this group;
-- user ids stay private.
create function public.sg_list_access(p_group_id uuid)
returns table (
  id uuid, member_id text, role text, joined_at timestamptz, is_me boolean,
  person uuid, invited_by uuid
)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not sg_private.is_member(p_group_id) then
    raise exception 'sg_denied' using errcode = '42501';
  end if;
  return query
    select m.id, m.member_id, m.role, m.joined_at,
      m.user_id = sg_private.uid(), m.person, m.invited_by
    from public.sg_memberships m where m.group_id = p_group_id
    order by m.joined_at;
end
$$;

-- Takes access away at once, from all devices of the person. Open invitations
-- end too, otherwise the person could come straight back. With p_with_invited
-- everybody goes who came by an invitation of this person, directly or not.
create function public.sg_remove_access(
  p_group_id uuid, p_access_id uuid, p_with_invited boolean default false
) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_me public.sg_memberships := sg_private.enter(p_group_id);
  v_person uuid;
begin
  if v_me.role <> 'owner' or v_me.id = p_access_id then
    raise exception 'sg_denied' using errcode = '42501';
  end if;
  select person into v_person from public.sg_memberships
    where group_id = p_group_id and id = p_access_id;
  if v_person = v_me.person then
    -- For themselves the owner picks single devices, such as a lost phone.
    delete from public.sg_memberships
      where group_id = p_group_id and id = p_access_id;
  else
    with recursive gone (person) as (
      select v_person
      union
      select m.person from public.sg_memberships m
        join gone g on m.invited_by = g.person
        where p_with_invited and m.group_id = p_group_id
          and m.person <> v_me.person
    )
    delete from public.sg_memberships m
      using gone g where m.group_id = p_group_id and m.person = g.person;
  end if;
  update public.sg_invites set revoked_at = now()
    where group_id = p_group_id and revoked_at is null;
end
$$;

create function public.sg_leave_group(p_group_id uuid) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_me public.sg_memberships := sg_private.enter(p_group_id);
begin
  delete from public.sg_memberships where id = v_me.id;
end
$$;

-- Whatever the reason access ends, also when a user is deleted by hand: a group
-- without anybody goes, and a group without an owner gets one. When the last
-- device of a person goes, their invitations end, and whom they invited counts
-- as invited by whoever invited them. So the chain never breaks.
create function sg_private.access_ended() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  perform 1 from public.sg_groups where id = old.group_id for update;
  if not exists (
    select 1 from public.sg_memberships where group_id = old.group_id
  ) then
    delete from public.sg_groups where id = old.group_id;
    return null;
  end if;
  if not exists (
    select 1 from public.sg_memberships
    where group_id = old.group_id and person = old.person
  ) then
    update public.sg_invites set revoked_at = now()
      where group_id = old.group_id and person = old.person
        and revoked_at is null;
    update public.sg_memberships set invited_by = old.invited_by
      where group_id = old.group_id and invited_by = old.person;
  end if;
  if not exists (
    select 1 from public.sg_memberships
    where group_id = old.group_id and role = 'owner'
  ) then
    update public.sg_memberships set role = 'owner' where id = (
      select id from public.sg_memberships where group_id = old.group_id
      order by person = old.person desc, joined_at, id limit 1
    );
  end if;
  return null;
end
$$;
create trigger sg_access_ended after delete on public.sg_memberships
  for each row execute function sg_private.access_ended();

create function public.sg_delete_group(p_group_id uuid) returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if (sg_private.enter(p_group_id)).role <> 'owner' then
    raise exception 'sg_denied' using errcode = '42501';
  end if;
  delete from public.sg_groups where id = p_group_id;
end
$$;

-- ----------------------------------------------------------- invitations

create function public.sg_create_invite(
  p_group_id uuid, p_days integer default 7, p_max_uses integer default 20
) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_me public.sg_memberships := sg_private.enter(p_group_id);
  v_code text := sg_private.random_code(12);
  v_invite public.sg_invites;
begin
  if (
    select count(*) from public.sg_invites
    where group_id = p_group_id and revoked_at is null and expires_at > now()
  ) >= 50 then
    raise exception 'sg_too_many_invites' using errcode = '54000';
  end if;
  insert into public.sg_invites (
    group_id, token_hash, created_by, person, expires_at, max_uses
  ) values (
    p_group_id, sg_private.code_hash(v_code), v_me.user_id, v_me.person,
    now() + make_interval(days => least(greatest(p_days, 1), 30)),
    least(greatest(p_max_uses, 1), 100)
  ) returning * into v_invite;
  return jsonb_build_object(
    'id', v_invite.id, 'code', v_code, 'expires_at', v_invite.expires_at,
    'max_uses', v_invite.max_uses
  );
end
$$;

create function public.sg_list_invites(p_group_id uuid)
returns table (
  id uuid, created_at timestamptz, expires_at timestamptz, uses integer,
  max_uses integer
)
language plpgsql stable security definer set search_path = ''
as $$
begin
  if not sg_private.is_member(p_group_id) then
    raise exception 'sg_denied' using errcode = '42501';
  end if;
  return query
    select i.id, i.created_at, i.expires_at, i.uses, i.max_uses
    from public.sg_invites i
    where i.group_id = p_group_id and i.revoked_at is null
      and i.expires_at > now() and i.uses < i.max_uses
    order by i.created_at desc;
end
$$;

create function public.sg_revoke_invite(p_group_id uuid, p_invite_id uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  perform sg_private.enter(p_group_id);
  update public.sg_invites set revoked_at = now()
    where id = p_invite_id and group_id = p_group_id and revoked_at is null;
end
$$;

create function sg_private.invite_status(i public.sg_invites) returns text
language sql stable set search_path = ''
as $$
  select case
    when i.id is null then 'invalid'
    when i.revoked_at is not null then 'revoked'
    when i.expires_at <= now() then 'expired'
    when i.uses >= i.max_uses then 'used_up'
    else 'ok' end
$$;

-- Shows just enough to decide whether to join: name and number of people.
create function public.sg_preview_invite(p_code text) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_invite public.sg_invites;
  v_status text;
begin
  if sg_private.throttled('code', 20) then
    return jsonb_build_object('status', 'throttled');
  end if;
  select * into v_invite from public.sg_invites
    where token_hash = sg_private.code_hash(p_code);
  v_status := sg_private.invite_status(v_invite);
  if v_status <> 'ok' then return jsonb_build_object('status', v_status); end if;
  return jsonb_build_object(
    'status', 'ok',
    'group_name', (
      select payload ->> 'name' from public.sg_entries
      where group_id = v_invite.group_id and type = 'group'
    ),
    'member_count', (
      select count(*) from public.sg_entries
      where group_id = v_invite.group_id and type = 'member'
        and payload -> 'removed' is distinct from 'true'::jsonb
    ),
    'expires_at', v_invite.expires_at
  );
end
$$;

create function public.sg_redeem_invite(p_code text) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := sg_private.uid();
  v_invite public.sg_invites;
  v_status text;
begin
  if sg_private.throttled('code', 20) then
    return jsonb_build_object('status', 'throttled');
  end if;
  select * into v_invite from public.sg_invites
    where token_hash = sg_private.code_hash(p_code);
  if found then
    -- Same lock order as everywhere: group first.
    perform 1 from public.sg_groups where id = v_invite.group_id for update;
    select * into v_invite from public.sg_invites where id = v_invite.id for update;
  end if;
  v_status := sg_private.invite_status(v_invite);
  if v_status in ('ok', 'used_up') and sg_private.is_member(v_invite.group_id) then
    return jsonb_build_object('status', 'ok', 'group_id', v_invite.group_id);
  end if;
  if v_status <> 'ok' then return jsonb_build_object('status', v_status); end if;
  if (
    select count(*) from public.sg_memberships where group_id = v_invite.group_id
  ) >= 200 then
    return jsonb_build_object('status', 'full');
  end if;
  insert into public.sg_memberships (group_id, user_id, invited_by)
    values (v_invite.group_id, v_uid, v_invite.person);
  update public.sg_invites set uses = uses + 1 where id = v_invite.id;
  return jsonb_build_object('status', 'ok', 'group_id', v_invite.group_id);
end
$$;

-- -------------------------------------------- second device and recovery

-- There is no account to log in to. This code is the key to all groups of a
-- user; a new code replaces the old one.
create function public.sg_create_recovery_code() returns text
language plpgsql security definer set search_path = ''
as $$
declare
  v_code text := sg_private.random_code(20);
begin
  insert into public.sg_recovery_codes (user_id, code_hash)
    values (sg_private.uid(), sg_private.code_hash(v_code))
    on conflict (user_id) do update set
      code_hash = excluded.code_hash, created_at = now();
  return v_code;
end
$$;

create function public.sg_delete_recovery_code() returns void
language sql security definer set search_path = ''
as $$
  delete from public.sg_recovery_codes where user_id = sg_private.uid()
$$;

-- Gives the calling device access to the same groups, as the same person.
create function public.sg_redeem_recovery_code(p_code text) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := sg_private.uid();
  v_owner uuid;
begin
  if sg_private.throttled('code', 20) then
    return jsonb_build_object('status', 'throttled');
  end if;
  select user_id into v_owner from public.sg_recovery_codes
    where code_hash = sg_private.code_hash(p_code);
  if not found then return jsonb_build_object('status', 'invalid'); end if;
  insert into public.sg_memberships (
    group_id, user_id, member_id, role, person, invited_by
  )
    select group_id, v_uid, member_id, role, person, invited_by
    from public.sg_memberships where user_id = v_owner
    on conflict (group_id, user_id) do nothing;
  return jsonb_build_object('status', 'ok');
end
$$;

-- Removes the user and every group nobody else uses. What the user entered in
-- shared groups stays there, without a link to the user.
create function public.sg_delete_account() returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_uid uuid := sg_private.uid();
  v_group uuid;
begin
  for v_group in
    select group_id from public.sg_memberships where user_id = v_uid
    order by group_id
  loop
    perform public.sg_leave_group(v_group);
  end loop;
  delete from auth.users where id = v_uid;
end
$$;

-- ---------------------------------------------------------------- grants

do $$
declare
  f regprocedure;
begin
  for f in
    select p.oid::regprocedure from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'sg_private'
      or (n.nspname = 'public' and p.proname like 'sg\_%')
  loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
  for f in
    select p.oid::regprocedure from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname like 'sg\_%'
  loop
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end
$$;
-- Used by the policy above, which runs with the rights of the caller.
grant execute on function sg_private.is_member(uuid) to authenticated;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.sg_groups;
  end if;
end
$$;
