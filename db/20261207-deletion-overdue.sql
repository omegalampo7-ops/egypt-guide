-- Copyright (c) 2026 OMEGA Song (أوميجا سونج). All rights reserved.
-- This file is part of Egypt Guide (مرشد مصر), proprietary software.
-- Copying, modification or distribution without written permission is prohibited.
-- See the LICENSE file in the repository root. Contact: omegasong9@gmail.com

-- The app promises deletion within 30 days. Until now nothing in the system knew how old a request was,
-- so a request could sit for ever and the owner would never see that it is late.
-- This replaces admin_deletion_requests with the same rows plus two read-only fields:
--   age_days  whole days since the request arrived
--   overdue   true when the request is not done and is older than 30 days
-- Nothing is written here; the function only reads.
create or replace function public.admin_deletion_requests(p_key text)
returns json language plpgsql security definer set search_path to 'public' as $$
begin
  if not exists (select 1 from public.admin_keys where k = p_key) then raise exception 'not authorized'; end if;
  return coalesce((
    select json_agg(x order by
      case when x.overdue then 0 when x.status = 'new' then 1 else 2 end, x.created_at asc)
    from (
      select d.id, d.install_id, d.tourist_key, d.note, d.status, d.created_at, d.done_at,
             floor(extract(epoch from (now() - d.created_at)) / 86400)::int as age_days,
             (d.status <> 'done' and d.created_at < now() - interval '30 days') as overdue
      from public.deletion_requests d order by d.created_at desc limit 500
    ) x), '[]'::json);
end $$;
grant execute on function public.admin_deletion_requests(text) to anon, authenticated;
