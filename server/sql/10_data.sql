-- No table is exposed through the Data API. Only the authenticated RPC is public.
create schema if not exists sm;
revoke all on schema sm from public, authenticated;
set search_path=sm,pg_catalog;

create table if not exists profiles(
 id uuid primary key references auth.users, name text not null check(length(btrim(name)) between 2 and 56),
 department text not null check(length(btrim(department)) between 2 and 64),
 year text not null check(length(year) between 1 and 20),
 bio text not null default '' check(length(bio)<=360), color int not null default 0);
create table if not exists wallets(
 owner uuid primary key references profiles,
 available int not null default 0 check(available>=0),
 held int not null default 0 check(held>=0));
create table if not exists offers(
 id uuid primary key default gen_random_uuid(), owner uuid not null references profiles,
 title text not null check(length(btrim(title)) between 3 and 80),
 category text not null check(category in ('Design','Coding','Photo','Languages','Tutoring','Video','Music','Writing','Business','Fitness','Art','Other')),
 description text not null check(length(btrim(description)) between 5 and 600),
 modes text[] not null check(cardinality(modes)>0 and modes <@ array['swap','hours','paid','free'] and array_position(modes,null) is null),
 wanted text not null default '' check(length(wanted)<=150),
 minutes int not null check(minutes between 1 and 1440),
 price int not null default 0 check(price between 0 and 100000000 and ('paid'<>all(modes) or price>0)),
 art text not null default '', active boolean not null default true,
 created timestamptz not null default now());
create table if not exists samples(
 offer uuid references offers, slot int check(slot between 0 and 3), data text not null
 check(length(data) between 20 and 550000 and data ~ '^[A-Za-z0-9+/=]+$'), primary key(offer,slot));
create table if not exists saved(
 member uuid references profiles, offer uuid references offers, primary key(member,offer));
create table if not exists deals(
 id uuid primary key default gen_random_uuid(), offer uuid not null references offers,
 requester uuid not null references profiles, helper uuid not null references profiles,
 check(requester<>helper), revision integer not null default 1,
 status text not null default 'pending' check(status in ('pending','active','completed','cancelled')),
 agreed uuid[] not null default '{}', finished uuid[] not null default '{}',
 cancelling uuid references profiles, updated timestamptz not null default now());
create index if not exists requester_idx on deals(requester);
create index if not exists helper_idx on deals(helper);
create table if not exists terms(
 deal uuid references deals, revision int, title text not null,
 mode text not null check(mode in ('swap','hours','paid','free')),
 description text not null check(length(btrim(description)) between 3 and 300),
 give text not null check(length(give)<=120 and (mode<>'swap' or length(btrim(give))>=2)),
 minutes int not null check(minutes between 1 and 1440),
 effort int not null check(effort between 1 and 1440),
 price int not null check(price between 0 and 100000000 and (mode<>'paid' or price>0)),
 deadline text not null check(length(btrim(deadline)) between 1 and 80),
 place text not null check(length(btrim(place)) between 1 and 80),
 primary key(deal,revision));
create table if not exists movements(
 id bigint generated always as identity primary key, deal uuid references deals,
 kind text not null check(kind in ('allocation','hold','release','settle')),
 payer uuid references profiles, recipient uuid not null references profiles,
 minutes int not null check(minutes>0), created timestamptz not null default now(),
 check((kind='allocation' and payer is null and deal is null) or
 (kind<>'allocation' and payer is not null and deal is not null)));
create unique index if not exists one_grant on movements(recipient) where kind='allocation';
create unique index if not exists one_hold on movements(deal) where kind='hold';
create unique index if not exists one_resolution on movements(deal) where kind in ('settle','release');
create table if not exists messages(
 id bigint generated always as identity primary key, deal uuid not null references deals,
 author uuid not null references profiles, body text not null check(length(btrim(body)) between 1 and 1200),
 created timestamptz not null default now(), seen boolean not null default false);
create index if not exists message_idx on messages(deal,id);
create table if not exists reviews(
 deal uuid references deals, author uuid references profiles, target uuid not null references profiles,
 score int not null check(score between 1 and 5), body text not null check(length(body)<=500),
 created timestamptz not null default now(), primary key(deal,author),check(author<>target));
create table if not exists receipts(
 actor uuid, key uuid, fingerprint text not null, result jsonb, primary key(actor,key));
do $$ declare r record; begin
 for r in select tablename from pg_tables where schemaname='sm' loop
 execute format('alter table sm.%I enable row level security',r.tablename);
 end loop;
end $$;
reset search_path;
