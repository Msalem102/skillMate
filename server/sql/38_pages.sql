-- A null options argument is the legacy state response. Version 2 returns at
-- most 40 rows per collection. Each cursor is the last immutable key received.
create or replace function sm.read_state(me uuid, options jsonb) returns jsonb
language plpgsql stable set search_path=sm,pg_catalog as $$
declare
 page_size integer:=case when options is not null then 40 end;
 cursor_keys jsonb:=options->'before';
 since bigint:=coalesce((options->>'since')::bigint,0);
 generation text;
 result jsonb;
begin
 if options is not null then
   -- Refresh cached profiles once to include photo IDs.
   select md5('profile-photos-v1:'||me::text||coalesce(string_agg(token::text,',' order by scope),'')) into generation
     from cache_resets where scope in ('all',me::text);
   if generation is distinct from options->>'generation' then
     since:=0;
     cursor_keys:=null;
   end if;
 end if;
 select jsonb_build_object(
   'me',me,
   'wallet',(select to_jsonb(w) from wallets w where owner=me),
   'profiles',(select jsonb_agg((to_jsonb(p)-'auth_id'-'sync_xid')||jsonb_build_object(
     'photo_id',(select id from profile_photos where owner=p.id),'completed',
     (select count(*) from deals where status='completed' and p.id in (helper,requester))) order by p.id desc)
     from (select * from profiles where sync_xid>=since and
       (cursor_keys is null or id<(cursor_keys->>'profiles')::uuid) order by id desc limit page_size) p),
   'offers',(select jsonb_agg((to_jsonb(o)-'sync_xid')||jsonb_build_object(
      'wanted',case when 'swap'=any(o.modes) then o.wanted else '' end,
      'samples',
      (select count(*) from samples where offer=o.id)) order by
      case when page_size is null then o.created end desc,o.id desc)
     from (select * from offers x where sync_xid>=since and
       (cursor_keys is null or x.id<(cursor_keys->>'offers')::uuid) and
       (active or owner=me or exists(select from deals where offer=x.id and requester=me))
       order by x.id desc limit page_size) o),
   'saved',(select jsonb_agg(s.offer order by s.offer desc) from
     -- Restoring changes the offer, even though its bookmark is untouched.
     (select b.offer from saved b join offers x on x.id=b.offer
       where b.member=me and x.active and (b.sync_xid>=since or x.sync_xid>=since) and
       (cursor_keys is null or b.offer<(cursor_keys->>'saved')::uuid) order by b.offer desc limit page_size) s),
   'movements',(select jsonb_agg(to_jsonb(m)-'sync_xid' order by m.id desc)
     from (select * from movements where me in (payer,recipient) and sync_xid>=since and
       (cursor_keys is null or id<(cursor_keys->>'movements')::bigint) order by id desc limit page_size) m),
   'deals',(select jsonb_agg((to_jsonb(d)-'sync_xid')||jsonb_build_object(
       'peer_closed',exists(select from restrictions where status='closed'
         and member=case when d.requester=me then d.helper else d.requester end),
       'terms',to_jsonb(t),'offer_notice',to_jsonb(n),
       'hold_review',case when h.deal is null then null when h.decision is null then 'pending'
         when h.operator_name is not null then h.decision else 'mutual' end)
       ||case when page_size is null then '{}'::jsonb else jsonb_build_object(
         'last_message',(select to_jsonb(m)-'sync_xid' from messages m where m.deal=d.id order by id desc limit 1),
         'unread',(select count(*) from messages m where m.deal=d.id and m.author<>me and not m.seen))
       end order by case when page_size is null then d.updated end desc,d.id desc)
     from (select * from deals where me in (requester,helper) and sync_xid>=since and
       (cursor_keys is null or id<(cursor_keys->>'deals')::uuid) order by id desc limit page_size) d
     join terms t on (t.deal,t.revision)=(d.id,d.revision)
     left join offer_notices n on n.deal=d.id and n.recipient=me
     left join hold_reviews h on h.deal=d.id),
   'messages',(select jsonb_agg(to_jsonb(m)-'sync_xid' order by
       case when page_size is null then m.id end,m.id desc)
     from (select m.* from messages m join deals d on d.id=m.deal
       where me in (d.requester,d.helper) and m.sync_xid>=since and
       (cursor_keys is null or m.id<(cursor_keys->>'messages')::bigint)
       order by m.id desc limit page_size) m),
   'reviews',(select jsonb_agg((to_jsonb(r)-'sync_xid'-'public_id'-'deal')
     ||case when me in (r.author,r.target) then jsonb_build_object('deal',r.deal) else '{}'::jsonb end
     ||case when page_size is null then '{}'::jsonb else jsonb_build_object('id',r.public_id) end
       order by case when page_size is null then r.created end desc,r.public_id desc)
     from (select * from reviews where sync_xid>=since and
       (cursor_keys is null or public_id<(cursor_keys->>'reviews')::uuid) order by public_id desc limit page_size) r)
 ) into result;
 if options is null then return result; end if;
 return result||jsonb_build_object('generation',generation,'since',pg_snapshot_xmin(pg_current_snapshot())::text,
   'page_size',page_size);
end $$;

create or replace function sm.thread_page(me uuid, ticket uuid, older bigint) returns jsonb
language sql stable set search_path=sm,pg_catalog as $$
 select coalesce(jsonb_agg(to_jsonb(m)-'sync_xid' order by m.id desc),'[]')
 from (select m.* from messages m join deals d on d.id=m.deal
   where d.id=ticket and me in (d.requester,d.helper) and (older is null or m.id<older)
   order by m.id desc limit 40) m
$$;
