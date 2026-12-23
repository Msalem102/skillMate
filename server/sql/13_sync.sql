set search_path=sm,pg_catalog;
do $$ declare t text;
begin
 if not exists(select from upgrades where version=2) then raise exception 'Apply upgrade 2 first.'; end if;
 if not exists(select from upgrades where version=3) then
   foreach t in array array['profiles','offers','deals','messages','movements','reviews','saved'] loop
     execute format('alter table sm.%I add column sync_xid bigint not null default 0',t);
     execute format('create index on sm.%I(sync_xid)',t);
   end loop;
   alter table reviews add column public_id uuid not null default gen_random_uuid() unique;
   create table cache_resets(scope text primary key, token uuid not null default gen_random_uuid());
   alter table cache_resets enable row level security;
   create index unread_by_deal on messages(deal,author) where not seen;
   insert into upgrades(version) values(3);
 end if;
end $$;

-- The reader resumes from the oldest still-running transaction. Late commits can
-- repeat rows, but cannot disappear in a gap between two refreshes.
create or replace function sm.stamp() returns trigger language plpgsql set search_path=sm,pg_catalog as $$
begin
 new.sync_xid:=pg_current_xact_id()::text::bigint;
 return new;
end $$;
do $$ declare t text;
begin
 foreach t in array array['profiles','offers','deals','messages','movements','reviews','saved'] loop
   execute format('create or replace trigger stamp before insert or update on sm.%I
     for each row execute function sm.stamp()',t);
 end loop;
end $$;

-- A removed public listing must disappear from caches without publishing private IDs.
create or replace function sm.invalidate_cache() returns trigger language plpgsql set search_path=sm,pg_catalog as $$
declare audience text:='all';
begin
 if tg_table_name='saved' then audience:=old.member::text; end if;
 insert into cache_resets(scope) values(audience) on conflict(scope) do update set token=gen_random_uuid();
 return null;
end $$;
create or replace trigger hide_listing after update of active on offers
 for each row when (old.active and not new.active) execute function sm.invalidate_cache();
create or replace trigger forget_listing after delete on offers
 for each row execute function sm.invalidate_cache();
create or replace trigger forget_saved after delete on saved for each row execute function sm.invalidate_cache();
create or replace trigger forget_account after update of auth_id on profiles
 for each row when (new.auth_id is null) execute function sm.invalidate_cache();

-- A deal embeds its notice, hold status, unread count and last message.
create or replace function sm.touch_deal() returns trigger language plpgsql set search_path=sm,pg_catalog as $$
begin
 update deals set sync_xid=0 where id=coalesce(new.deal,old.deal);
 return null;
end $$;
create or replace trigger notice_change after insert or update or delete on offer_notices
 for each row execute function sm.touch_deal();
create or replace trigger hold_change after insert or update on hold_reviews
 for each row execute function sm.touch_deal();
create or replace function sm.touch_members() returns trigger language plpgsql set search_path=sm,pg_catalog as $$
begin
 update profiles set sync_xid=0 where id in (new.requester,new.helper);
 return null;
end $$;
create or replace trigger completion after update of status on deals
 for each row when (new.status='completed' and old.status<>'completed') execute function sm.touch_members();
reset search_path;
