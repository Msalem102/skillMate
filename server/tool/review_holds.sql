-- Read-only operator queue. Review both accounts of the work before deciding.
select d.id as deal_id,d.updated as reviewed_update,m.created as held_since,m.minutes,
       d.requester,d.helper,t.title,t.description,t.deadline,t.place,
       d.finished as confirmed_by,d.finished_at as confirmation_times,
       d.cancelling as cancellation_requested_by,
       h.requested_by,h.requested_at,h.request_reason
  from sm.hold_reviews h
  join sm.deals d on d.id=h.deal
  join sm.terms t on t.deal=d.id and t.revision=d.revision
  join sm.movements m on m.deal=d.id and m.kind='hold'
 where h.decision is null and d.status='active' and t.mode='hours'
 order by h.requested_at;
