-- Read only. Run as the assigned database operator.
select version,applied_at from sm.upgrades order by version;
select count(*) as retry_keys,min(recorded_at) as oldest,
       count(*) filter(where recorded_at < now()-interval '30 days') as older_than_30_days,
       pg_total_relation_size('sm.receipts') as bytes_including_indexes from sm.receipts;
select recorded_at::date as day,count(*) as successful_commands
  from sm.receipts group by 1 order by 1 desc limit 30;
select r.id as ticket,r.created,r.reporter,r.subject,r.reason,
       (r.reporter=r.subject) as closure_request,s.status
 from sm.reports r left join sm.restrictions s on s.member=r.subject
 where reviewed_at is null order by r.created;
select s.member,d.id as deal,d.updated as reviewed_update,t.mode,t.title
 from sm.restrictions s join sm.deals d on s.member in (d.helper,d.requester)
 join sm.terms t on t.deal=d.id and t.revision=d.revision
 where s.status='suspended' and d.status='active' order by s.member,d.id;
