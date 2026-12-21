-- Shares are stored as plain text again (no encryption), under a short id picked
-- by the server, for any whole number of days from 1 to 180.
-- Run after 0002 (SQL Editor -> paste -> Run). Safe to re-run.

-- Encrypted rows can't be converted (the server never had their keys); drop them.
delete from public.shares where id ~ '^[0-9a-f]{32}$';

alter table public.shares drop column if exists data;
alter table public.shares add column if not exists code text not null
  check (octet_length(code) between 1 and 100000);
alter table public.shares drop constraint if exists shares_id_check;
alter table public.shares add constraint shares_id_check check (id ~ '^[2-9a-hjkmnp-z]{12}$');

drop function if exists public.create_share(text, text, int);
drop function if exists public.get_share(text);

-- Stores a diagram and returns its id. A global cap of 500 shares per hour stops
-- a script filling the database.
create or replace function public.create_share(p_code text, p_days int)
returns text language plpgsql security definer set search_path = '' as $$
declare
  alphabet constant text := '23456789abcdefghjkmnpqrstuvwxyz';  -- no 0/1/i/l/o
  v_id text := '';
  b bytea := extensions.gen_random_bytes(12);
begin
  if p_days is null or p_days not between 1 and 180 then raise exception 'days must be from 1 to 180'; end if;
  if p_code is null or p_code = '' then raise exception 'diagram is empty'; end if;
  if octet_length(p_code) > 100000 then raise exception 'diagram is over 100 KB'; end if;
  if (select count(*) from public.shares where created_at > now() - interval '1 hour') >= 500 then
    raise exception 'too many new shares, try again in an hour';
  end if;

  for i in 0..11 loop
    v_id := v_id || substr(alphabet, (get_byte(b, i) % 31) + 1, 1);
  end loop;
  insert into public.shares (id, code, expires_at) values (v_id, p_code, now() + make_interval(days => p_days));
  return v_id;
end $$;

-- Returns the diagram and its expiry, or nothing if it doesn't exist or expired.
create or replace function public.get_share(p_id text)
returns table (code text, expires_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select s.code, s.expires_at from public.shares s where s.id = p_id and s.expires_at > now();
$$;

revoke execute on function public.create_share(text, int) from public;
revoke execute on function public.get_share(text)         from public;
grant  execute on function public.create_share(text, int) to anon, authenticated;
grant  execute on function public.get_share(text)         to anon, authenticated;
