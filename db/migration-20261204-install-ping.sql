-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- A real, countable install signal. One row per install id, no personal data.
create table if not exists public.app_installs (
  install_id text primary key,
  first_seen timestamptz not null default now(),
  last_seen  timestamptz not null default now(),
  opens      integer not null default 1,
  platform   text
);
alter table public.app_installs enable row level security;
-- no policies: anon can only reach it through the function below, never read or list it
revoke all on public.app_installs from anon, authenticated;

create or replace function public.app_ping(p_install text, p_platform text default null)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_install is null or length(p_install) < 8 or length(p_install) > 64 then
    raise exception 'bad install id';
  end if;
  insert into public.app_installs(install_id, platform) values (p_install, p_platform)
  on conflict (install_id) do update set last_seen = now(), opens = public.app_installs.opens + 1;
end;
$$;
revoke all on function public.app_ping(text, text) from public;
grant execute on function public.app_ping(text, text) to anon;
