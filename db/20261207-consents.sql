-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- A record of who agreed to the terms, which version, and when. The app has no accounts, so "who" is
-- the anonymous install id the app already makes on first launch. Only agreements are written here:
-- a person who says no is not recorded at all, and nothing leaves the phone before they say yes.
create table if not exists public.consents (
  id uuid primary key default gen_random_uuid(),
  install_id text not null,
  terms_version text not null,
  accepted boolean not null default true,
  app_version text,
  created_at timestamptz not null default now(),
  unique (install_id, terms_version)
);
alter table public.consents enable row level security;
revoke all on table public.consents from anon, authenticated;

create or replace function public.record_consent(p_install text, p_version text, p_app_version text default null)
returns void language plpgsql security definer set search_path to 'public' as $$
begin
  if coalesce(length(btrim(p_install)), 0) < 8 then raise exception 'install id required'; end if;
  if coalesce(length(btrim(p_version)), 0) = 0 then raise exception 'terms version required'; end if;
  insert into public.consents (install_id, terms_version, accepted, app_version)
  values (btrim(p_install), btrim(p_version), true, nullif(btrim(coalesce(p_app_version, '')), ''))
  on conflict (install_id, terms_version) do nothing;
end $$;
grant execute on function public.record_consent(text, text, text) to anon, authenticated;

create or replace function public.admin_consents(p_key text)
returns json language plpgsql security definer set search_path to 'public' as $$
begin
  if not exists (select 1 from public.admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  return coalesce((
    select json_agg(x order by x.created_at desc)
    from (
      select c.install_id, c.terms_version, c.accepted, c.app_version, c.created_at
      from public.consents c order by c.created_at desc limit 500
    ) x), '[]'::json);
end $$;
grant execute on function public.admin_consents(text) to anon, authenticated;
