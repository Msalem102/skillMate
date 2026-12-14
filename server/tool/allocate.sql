-- Optional pilot operation for the database administrator only.
-- Replace the null UUID with one existing pilot profile ID. Never expose as RPC.
-- Repeating the allocation for that student does nothing.
do $$
declare member_id uuid := null; amount integer := 90;
begin
  if member_id is null then raise exception 'Choose a pilot profile first.'; end if;
  perform 1 from sm.wallets where owner=member_id for update;
  if not found then raise exception 'Profile has no wallet.'; end if;
  insert into sm.movements(kind,recipient,minutes)
    values('allocation',member_id,amount) on conflict do nothing;
  if found then
    update sm.wallets set available=available+amount where owner=member_id;
  end if;
end $$;
