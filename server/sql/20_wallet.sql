-- Called with the deal already locked. No public operation accepts a wallet delta.
create or replace function sm.move(d sm.deals, operation text) returns void
language plpgsql set search_path=sm,pg_catalog as $$
declare t terms; dest uuid;
begin
 select * into strict t from terms where deal=d.id and revision=d.revision;
 if t.mode<>'hours' then return; end if;
 perform 1 from wallets where owner in (d.requester,d.helper) order by owner for update;
 if operation='hold' then
   update wallets set available=available-t.minutes, held=held+t.minutes
     where owner=d.requester and available>=t.minutes;
   if not found then raise exception 'Not enough available Skill Hours.'; end if;
   dest:=d.requester;
 elsif operation in ('release','settle') then
   if not exists(select from movements where deal=d.id and kind='hold'
     and payer=d.requester and minutes=t.minutes) then raise exception 'Missing reservation.'; end if;
   update wallets set held=held-t.minutes where owner=d.requester and held>=t.minutes;
   if not found then raise exception 'Reservation mismatch.'; end if;
   dest:=case when operation='settle' then d.helper else d.requester end;
   update wallets set available=available+t.minutes where owner=dest;
   if not found then raise exception 'Missing destination.'; end if;
 else raise exception 'Unknown movement.'; end if;
 insert into movements(deal,kind,payer,recipient,minutes) values(d.id,operation,d.requester,dest,t.minutes);
 -- A mutual resolution closes any open case, even if the operator is still reviewing it.
 if operation in ('release','settle') then
   update hold_reviews set decision=operation,decided_at=clock_timestamp()
     where deal=d.id and decision is null;
 end if;
end $$;
