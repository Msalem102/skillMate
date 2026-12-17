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
  'deals',(select jsonb_agg(to_jsonb(d)||jsonb_build_object(
       'terms',to_jsonb(t),'offer_notice',to_jsonb(n),
       'hold_review',case when h.deal is null then null when h.decision is null then 'pending'
         when h.operator_name is not null then h.decision else 'mutual' end) order by d.updated desc)
       from deals d join terms t on (t.deal,t.revision)=(d.id,d.revision)
       left join offer_notices n on n.deal=d.id and n.recipient=me
       left join hold_reviews h on h.deal=d.id
       where me in (d.requester,d.helper)),
  'messages',(select jsonb_agg(m order by m.id) from messages m join deals d on d.id=m.deal
       where me in (d.requester,d.helper)),
  'reviews',(select jsonb_agg(r order by r.created desc) from reviews r)
 )
$$;

create or replace function sm.command(me uuid,op text,p jsonb) returns jsonb
language plpgsql set search_path=sm,pg_catalog as $$
declare target uuid; samples_in jsonb; i int:=0; photo text; methods text[];
 previous_offer offers; saved_offer offers; samples_changed boolean:=false;
begin
 if op='profile' then
   insert into profiles(id,name,department,year,bio) values(me,p->>'name',p->>'department',p->>'year',coalesce(p->>'bio',''))
   on conflict(id) do update set name=excluded.name, department=excluded.department, year=excluded.year,bio=excluded.bio;
   insert into wallets(owner) values(me) on conflict do nothing;
   return to_jsonb(me);
 end if;
 if not exists(select from profiles where id=me) then raise exception 'Complete your profile first.'; end if;
 -- Lock the current offer and compare it with the version the owner opened.
 if op in ('archive','restore') or (op='offer' and p ? 'id') then
   target:=(p->>'id')::uuid;
   select * into previous_offer from offers where id=target and owner=me for update;
   if not found then raise exception 'Offer unavailable.'; end if;
   if not previous_offer.active and op<>'restore' then
     raise exception 'Offer archived. Restore it from your profile before editing.';
   end if;
   if previous_offer.revision::text is distinct from p->>'revision' then
     raise exception 'Offer changed. Reopen it from your profile to review the latest version.';
   end if;
 end if;
 if op='offer' then
   methods:=array(select jsonb_array_elements_text(p->'modes'));
   if target is null then
     insert into offers(owner,title,category,description,modes,wanted,minutes,price)
      values(me,p->>'title',p->>'category',p->>'description',methods,p->>'wanted',(p->>'minutes')::int,(p->>'price')::int)
      returning id into target;
   else
     update offers set title=p->>'title',category=p->>'category',description=p->>'description',
       modes=methods,wanted=p->>'wanted',minutes=(p->>'minutes')::int,price=(p->>'price')::int
       where id=target returning * into saved_offer;
   end if;
   samples_in:=p->'images';
   if samples_in is not null then
     samples_changed:=samples_in is distinct from
       coalesce((select jsonb_agg(data order by slot) from samples where offer=target),'[]'::jsonb);
   end if;
   if samples_changed then
     delete from samples where offer=target;
     for photo in select jsonb_array_elements_text(samples_in) loop
       insert into samples values(target,i,photo); i:=i+1;
     end loop;
   end if;
   if previous_offer.id is not null and (previous_offer is distinct from saved_offer or samples_changed) then
     update offers set revision=revision+1 where id=target;
     insert into offer_notices(deal,recipient,title)
       select d.id,person.id,saved_offer.title from deals d
       cross join lateral (values(d.requester),(d.helper)) person(id)
       where d.offer=target and d.status='pending'
       on conflict(deal,recipient) do update set id=excluded.id,title=excluded.title;
   end if;
 elsif op='read_offer_notice' then
   -- A delayed tap on an earlier notice must never clear a newer edit.
   target:=(p->>'id')::uuid;
   delete from offer_notices where id=target and recipient=me;
 elsif op in ('archive','restore') then
   if op='restore' and previous_offer.active then raise exception 'Offer is already published.'; end if;
   update offers set active=(op='restore'),revision=revision+1 where id=target;
 elsif op='save' then
   target:=(p->>'id')::uuid;
   if (p->>'value')::bool then insert into saved values(me,target) on conflict do nothing;
   else delete from saved where member=me and offer=target; end if;
 else target:=sm.deal_action(me,op,p); end if;
 return to_jsonb(target);
end $$;

-- One authenticated entry point. Require confirmed email for both Google and password accounts.
create or replace function public.skillmate(action text,payload jsonb default '{}') returns jsonb
language plpgsql security definer set search_path=pg_catalog,sm,pg_temp as $$
declare me uuid:=auth.uid(); k uuid; previous sm.receipts; output jsonb;
begin
 if me is null or not exists(select from auth.users where id=me and email_confirmed_at is not null
   and nullif(btrim(email),'') is not null) then
   raise exception 'Sign in with a verified email address.'; end if;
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
