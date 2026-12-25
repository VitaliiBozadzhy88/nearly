-- NEARLY slice 1: accounts, consent, profiles.
--
-- Access model:
--   * Every table has RLS enabled and explicit grants (no reliance on default grants).
--   * Clients never write tables directly. All writes go through RPCs.
--   * public.* RPCs are SECURITY INVOKER wrappers; the privileged bodies live in the
--     `private` schema, which must never be added to the exposed schemas of the Data API.
--   * Expected business failures raise SQLSTATE P0001 with a stable machine code as message.

-- Default-deny for anything created later in this schema.
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke all on sequences from anon, authenticated;
alter default privileges in schema public revoke execute on functions from public, anon, authenticated;

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;
alter default privileges in schema private revoke execute on functions from public;

-- ---------------------------------------------------------------- types
create type public.relationship_intent as enum ('long_term', 'dating', 'friendship_first', 'open_to_see');
create type public.moderation_status  as enum ('pending', 'approved', 'rejected');
create type public.account_status     as enum ('active', 'suspended', 'banned');
create type public.legal_document     as enum ('terms', 'privacy', 'community_guidelines');

-- ---------------------------------------------------------------- tables
create table public.legal_documents (
  document     public.legal_document not null,
  version      text not null check (char_length(version) between 1 and 40),
  url          text not null check (url ~ '^https://'),
  is_current   boolean not null default false,
  published_at timestamptz not null default now(),
  primary key (document, version)
);
comment on table public.legal_documents is
  'Published legal texts. Empty in production until legal review is done; onboarding fails closed without them.';
create unique index legal_documents_one_current on public.legal_documents (document) where is_current;

create table public.user_consents (
  user_id     uuid not null references auth.users (id) on delete cascade,
  document    public.legal_document not null,
  version     text not null,
  accepted_at timestamptz not null default now(),
  primary key (user_id, document, version),
  foreign key (document, version) references public.legal_documents (document, version)
);

create table public.profiles_private (
  user_id        uuid primary key references auth.users (id) on delete cascade,
  birth_date     date not null,
  account_status public.account_status not null default 'active',
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);
comment on column public.profiles_private.birth_date is
  'Self-declared, not verified. Never returned in any payload; only the derived age is.';

create table public.profiles_public (
  user_id           uuid primary key references public.profiles_private (user_id) on delete cascade,
  display_name      text not null check (char_length(display_name) between 2 and 30),
  bio               text not null default '' check (char_length(bio) <= 500),
  city_label        text not null check (char_length(city_label) between 2 and 60),
  intent            public.relationship_intent not null,
  moderation_status public.moderation_status not null default 'pending',
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

create table public.interests (
  id         text primary key check (id ~ '^[a-z_]{2,40}$'),
  label      text not null,
  sort_order smallint not null
);

create table public.profile_interests (
  user_id     uuid not null references public.profiles_public (user_id) on delete cascade,
  interest_id text not null references public.interests (id),
  primary key (user_id, interest_id)
);
create index profile_interests_interest on public.profile_interests (interest_id);

-- An account that declared an under-18 birth date is locked. The date itself is not stored.
create table private.age_gate_locks (
  user_id   uuid primary key references auth.users (id) on delete cascade,
  locked_at timestamptz not null default now()
);

create table private.rate_limit_hits (
  user_id uuid not null references auth.users (id) on delete cascade,
  action  text not null,
  hit_at  timestamptz not null default now()
);
create index rate_limit_hits_lookup on private.rate_limit_hits (user_id, action, hit_at);

-- ---------------------------------------------------------------- RLS + grants
alter table public.legal_documents   enable row level security;
alter table public.user_consents     enable row level security;
alter table public.profiles_private  enable row level security;
alter table public.profiles_public   enable row level security;
alter table public.interests         enable row level security;
alter table public.profile_interests enable row level security;
alter table private.age_gate_locks   enable row level security;
alter table private.rate_limit_hits  enable row level security;

revoke all on all tables in schema public  from anon, authenticated;
revoke all on all tables in schema private from public, anon, authenticated;

-- Legal texts must be readable before sign-in.
grant select on public.legal_documents to anon, authenticated;
create policy legal_documents_select_current on public.legal_documents
  for select to anon, authenticated using (is_current);

grant select on public.interests to authenticated;
create policy interests_select on public.interests
  for select to authenticated using (true);

grant select on public.user_consents to authenticated;
create policy user_consents_select_own on public.user_consents
  for select to authenticated using (user_id = (select auth.uid()));

-- Other members' profiles are intentionally unreadable here. Discover will expose a narrow,
-- block-aware RPC rather than widening this policy.
grant select on public.profiles_public to authenticated;
create policy profiles_public_select_own on public.profiles_public
  for select to authenticated using (user_id = (select auth.uid()));

grant select on public.profile_interests to authenticated;
create policy profile_interests_select_own on public.profile_interests
  for select to authenticated using (user_id = (select auth.uid()));

-- profiles_private: no client grants at all. RLS is on with no policy (deny).

-- ---------------------------------------------------------------- helpers
create function private.require_user() returns uuid
language plpgsql stable security definer set search_path = '' as $$
declare v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  -- A JWT stays valid for a while after its account is deleted.
  if not exists (select 1 from auth.users u where u.id = v_uid) then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;
  return v_uid;
end $$;

create function private.hit_rate_limit(p_user uuid, p_action text, p_max int, p_window interval)
returns void language plpgsql security definer set search_path = '' as $$
begin
  -- Serialises concurrent calls of one user so the count cannot be raced.
  perform pg_advisory_xact_lock(hashtextextended(p_user::text || ':' || p_action, 0));
  delete from private.rate_limit_hits
   where user_id = p_user and action = p_action and hit_at < now() - p_window;
  if (select count(*) from private.rate_limit_hits
       where user_id = p_user and action = p_action) >= p_max then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;
  insert into private.rate_limit_hits (user_id, action) values (p_user, p_action);
end $$;

create function private.age_on(p_birth_date date, p_today date) returns int
language sql immutable set search_path = '' as $$
  select extract(year from age(p_today, p_birth_date))::int
$$;

-- Off-platform contact details and links are the most common scam/spam vector in profiles.
create function private.contains_contact_info(p_text text) returns boolean
language sql immutable set search_path = '' as $$
  select p_text ~* '(https?://|www\.|[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}|(^|\s)@[a-z0-9_.]{3,}|(\d[\s().-]*){7,})'
$$;

create function private.normalize_line(p_text text) returns text
language sql immutable set search_path = '' as $$
  select btrim(regexp_replace(coalesce(p_text, ''), '\s+', ' ', 'g'))
$$;

create function private.validate_profile(
  p_display_name text, p_city_label text, p_bio text, p_intent text, p_interest_ids text[]
) returns void language plpgsql stable security definer set search_path = '' as $$
begin
  if char_length(p_display_name) not between 2 and 30
     or p_display_name ~ '[0-9<>]' or private.contains_contact_info(p_display_name) then
    raise exception 'display_name_invalid' using errcode = 'P0001';
  end if;
  if char_length(p_city_label) not between 2 and 60
     or p_city_label ~ '[0-9<>]' or private.contains_contact_info(p_city_label) then
    raise exception 'city_invalid' using errcode = 'P0001';
  end if;
  if char_length(p_bio) > 500 then
    raise exception 'bio_too_long' using errcode = 'P0001';
  end if;
  if private.contains_contact_info(p_bio) then
    raise exception 'bio_contains_contact_info' using errcode = 'P0001';
  end if;
  if p_intent is null or p_intent <> all (enum_range(null::public.relationship_intent)::text[]) then
    raise exception 'intent_invalid' using errcode = 'P0001';
  end if;
  if coalesce(cardinality(p_interest_ids), 0) not between 3 and 8
     or (select count(distinct i.id) from public.interests i where i.id = any (p_interest_ids))
        <> cardinality(p_interest_ids) then
    raise exception 'interests_invalid' using errcode = 'P0001';
  end if;
end $$;

-- ---------------------------------------------------------------- account snapshot
create function private.get_my_account() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v_uid     uuid := private.require_user();
  v_private public.profiles_private;
  v_missing jsonb;
  v_profile jsonb;
  v_step    text;
begin
  select * into v_private from public.profiles_private where user_id = v_uid;

  select coalesce(jsonb_agg(jsonb_build_object(
           'document', d.document, 'version', d.version, 'url', d.url) order by d.document), '[]')
    into v_missing
    from public.legal_documents d
   where d.is_current
     and not exists (select 1 from public.user_consents c
                      where c.user_id = v_uid and c.document = d.document and c.version = d.version);

  select jsonb_build_object(
           'display_name', p.display_name,
           'age', private.age_on(v_private.birth_date, (now() at time zone 'utc')::date),
           'bio', p.bio,
           'city_label', p.city_label,
           'intent', p.intent,
           'moderation_status', p.moderation_status,
           'interest_ids', coalesce((select jsonb_agg(pi.interest_id order by i.sort_order)
                                       from public.profile_interests pi
                                       join public.interests i on i.id = pi.interest_id
                                      where pi.user_id = v_uid), '[]'))
    into v_profile
    from public.profiles_public p where p.user_id = v_uid;

  v_step := case
    when exists (select 1 from private.age_gate_locks l where l.user_id = v_uid) then 'under_age'
    when v_private.account_status in ('suspended', 'banned') then v_private.account_status::text
    when (select count(*) from public.legal_documents where is_current)
         < cardinality(enum_range(null::public.legal_document)) then 'legal_unavailable'
    when jsonb_array_length(v_missing) > 0 then 'consent_required'
    when v_profile is null then 'profile_required'
    else 'complete'
  end;

  return jsonb_build_object('step', v_step, 'pending_documents', v_missing, 'profile', v_profile);
end $$;

-- ---------------------------------------------------------------- mutations
-- p_documents: {"terms": "<version>", ...}. The client states which versions it displayed, so a
-- document republished while the screen was open is not silently accepted.
create function private.accept_documents(p_documents jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.require_user();
begin
  if jsonb_typeof(p_documents) is distinct from 'object' or p_documents = '{}'::jsonb then
    raise exception 'consent_invalid' using errcode = 'P0001';
  end if;
  if exists (
    select 1 from jsonb_each_text(p_documents) e
     where not exists (select 1 from public.legal_documents d
                        where d.document::text = e.key and d.version = e.value and d.is_current)
  ) then
    raise exception 'consent_outdated' using errcode = 'P0001';
  end if;
  insert into public.user_consents (user_id, document, version)
  select v_uid, e.key::public.legal_document, e.value from jsonb_each_text(p_documents) e
  on conflict do nothing;
  return private.get_my_account();
end $$;

create function private.require_step(p_step text) returns void
language plpgsql stable security definer set search_path = '' as $$
declare v_step text := private.get_my_account() ->> 'step';
begin
  if v_step <> p_step then
    raise exception 'step_%', v_step using errcode = 'P0001';
  end if;
end $$;

create function private.write_interests(p_user uuid, p_interest_ids text[]) returns void
language sql security definer set search_path = '' as $$
  delete from public.profile_interests where user_id = p_user and interest_id <> all (p_interest_ids);
  insert into public.profile_interests (user_id, interest_id)
  select p_user, unnest(p_interest_ids) on conflict do nothing;
$$;

create function private.create_profile(
  p_display_name text, p_birth_date date, p_city_label text, p_bio text, p_intent text, p_interest_ids text[]
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_uid   uuid := private.require_user();
  v_name  text := private.normalize_line(p_display_name);
  v_city  text := private.normalize_line(p_city_label);
  v_bio   text := btrim(coalesce(p_bio, ''), E' \n\r\t');
  v_today date := (now() at time zone 'utc')::date;
begin
  perform private.require_step('profile_required');
  perform private.hit_rate_limit(v_uid, 'create_profile', 20, interval '1 hour');
  if p_birth_date is null or p_birth_date > v_today or p_birth_date < v_today - interval '110 years' then
    raise exception 'birth_date_invalid' using errcode = 'P0001';
  end if;
  perform private.validate_profile(v_name, v_city, v_bio, p_intent, p_interest_ids);

  if private.age_on(p_birth_date, v_today) < 18 then
    -- Returned, not raised: an exception would roll the lock back.
    insert into private.age_gate_locks (user_id) values (v_uid) on conflict do nothing;
    return private.get_my_account();
  end if;

  insert into public.profiles_private (user_id, birth_date) values (v_uid, p_birth_date);
  insert into public.profiles_public (user_id, display_name, bio, city_label, intent)
  values (v_uid, v_name, v_bio, v_city, p_intent::public.relationship_intent);
  perform private.write_interests(v_uid, p_interest_ids);
  return private.get_my_account();
end $$;

-- The birth date is deliberately not editable after creation.
create function private.update_profile(
  p_display_name text, p_city_label text, p_bio text, p_intent text, p_interest_ids text[]
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_uid  uuid := private.require_user();
  v_name text := private.normalize_line(p_display_name);
  v_city text := private.normalize_line(p_city_label);
  v_bio  text := btrim(coalesce(p_bio, ''), E' \n\r\t');
begin
  perform private.require_step('complete');
  perform private.hit_rate_limit(v_uid, 'update_profile', 30, interval '1 hour');
  perform private.validate_profile(v_name, v_city, v_bio, p_intent, p_interest_ids);

  update public.profiles_public p
     set display_name = v_name, city_label = v_city, bio = v_bio,
         intent = p_intent::public.relationship_intent,
         -- Changed free text needs a new review; changing only intent/interests does not.
         moderation_status = case when (p.display_name, p.city_label, p.bio) is distinct from (v_name, v_city, v_bio)
                                  then 'pending' else p.moderation_status end,
         updated_at = now()
   where p.user_id = v_uid;
  perform private.write_interests(v_uid, p_interest_ids);
  return private.get_my_account();
end $$;

create function private.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := private.require_user();
begin
  -- Every NEARLY table references auth.users with ON DELETE CASCADE.
  delete from auth.users where id = v_uid;
end $$;

-- ---------------------------------------------------------------- exposed API
create function public.get_my_account() returns jsonb
language sql stable security invoker set search_path = '' as $$ select private.get_my_account() $$;

create function public.accept_documents(p_documents jsonb) returns jsonb
language sql security invoker set search_path = '' as $$ select private.accept_documents(p_documents) $$;

create function public.create_profile(
  p_display_name text, p_birth_date date, p_city_label text, p_bio text, p_intent text, p_interest_ids text[]
) returns jsonb language sql security invoker set search_path = '' as $$
  select private.create_profile(p_display_name, p_birth_date, p_city_label, p_bio, p_intent, p_interest_ids)
$$;

create function public.update_profile(
  p_display_name text, p_city_label text, p_bio text, p_intent text, p_interest_ids text[]
) returns jsonb language sql security invoker set search_path = '' as $$
  select private.update_profile(p_display_name, p_city_label, p_bio, p_intent, p_interest_ids)
$$;

create function public.delete_my_account() returns void
language sql security invoker set search_path = '' as $$ select private.delete_my_account() $$;

-- Explicit revokes: schema-scoped default privileges cannot remove the built-in PUBLIC execute grant.
revoke execute on all functions in schema private from public, anon, authenticated;
revoke execute on all functions in schema public  from public, anon;
grant execute on function
  private.get_my_account(), private.accept_documents(jsonb),
  private.create_profile(text, date, text, text, text, text[]),
  private.update_profile(text, text, text, text, text[]), private.delete_my_account()
  to authenticated;
grant execute on function
  public.get_my_account(), public.accept_documents(jsonb),
  public.create_profile(text, date, text, text, text, text[]),
  public.update_profile(text, text, text, text, text[]), public.delete_my_account()
  to authenticated;

-- ---------------------------------------------------------------- reference data
insert into public.interests (id, label, sort_order) values
  ('coffee','Coffee',1),('cooking','Cooking',2),('wine','Wine',3),('live_music','Live music',4),
  ('art','Art & museums',5),('theatre','Theatre',6),('film','Film',7),('books','Books',8),
  ('photography','Photography',9),('design','Design',10),('dancing','Dancing',11),('travel','Travel',12),
  ('hiking','Hiking',13),('running','Running',14),('cycling','Cycling',15),('yoga','Yoga',16),
  ('climbing','Climbing',17),('sailing','Sailing',18),('football','Football',19),('gaming','Gaming',20),
  ('technology','Technology',21),('languages','Languages',22),('volunteering','Volunteering',23),
  ('dogs','Dogs',24),('cats','Cats',25),('gardening','Gardening',26);
