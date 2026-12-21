create or replace function sm.deal_action(me uuid, op text, p jsonb) returns uuid
language plpgsql set search_path=sm,pg_catalog as $$
declare d deals; o offers; prev terms; title_snapshot text; other uuid; due timestamptz;
begin
 if op='request' then
   select * into o from offers where id=(p->>'offer')::uuid and active for share;
   if not found or o.owner=me then raise exception 'Choose an available offer by another student.'; end if;
   if (p->>'approve')::bool and (p->>'title') is distinct from o.title then
     raise exception 'Offer title changed. Refresh and review the offer before approving.';
   end if;
   insert into deals(offer,requester,helper) values(o.id,me,o.owner) returning * into d;
   title_snapshot:=o.title;
 else
   select * into d from deals where id=(p->>'id')::uuid and me in (helper,requester) for update;
   if not found then raise exception 'Request unavailable.'; end if;
   other:=case when me=d.helper then d.requester else d.helper end;
   -- Closure locks this same deal before redacting it. Check after taking the
   -- lock so an old draft cannot add new content once that transaction commits.
   if op in ('message','review') and exists(
     select from restrictions where member=other and status='closed'
   ) then raise exception 'This student’s account is closed.'; end if;
   if op='message' then
     if d.status='cancelled' then raise exception 'Conversation closed.'; end if;
     insert into messages(deal,author,body) values(d.id,me,p->>'body');
   elsif op='seen' then
     update messages set seen=true where deal=d.id and author<>me and not seen and id<=(p->>'through')::bigint;
     if found then update deals set sync_xid=0 where id=d.id; end if;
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
   elsif op='request_hold_review' and d.status='active' then
     if not exists(select from movements where deal=d.id and kind='hold') then
       raise exception 'Only reserved Skill Hours can be reviewed.';
     end if;
     if jsonb_typeof(p->'reason') is distinct from 'string' or
        length(btrim(p->>'reason',E' \t\r\n')) not between 3 and 500 then
       raise exception 'Describe the problem in 3–500 characters.';
     end if;
     insert into hold_reviews(deal,requested_by,request_reason)
       values(d.id,me,btrim(p->>'reason',E' \t\r\n')) on conflict(deal) do nothing;
     if not found then raise exception 'A review has already been requested.'; end if;
   elsif op='finish' and d.status='active' and d.cancelling is null then
     if not me=any(d.finished) then
       d.finished:=array_append(d.finished,me);
       d.finished_at:=d.finished_at||jsonb_build_object(me::text,clock_timestamp());
     end if;
     if cardinality(d.finished)=2 then
       perform sm.move(d,'settle'); d.status:='completed';
     end if;
   elsif op='cancel' and d.status='pending' then d.status:='cancelled';
   elsif op='ask_cancel' and d.status='active' and d.cancelling is null then
     d.cancelling:=me; d.cancellation_id:=gen_random_uuid();
   elsif op in ('keep','release') and d.status='active' and d.cancelling is not null then
     if d.cancellation_id is null or d.cancellation_id::text is distinct from p->>'cancellation_id' then
       raise exception 'Cancellation request changed. Refresh the deal and review the latest request.';
     end if;
     if op='release' then
       if d.cancelling<>other then raise exception 'This action is no longer available. Refresh the deal.'; end if;
       perform sm.move(d,'release'); d.status:='cancelled';
     end if;
     d.cancelling:=null; d.cancellation_id:=null;
   else raise exception 'This action is no longer available. Refresh the deal.'; end if;
 end if;
 if op in ('request','revise') then
   -- Only new requests and method changes must match the current listing.
   if (op='request' or (p->>'mode') is distinct from prev.mode)
      and not (p->>'mode')=any(o.modes) then
     raise exception 'This method is unavailable.';
   end if;
   -- Accept only an explicit UTC minute. Never infer a zone from the server.
   if coalesce(p->>'deadline_at','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T([01][0-9]|2[0-3]):[0-5][0-9]:00([.]000)?Z$' then
     raise exception 'Choose a deadline date and time in the updated app.';
   end if;
   begin
     due:=(p->>'deadline_at')::timestamptz;
   exception when datetime_field_overflow or invalid_datetime_format then
     raise exception 'Choose a valid deadline date and time.';
   end;
   if due<=clock_timestamp() then raise exception 'Choose a future deadline.'; end if;
   -- Older readers and the operator queue still display the text column.
   insert into terms(deal,revision,title,mode,description,give,minutes,effort,price,deadline,place,deadline_at)
   values(d.id,d.revision,title_snapshot,p->>'mode',p->>'description',
     case when p->>'mode'='swap' then p->>'give' else '' end,
     (p->>'minutes')::int,coalesce((p->>'effort')::int,60),
     case when p->>'mode'='paid' then (p->>'price')::int else 0 end,
     to_char(due at time zone 'UTC','DD Mon YYYY HH24:MI "UTC"'),p->>'place',due);
   if (p->>'approve')::bool then d.agreed:=array[me];
   elsif op='request' then
     insert into messages(deal, author, body) values(d.id,me,p->>'description');
   end if;
 end if;
 update deals set revision=d.revision,status=d.status,agreed=d.agreed,finished=d.finished,finished_at=d.finished_at,
   cancelling=d.cancelling,cancellation_id=d.cancellation_id,updated=clock_timestamp() where id=d.id;
 return d.id;
end $$;
