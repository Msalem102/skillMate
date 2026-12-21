create or replace function sm.clean(t text) returns text language sql immutable strict as $$
 select btrim(t, E' \t\n\r\f' || chr(11) || U&'\0085\00a0\1680\2000\2001\2002\2003\2004\2005\2006\2007\2008\2009\200a\2028\2029\202f\205f\3000\feff')
$$;

-- Keep the stored value and the length measured by the existing checks identical.
create or replace function sm.normalize_fields() returns trigger
language plpgsql set search_path=sm,pg_catalog as $$
begin
 case tg_table_name
 when 'profiles' then
   if tg_op='INSERT' then new.auth_id:=new.id; end if;
   new.name:=clean(new.name); new.department:=clean(new.department);
   new.year:=clean(new.year); new.bio:=clean(new.bio);
 when 'offers' then
   -- Retire old listings even if their legacy fields still need correction.
   if tg_op='UPDATE' and not new.active and old.active then return new; end if;
   new.title:=clean(new.title); new.description:=clean(new.description); new.wanted:=clean(new.wanted);
   if cardinality(new.modes) is distinct from (select count(distinct m) from unnest(new.modes) m)
      or array_ndims(new.modes)<>1 then raise exception 'Choose distinct exchange methods.'; end if;
   if 'swap'=any(new.modes) and coalesce(new.wanted,'')='' then raise exception 'Choose a skill in return.'; end if;
   if not 'swap'=any(new.modes) then new.wanted:=''; end if;
 when 'terms' then
   new.description:=clean(new.description); new.give:=clean(new.give);
   new.deadline:=clean(new.deadline); new.place:=clean(new.place);
 when 'messages','reviews' then new.body:=clean(new.body);
 end case;
 return new;
end $$;
create or replace trigger normalize before insert or update of name,department,year,bio on sm.profiles
 for each row execute function sm.normalize_fields();
create or replace trigger normalize before insert or update of title,description,modes,wanted,active on sm.offers
 for each row execute function sm.normalize_fields();
create or replace trigger normalize before insert or update on sm.terms
 for each row execute function sm.normalize_fields();
create or replace trigger normalize before insert or update of body on sm.messages
 for each row execute function sm.normalize_fields();
create or replace trigger normalize before insert or update of body on sm.reviews
 for each row execute function sm.normalize_fields();

-- One counter row per actor and category. Failed commands roll back their counters.
create or replace function sm.charge(member uuid, bucket text, amount int, ceiling int, period interval)
returns void language plpgsql set search_path=sm,pg_catalog as $$
declare stamp timestamptz:=clock_timestamp();
begin
 insert into usage_windows values(member,bucket,stamp,amount)
 on conflict(actor,category) do update set
   used=case when usage_windows.started+period<=stamp then amount else usage_windows.used+amount end,
   started=case when usage_windows.started+period<=stamp then stamp else usage_windows.started end
 where usage_windows.started+period<=stamp or usage_windows.used+amount<=ceiling;
 if not found or amount>ceiling then raise exception 'Limit reached for %. Try again later.',bucket; end if;
end $$;
