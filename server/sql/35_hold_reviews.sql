-- Database operator only. Never dispatch this function from public.skillmate.
create or replace function sm.resolve_hold(
  deal_id uuid, reviewed_update timestamptz, outcome text, reviewer text, explanation text
) returns void language plpgsql security invoker set search_path=sm,pg_catalog as $$
declare d deals;
begin
  if outcome is null or outcome not in ('release','settle') then
    raise exception 'Choose release or settle.';
  end if;
  reviewer:=btrim(reviewer,E' \t\r\n');
  explanation:=btrim(explanation,E' \t\r\n');
  if coalesce(length(reviewer),0) not between 1 and 100 or
     coalesce(length(explanation),0) not between 3 and 1000 then
    raise exception 'Record the operator and the reason for this decision.';
  end if;

  -- All student actions acquire this same lock first.
  select * into d from deals where id=deal_id for update;
  if not found or d.status<>'active' then raise exception 'Deal is not active.'; end if;
  if d.updated is distinct from reviewed_update then
    raise exception 'Deal changed. Review the current evidence before deciding.';
  end if;
  if not exists(select from terms where deal=d.id and revision=d.revision and mode='hours') then
    raise exception 'Only reserved Skill Hours can be reviewed.';
  end if;
  update hold_reviews set decision=outcome, decided_at=clock_timestamp(),
    operator_name=reviewer,operator_role=current_user,decision_reason=explanation
    where deal=d.id and decision is null;
  if not found then raise exception 'No open review for this deal.'; end if;

  -- The wallet, case and deal commit together. Keep the students' actual votes.
  perform sm.move(d,outcome);
  update deals set status=case when outcome='settle' then 'completed' else 'cancelled' end,
    cancelling=null,cancellation_id=null,updated=clock_timestamp() where id=d.id;
end $$;
revoke all on function sm.resolve_hold(uuid,timestamptz,text,text,text) from public,authenticated;
