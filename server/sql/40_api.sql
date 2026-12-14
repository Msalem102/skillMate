create or replace function sm.snapshot(me uuid) returns jsonb
language sql stable set search_path=sm,pg_catalog as $$
 select jsonb_build_object(
  'me',me,
  'profiles',(select jsonb_agg(to_jsonb(p)||jsonb_build_object('completed',
      (select count(*) from deals where status='completed' and p.id in (helper,requester)))) from profiles p),
  'offers',(select jsonb_agg(to_jsonb(o)||jsonb_build_object('samples',
      (select count(*) from samples where offer=o.id)) order by o.created desc,o.id) from offers o
      where active or owner=me or exists(select from deals where offer=o.id and requester=me)),
  'saved',(select jsonb_agg(offer) from saved where member=me),
  'wallet',(select to_jsonb(w) from wallets w where owner=me),
  'movements',(select jsonb_agg(m order by m.id desc) from movements m where me in (payer,recipient)),
  'deals',(select jsonb_agg(to_jsonb(d)||jsonb_build_object('terms',to_jsonb(t)) order by d.updated desc)
       from deals d join terms t on (t.deal,t.revision)=(d.id,d.revision) where me in (d.requester,d.helper)),
  'messages',(select jsonb_agg(m order by m.id) from messages m join deals d on d.id=m.deal
       where me in (d.requester,d.helper)),
  'reviews',(select jsonb_agg(r order by r.created desc) from reviews r)
 )
$$;

create or replace function sm.command(me uuid,op text,p jsonb) returns jsonb
language plpgsql set search_path=sm,pg_catalog as $$
declare target uuid; samples_in jsonb; i int:=0; photo text; methods text[];
begin
 if op='profile' then
   insert into profiles(id,name,department,year,bio) values(me,p->>'name',p->>'department',p->>'year',coalesce(p->>'bio',''))
   on conflict(id) do update set name=excluded.name, department=excluded.department, year=excluded.year,bio=excluded.bio;
   insert into wallets(owner) values(me) on conflict do nothing;
   return to_jsonb(me);
 end if;
 if not exists(select from profiles where id=me) then raise exception 'Complete your profile first.'; end if;
 if op='offer' then
   target:=coalesce((p->>'id')::uuid,gen_random_uuid());
   methods:=array(select jsonb_array_elements_text(p->'modes'));
   insert into offers(id,owner,title,category,description,modes,wanted,minutes,price)
    values(target,me,p->>'title',p->>'category',p->>'description',methods,p->>'wanted',(p->>'minutes')::int,(p->>'price')::int)
    on conflict(id) do update set title=excluded.title,category=excluded.category,description=excluded.description,
      modes=excluded.modes,wanted=excluded.wanted,minutes=excluded.minutes,price=excluded.price,active=true where offers.owner=me;
   if not found then raise exception 'Only the owner may edit this offer.'; end if;
   samples_in:=p->'images';
   if samples_in is not null then
     delete from samples where offer=target;
     for photo in select jsonb_array_elements_text(samples_in) loop
       insert into samples values(target,i,photo); i:=i+1;
     end loop;
   end if;
 elsif op='archive' then
   update offers set active=false where id=(p->>'id')::uuid and owner=me returning id into target;
   if not found then raise exception 'Offer unavailable.'; end if;
 elsif op='save' then
   target:=(p->>'id')::uuid;
   if (p->>'value')::bool then insert into saved values(me,target) on conflict do nothing;
   else delete from saved where member=me and offer=target; end if;
 else target:=sm.deal_action(me,op,p); end if;
 return to_jsonb(target);
end $$;

-- One authenticated entry point. Restrict access to the confirmed campus mailbox.
create or replace function public.skillmate(action text,payload jsonb default '{}') returns jsonb
language plpgsql security definer set search_path=pg_catalog,sm,pg_temp as $$
declare me uuid:=auth.uid(); k uuid; previous sm.receipts; output jsonb;
begin
 if me is null or not exists(select from auth.users where id=me and email_confirmed_at is not null
   and lower(email) ~ '^[^@[:space:]]+@std[.]yildiz[.]edu[.]tr$') then
   raise exception 'Sign in with a verified YTÜ student email.'; end if;
 if action='state' then
   if not exists(select from profiles where id=me) then return jsonb_build_object('me',me); end if;
   return sm.snapshot(me);
 elsif action='samples' then
   return coalesce((select jsonb_agg(s.data order by s.slot) from samples s join offers o on o.id=s.offer
     where s.offer=(payload->>'id')::uuid and (o.active or o.owner=me)), '[]'::jsonb);
 end if;
 k:=(payload->>'key')::uuid;
 if k is null then raise exception 'Missing operation key.'; end if;
 insert into receipts values(me,k,md5(action||payload::text),null) on conflict do nothing;
 if not found then
    select * into strict previous from receipts where actor=me and key=k;
    if previous.fingerprint<>md5(action||payload::text) then raise exception 'Operation key reused.'; end if;
    return previous.result;
 end if;
 output:=sm.command(me,action,payload);
 update receipts set result=output where actor=me and key=k;
 return output;
end $$;
revoke all on all functions in schema sm from public,authenticated;
revoke all on function public.skillmate(text,jsonb) from public;
grant execute on function public.skillmate(text,jsonb) to authenticated;
