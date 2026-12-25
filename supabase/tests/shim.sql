-- The parts of Supabase the migration needs, for a plain PostgreSQL.
-- Never used on a real Supabase database.
do $$
begin
  create role anon nologin;
  create role authenticated nologin;
exception when duplicate_object then null;
end
$$;
create schema auth;
grant usage on schema auth to anon, authenticated;
create table auth.users (id uuid primary key);
create function auth.uid() returns uuid language sql stable as $$
  select (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
$$;
-- Supabase grants everything in public to these roles by default. The
-- migration has to take that back, so the shim must do the same.
grant usage on schema public to anon, authenticated;
alter default privileges in schema public grant all on tables to anon, authenticated;
alter default privileges in schema public grant all on functions to anon, authenticated;
create publication supabase_realtime;
