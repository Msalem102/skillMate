-- Local demo only. Never run this script against Supabase.
do $$
declare
 ids uuid[]; n int; uid uuid; oid uuid; did uuid;
begin
 if exists(select from sm.profiles) then return; end if;
 for n in 1..6 loop
   uid:=('00000000-0000-4000-8000-00000000000'||n)::uuid;
   ids:=array_append(ids,uid);
   insert into auth.users values(uid,'fixture'||n||'@std.yildiz.edu.tr',now());
   insert into sm.profiles(id,name,department,year,color) values(uid,
    (array['Mohamed Salem','Elif Kaya','Arda Tunç','Zeynep Akın','Can Demir','Mina Yılmaz'])[n],
    (array['Mathematical Engineering','Visual Communication Design','Media','Engineering','Computer Science','Languages'])[n],
    (array['2nd year','3rd year','2nd year','4th year','3rd year','2nd year'])[n],n-1);
   insert into sm.wallets(owner,available) values(uid,case when n=1 then 90 else 0 end);
 end loop;
 insert into sm.movements(kind,recipient,minutes) values('allocation',ids[1],90);
 for n in 1..7 loop
   oid:=('10000000-0000-4000-8000-00000000000'||n)::uuid;
   insert into sm.offers(id,owner,title,category,description,modes,wanted,minutes,price,art,created)
    values(oid,ids[(array[2,3,4,5,6,1,1])[n]],
    (array['Poster & Logo Design','Video Editing (Reels)','Calculus Tutoring','Python for Beginners','English Conversation','Video Editing (Reels)','Campus Photography'])[n],
    (array['Design','Video','Tutoring','Coding','Languages','Video','Photo'])[n],
    (array['Event posters, club logos and Instagram visuals. Usually takes 2–3 days. One round of changes.','Bring your footage and I will edit a short reel with captions.','Practice derivatives and integrals together before your exam.','Build a small project together and learn to debug it.','Practice speaking over coffee on campus.','I can help turn a club event into a short video.','Natural portraits on campus for your portfolio.'])[n],
    case when n in (1,2,6) then array['swap','paid','hours'] else array['swap','free','hours'] end,
    (array['Video editing, English speaking','Poster design','Photography','English speaking','Coding','Poster design, Photography','Logo design'])[n],
    60,(array[30000,40000,0,0,0,25000,0])[n],
    (array['poster','video','math','','','video',''])[n],now()-n*interval '1 minute');
 end loop;
 -- One pending proposal for exploring the flow immediately.
 insert into sm.deals(offer,requester,helper,agreed)
 values('10000000-0000-4000-8000-000000000001',ids[1],ids[2],array[ids[2]]) returning id into did;
 insert into sm.terms values(did,1,'Poster & Logo Design','swap','Event poster for the photography club','Video editing',180,180,0,'Next Friday','Online');
 insert into sm.messages(deal,author,body,seen) values(did,ids[2],'Hi Mohamed! I saw your poster request.',true),
 (did,ids[1],'I can edit a reel for you in return.',true),(did,ids[2],'Sounds good! First draft on Monday.',false);
end $$;
