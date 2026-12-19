-- Both installers run the numbered upgrades in one transaction.
set search_path=sm,pg_catalog;
create table if not exists upgrades(version integer primary key, applied_at timestamptz not null default now());
alter table upgrades enable row level security;
lock table upgrades in exclusive mode;
do $$
begin
 if exists(select from upgrades where version>3) then raise exception 'Installer is older than this database.'; end if;
 if not exists(select from upgrades where version=1) then
   -- Existing keys get a full retention interval starting at upgrade time.
   alter table receipts add column recorded_at timestamptz not null default now();
   create index receipts_age on receipts(recorded_at);
   create table usage_windows(
     actor uuid not null, category text not null, started timestamptz not null,
     used int not null, primary key(actor,category));
   alter table usage_windows enable row level security;
   insert into upgrades(version) values(1);
 end if;
end $$;
reset search_path;
