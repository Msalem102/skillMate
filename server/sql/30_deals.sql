create or replace function sm.deal_action(me uuid, op text, p jsonb) returns uuid
language plpgsql set search_path=sm,pg_catalog as $$
declare d deals; o offers; prev terms; title_snapshot text; other uuid;
begin
 if op='request' then
   select * into o from offers where id=(p->>'offer')::uuid and active for share;
   if not found or o.owner=me then raise exception 'Choose an available offer by another student.'; end if;
   insert into deals(offer,requester,helper) values(o.id,me,o.owner) returning * into d;
   title_snapshot:=o.title;
 else
   select * into d from deals where id=(p->>'id')::uuid and me in (helper,requester) for update;
   if not found then raise exception 'Request unavailable.'; end if;
   other:=case when me=d.helper then d.requester else d.helper end;
   if op='message' then
     if d.status='cancelled' then raise exception 'Conversation closed.'; end if;
     insert into messages(deal,author,body) values(d.id,me,p->>'body');
   elsif op='seen' then
     update messages set seen=true where deal=d.id and author<>me and id<=(p->>'through')::bigint;
     return d.id;
   elsif d.revision is distinct from (p->>'revision')::int then
     raise exception 'Terms changed. Review the latest agreement.';
   elsif op='review' and d.status='completed' then
     insert into reviews(deal,author,target,score,body) values(d.id,me,other,(p->>'score')::int,p->>'body');
   elsif op='revise' and d.status='pending' then
     select * into strict o from offers where id=d.offer;
     select * into strict prev from terms where deal=d.id and revision=d.revision;
     title_snapshot:=prev.title;
     d.revision:=d.revision+1;
     d.agreed:='{}';
   elsif op='agree' and d.status='pending' then
     if not me=any(d.agreed) then d.agreed:=array_append(d.agreed,me); end if;
     if cardinality(d.agreed)=2 then
       perform sm.move(d,'hold'); d.status:='active';
     end if;
   elsif op='finish' and d.status='active' and d.cancelling is null then
     if not me=any(d.finished) then d.finished:=array_append(d.finished,me); end if;
     if cardinality(d.finished)=2 then
       perform sm.move(d,'settle'); d.status:='completed';
     end if;
   elsif op='cancel' and d.status='pending' then d.status:='cancelled';
   elsif op='ask_cancel' and d.status='active' and d.cancelling is null then d.cancelling:=me;
   elsif op='keep' and d.status='active' and d.cancelling is not null then d.cancelling:=null;
   elsif op='release' and d.status='active' and d.cancelling=other then
     perform sm.move(d,'release'); d.status:='cancelled'; d.cancelling:=null;
   else raise exception 'This action is no longer available. Refresh the deal.'; end if;
 end if;
 if op in ('request','revise') then
   if not (p->>'mode')=any(o.modes) then raise exception 'This method is unavailable.'; end if;
   insert into terms values(d.id,d.revision,title_snapshot,p->>'mode',p->>'description',
     case when p->>'mode'='swap' then p->>'give' else '' end,
     (p->>'minutes')::int,coalesce((p->>'effort')::int,60),
     case when p->>'mode'='paid' then (p->>'price')::int else 0 end,p->>'deadline',p->>'place');
   if (p->>'approve')::bool then d.agreed:=array[me];
   elsif op='request' then
     insert into messages(deal, author, body) values(d.id,me,p->>'description');
   end if;
 end if;
 update deals set revision=d.revision,status=d.status,agreed=d.agreed,finished=d.finished,
   cancelling=d.cancelling,updated=clock_timestamp() where id=d.id;
 return d.id;
end $$;
