create or replace function sm.snapshot(me uuid) returns jsonb
language sql stable set search_path=sm,pg_catalog as $$
 select sm.read_state(me,null)
$$;

create or replace function sm.command(me uuid,op text,p jsonb) returns jsonb
language plpgsql set search_path=sm,pg_catalog as $$
declare target uuid; samples_in jsonb; i int:=0; photo text; media_bytes bigint:=0; methods text[];
 previous_offer offers; saved_offer offers; samples_changed boolean:=false;
begin
 if op in ('profile','profile_with_photo') then
   -- The profile write stamps the change for other students' next refresh.
   insert into profiles(id,name,department,year,bio) values(me,p->>'name',p->>'department',p->>'year',coalesce(p->>'bio',''))
   on conflict(id) do update set name=excluded.name, department=excluded.department, year=excluded.year,bio=excluded.bio;
   if op='profile_with_photo' then
     if (select id::text from profile_photos where owner=me) is distinct from p->>'photo_id' then
       raise exception 'Profile picture changed. Reopen your profile to try again.';
     end if;
     if p->'photo'='null'::jsonb then
       delete from profile_photos where owner=me;
     elsif jsonb_typeof(p->'photo')='string' then
       perform sm.charge(me,'profile pictures',1,20,'1 day');
       insert into profile_photos(owner,data) values(me,p->>'photo')
         on conflict(owner) do update set data=excluded.data,id=excluded.id;
     else raise exception 'Choose a profile picture or remove it.';
     end if;
   end if;
   insert into wallets(owner) values(me) on conflict do nothing;
   return to_jsonb(me);
 end if;
 if not exists(select from profiles where id=me) then raise exception 'Complete your profile first.'; end if;
 -- Lock the current offer and compare it with the version the owner opened.
 if op in ('archive','restore','delete_offer') or (op='offer' and p ? 'id') then
   target:=(p->>'id')::uuid;
   select * into previous_offer from offers where id=target and owner=me for update;
   if not found then raise exception 'Offer unavailable.'; end if;
   if not previous_offer.active and op not in ('restore','delete_offer') then
     raise exception 'Offer archived. Restore it from your profile before editing.';
   end if;
   if previous_offer.revision::text is distinct from p->>'revision' then
     raise exception 'Offer changed. Reopen it from your profile to review the latest version.';
   end if;
 end if;
 if op='report' or op='request_closure' then
   perform sm.charge(me,'reports',1,5,'1 day');
   target:=case when op='request_closure' then me else (p->>'subject')::uuid end;
   if (op='report' and target=me) or not exists(select from profiles where id=target) then
     raise exception 'Choose another member.';
   end if;
   insert into reports(reporter,subject,reason) values(me,target,
     case when op='request_closure' then 'Account closure requested' else sm.clean(p->>'reason') end)
     returning id into target;
 elsif op='offer' then
   if target is null then perform sm.charge(me,'new offers',1,20,'1 day'); end if;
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
     if jsonb_typeof(samples_in)<>'array' or jsonb_array_length(samples_in)>4 then
       raise exception 'Choose up to four images.';
     end if;
     if jsonb_array_length(samples_in)>0 then
       perform sm.charge(me,'images',jsonb_array_length(samples_in),40,'1 day');
       for photo in select jsonb_array_elements_text(samples_in) loop
         media_bytes:=media_bytes+sm.image_size(photo);
       end loop;
       -- Count archived galleries too. Never decode untrusted legacy samples here.
       if media_bytes+(select coalesce(sum(length(data)/4*3-(length(data)-length(rtrim(data,'=')))),0)
          from samples s join offers o on o.id=s.offer where o.owner=me and o.id<>target)>8000000 then
         raise exception 'Portfolio exceeds 8 MB.';
       end if;
     end if;
     delete from samples where offer=target;
     for photo in select jsonb_array_elements_text(samples_in) loop
       insert into samples values(target,i,photo); i:=i+1;
     end loop;
   end if;
   if previous_offer.id is not null and ((to_jsonb(previous_offer)-'sync_xid') is distinct from (to_jsonb(saved_offer)-'sync_xid') or samples_changed) then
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
 elsif op='delete_offer' then
   -- Request creation and bookmarking take a shared lock on the same offer.
   -- Keep every request, including cancelled and completed ones, intact.
   if exists(select from deals where offer=target) then
     raise exception 'This skill has request history and cannot be deleted. You can keep it archived.';
   end if;
   delete from saved where offer=target;
   delete from samples where offer=target;
   delete from offers where id=target and owner=me;
 elsif op in ('archive','restore') then
   if op='restore' and previous_offer.active then raise exception 'Offer is already published.'; end if;
   update offers set active=(op='restore'),revision=revision+1 where id=target;
 elsif op='save' then
   target:=(p->>'id')::uuid;
   if (p->>'value')::bool then
     -- Serialize with archive. Removal remains possible while the offer is hidden.
     perform 1 from offers where id=target and active for share;
     if not found then raise exception 'Offer unavailable.'; end if;
     insert into saved(member,offer) values(me,target) on conflict do nothing;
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
 if exists(select from restrictions where member=me) then
   raise exception 'This account is suspended or closed.';
 end if;
 if action='state' then
   if not exists(select from profiles where id=me) then return jsonb_build_object('me',me); end if;
   if payload->>'version'='2' then return sm.read_state(me,payload); end if;
   return sm.snapshot(me);
 elsif action='thread' then
   if not exists(select from profiles where id=me) then raise exception 'Complete your profile first.'; end if;
   return sm.thread_page(me,(payload->>'id')::uuid,(payload->>'before')::bigint);
 elsif action='profile_photo' then
   if not exists(select from profiles where id=me) then raise exception 'Complete your profile first.'; end if;
   return jsonb_build_object('data',(select data from profile_photos where id=(payload->>'id')::uuid));
 elsif action='samples' then
   if not exists(select from profiles where id=me) then raise exception 'Complete your profile first.'; end if;
   return coalesce((select jsonb_agg(s.data order by s.slot) from samples s join offers o on o.id=s.offer
     where s.offer=(payload->>'id')::uuid and (o.active or o.owner=me)), '[]'::jsonb);
 end if;
 k:=(payload->>'key')::uuid;
 if k is null then raise exception 'Missing operation key.'; end if;
 -- Serialize one member's quota checks, gallery totals and account transitions.
 perform pg_advisory_xact_lock(hashtextextended(me::text,0));
 if exists(select from restrictions where member=me) then raise exception 'This account is suspended or closed.'; end if;
 insert into receipts(actor,key,fingerprint,result) values(me,k,md5(action||payload::text),null) on conflict do nothing;
 if not found then
    select * into strict previous from receipts where actor=me and key=k;
    if previous.fingerprint<>md5(action||payload::text) then raise exception 'Operation key reused.'; end if;
    return previous.result;
 end if;
 perform sm.charge(me,'updates',1,2500,'1 day');
 if action='request' then perform sm.charge(me,'requests',1,60,'1 day'); end if;
 if action='message' or (action='request' and not coalesce((payload->>'approve')::boolean,false)) then
   perform sm.charge(me,'messages',1,60,'1 minute');
 end if;
 output:=sm.command(me,action,payload);
 update receipts set result=output where actor=me and key=k;
 return output;
end $$;
revoke all on all functions in schema sm from public,authenticated;
revoke all on function public.skillmate(text,jsonb) from public;
do $$ begin
 if exists(select from pg_roles where rolname='anon') then
   revoke all on function public.skillmate(text,jsonb) from anon;
   revoke all on schema sm from anon;
   revoke all on all functions in schema sm from anon;
 end if;
end $$;
grant execute on function public.skillmate(text,jsonb) to authenticated;
