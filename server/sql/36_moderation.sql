-- These functions are for the database operator only.
create or replace function sm.review_report(ticket uuid, decision text)
returns void language plpgsql security invoker set search_path=sm,pg_catalog as $$
begin
 if coalesce(length(clean(decision)),0) not between 3 and 500 then raise exception 'Record the outcome.'; end if;
 update reports set reviewed_at=clock_timestamp(), reviewer=current_user, outcome=clean(decision)
 where id=ticket and reviewed_at is null;
 if not found then raise exception 'Open report not found.'; end if;
end $$;

create or replace function sm.manage_account(member_id uuid, operation text, explanation text)
returns void language plpgsql security invoker set search_path=sm,pg_catalog as $$
declare prior text;
begin
 if coalesce(length(clean(explanation)),0) not between 3 and 500 then raise exception 'Record the reason.'; end if;
 perform pg_advisory_xact_lock(hashtextextended(member_id::text,0));
 perform 1 from profiles where id=member_id for update;
 if not found then raise exception 'Unknown member.'; end if;
 select status into prior from restrictions where member=member_id;
 if prior='closed' then raise exception 'Account already closed.'; end if;
 if operation='reinstate' and prior='suspended' then
   delete from restrictions where member=member_id;
 elsif operation in ('suspend','close') then
   insert into restrictions values(member_id,'suspended') on conflict do nothing;
   -- Lock all listings, including a possible restore in flight.
   perform 1 from offers where owner=member_id order by id for update;
   update offers set active=false,revision=revision+1 where owner=member_id and active;
   perform 1 from deals where member_id in (requester,helper) order by id for update;
   update deals set status='cancelled',updated=clock_timestamp()
     where member_id in (requester,helper) and status='pending';
   -- No automatic payout, forfeiture or refund on suspension.
   insert into hold_reviews(deal,requested_by,request_reason)
     select d.id,null,'Operator review after account restriction'
     from deals d join terms t on t.deal=d.id and t.revision=d.revision
     where member_id in (d.requester,d.helper) and d.status='active' and t.mode='hours'
     on conflict do nothing;
   if operation='close' then
     if exists(select from deals where member_id in (requester,helper) and status='active')
        or exists(select from wallets where owner=member_id and held<>0) then
       raise exception 'Resolve active deals and holds before closure.';
     end if;
     update restrictions set status='closed' where member=member_id;
     delete from profile_photos where owner=member_id;
     delete from samples where offer in (select id from offers where owner=member_id);
     delete from saved where member=member_id or offer in (select id from offers where owner=member_id);
     delete from offer_notices where deal in (select id from deals where member_id in (requester,helper));
     update offers set title='Removed skill',description='Removed skill',category='Other',
       modes='{free}',wanted='',art='',price=0,revision=revision+1 where owner=member_id;
     update messages set body='[removed]' where author=member_id;
     update reviews set body='' where member_id in (author,target);
     update terms set title='Removed skill',description='Removed details',place='Removed',deadline='Removed',deadline_at=null,
       give=case when mode='swap' then 'Removed' else '' end
       where deal in (select id from deals where member_id in (requester,helper));
     update profiles set name='Former student',department='Removed',year='–',bio='',color=0,auth_id=null
       where id=member_id;
   end if;
 else raise exception 'Choose suspend, reinstate for a suspended member, or close.'; end if;
 insert into account_actions(member,operation,reviewer,reason) values(member_id,operation,current_user,clean(explanation));
end $$;

-- Non-credit deals have no hold to release. Require a separate, reviewed
-- cancellation with an exact version before closing a suspended account.
create or replace function sm.cancel_restricted_deal(
 member_id uuid, ticket uuid, reviewed_update timestamptz, explanation text
) returns void language plpgsql security invoker set search_path=sm,pg_catalog as $$
begin
 if coalesce(length(clean(explanation)),0) not between 3 and 500 then raise exception 'Record the reason.'; end if;
 perform pg_advisory_xact_lock(hashtextextended(member_id::text,0));
 if not exists(select from restrictions where member=member_id and status='suspended') then
   raise exception 'Account must be suspended.';
 end if;
 update deals d set status='cancelled',updated=clock_timestamp(),cancelling=null,cancellation_id=null
   where d.id=ticket and d.updated=reviewed_update and member_id in (d.requester,d.helper)
   and d.status='active' and exists(select from terms where deal=d.id and revision=d.revision and mode<>'hours')
   and not exists(select from movements where deal=d.id and kind='hold');
 if not found then raise exception 'Review the current active non-credit deal.'; end if;
 insert into account_actions(member,operation,reviewer,reason)
   values(member_id,'cancel '||ticket,current_user,clean(explanation));
end $$;
