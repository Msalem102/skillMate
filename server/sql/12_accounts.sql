set search_path=sm,pg_catalog;
do $$
begin
 if not exists(select from upgrades where version=1) then raise exception 'Apply upgrade 1 first.'; end if;
 if not exists(select from upgrades where version=2) then
   -- NULL means an operator opened the case during a suspension.
   alter table hold_reviews alter column requested_by drop not null;
   create table restrictions(
     member uuid primary key references profiles, status text not null check(status in ('suspended','closed')));
   create table reports(
     id uuid primary key default gen_random_uuid(), reporter uuid not null references profiles,
     subject uuid not null references profiles, reason text not null check(length(reason) between 3 and 500),
     created timestamptz not null default now(), reviewed_at timestamptz, reviewer name, outcome text);
   create table account_actions(
     member uuid not null references profiles, operation text not null,
     reviewer name not null, reason text not null, recorded_at timestamptz not null default clock_timestamp());
   -- A closed profile becomes a ledger identifier independent of Auth.
   alter table profiles add column auth_id uuid;
   update profiles set auth_id=id;
   alter table profiles add constraint profile_identity check(auth_id=id);
   alter table profiles add constraint profile_auth foreign key(auth_id) references auth.users(id);
   alter table profiles drop constraint profiles_id_fkey;
   alter table restrictions enable row level security;
   alter table reports enable row level security;
   alter table account_actions enable row level security;
   insert into upgrades(version) values(2);
 end if;
end $$;
reset search_path;
