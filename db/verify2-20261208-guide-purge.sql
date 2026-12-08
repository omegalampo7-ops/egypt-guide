-- One result set with every check, so nothing depends on how the editor shows multiple statements.
-- The test rows live inside the transaction and are rolled back at the end.
begin;

with g as (
  insert into public.guides (name, city, bio, languages, price_per_day, license_no, phone, photo, guide_key, status)
  values ('TEST purge','Cairo','x','ar',100,'TEST-PURGE-1','01000000002','x','testkey-purge-1','approved')
  returning id
), b as (
  insert into public.bookings (guide_id, tourist_name, tourist_contact, tourist_key, start_date, days, people, status, agreed_price)
  select id, 'TEST tourist 1', '01000000000', 'testkey-tourist-1', current_date + 1, 1, 1, 'requested', 0 from g
  union all
  select id, 'TEST tourist 2', '01000000001', 'testkey-tourist-2', current_date - 5, 1, 1, 'completed', 100 from g
  returning id
), p as (
  insert into public.posts (author_kind, author_name, author_key, body, city)
  select 'guide', 'TEST purge', 'testkey-purge-1', 'TEST post', 'Cairo' from g returning id
), r as (
  update public.bookings set rating = 5, review = 'TEST review'
   where tourist_key = 'testkey-tourist-2' returning id
), run as (
  select public.purge_guide_rows((select id from g)) as purge_result
)
select json_build_object(
  'guide_id_column', (select count(*) from information_schema.columns
                       where table_schema='public' and table_name='deletion_requests' and column_name='guide_id'),
  'functions_found', (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                       where n.nspname='public' and p.proname in
                         ('purge_guide_rows','delete_own_guide','create_guide_deletion_request','admin_purge_install')),
  'purge_result', (select purge_result from run),
  'booking_requested', (select json_build_object('status', status, 'guide_unlinked', guide_id is null,
                                                 'rating', rating, 'review', review)
                          from public.bookings where tourist_key='testkey-tourist-1'),
  'booking_completed', (select json_build_object('status', status, 'guide_unlinked', guide_id is null,
                                                 'rating', rating, 'review', review)
                          from public.bookings where tourist_key='testkey-tourist-2'),
  'guide_rows_left', (select count(*) from public.guides where license_no='TEST-PURGE-1'),
  'posts_left', (select count(*) from public.posts where author_key='testkey-purge-1')
) as result;

rollback;
