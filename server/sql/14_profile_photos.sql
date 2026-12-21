-- Keep image bytes out of profile lists. Each replacement gets a new ID.
set search_path=sm,pg_catalog;
do $$
begin
 if not exists(select from upgrades where version=3) then raise exception 'Apply upgrade 3 first.'; end if;
 if not exists(select from upgrades where version=4) then
   create table profile_photos(
     owner uuid primary key references profiles,
     id uuid not null unique default gen_random_uuid(),
     data text not null);
   alter table profile_photos enable row level security;
   insert into upgrades(version) values(4);
 end if;
end $$;
reset search_path;
