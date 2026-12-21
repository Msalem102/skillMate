-- Keep old wording intact. Relative text such as "Friday" has no reliable
-- date or time zone, so only newly proposed terms receive an instant.
set search_path=sm,pg_catalog;
do $$
begin
 if not exists(select from upgrades where version=4) then raise exception 'Apply upgrade 4 first.'; end if;
 if not exists(select from upgrades where version=5) then
   alter table terms add column deadline_at timestamptz;
   insert into upgrades(version) values(5);
 end if;
end $$;
reset search_path;
