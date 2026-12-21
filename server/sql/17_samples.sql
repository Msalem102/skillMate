-- Check canonical Base64 and the structure of a static PNG or JPEG before a gallery change.
create or replace function sm.image_size(data text) returns int
language plpgsql immutable set search_path=pg_catalog as $$
declare b bytea; n int; pos int; len int; w int; h int; tag text; marker int;
        has_pixels boolean:=false; has_palette boolean:=false; color int; has_huffman boolean:=false;
        crc bigint; lookup bigint[]:='{}';
begin
 if data is null or length(data) not between 20 and 533336 or
    length(data)%4<>0 or data !~ '^[A-Za-z0-9+/]+={0,2}$' then
    raise exception 'Invalid image encoding.';
 end if;
 b:=decode(data,'base64'); n:=length(b);
 if replace(encode(b,'base64'),chr(10),'')<>data then raise exception 'Invalid image encoding.'; end if;
 if n>400000 then raise exception 'Image exceeds 400 KB.'; end if;
 if substring(b from 1 for 8)=decode('89504e470d0a1a0a','hex') and n>=57 then
   -- PNG stores a CRC-32 for each chunk, covering the type and payload.
   for i in 0..255 loop
     crc:=i;
     for j in 1..8 loop
       crc:=(crc>>1) # case when (crc&1)=1 then 3988292384 else 0 end;
     end loop;
     lookup:=array_append(lookup,crc);
   end loop;
   pos:=8;
   while pos+12<=n loop
     len:=('x'||encode(substring(b from pos+1 for 4),'hex'))::bit(32)::int;
     if len<0 or len>n-pos-12 then exit; end if;
     crc:=4294967295;
     for i in pos+4..pos+7+len loop
       crc:=(crc>>8) # lookup[1+((crc # get_byte(b,i))&255)::int];
     end loop;
     if (crc # 4294967295)<>('x'||encode(substring(b from pos+len+9 for 4),'hex'))::bit(32)::bigint then exit; end if;
     tag:=encode(substring(b from pos+5 for 4),'escape');
     if pos=8 then
       if tag<>'IHDR' or len<>13 then exit; end if;
       w:=('x'||encode(substring(b from 17 for 4),'hex'))::bit(32)::int;
       h:=('x'||encode(substring(b from 21 for 4),'hex'))::bit(32)::int;
       color:=get_byte(b,25);
       if color not in (0,2,3,4,6) or get_byte(b,24) not in (1,2,4,8,16)
         or (color in (2,4,6) and get_byte(b,24)<8) or (color=3 and get_byte(b,24)=16)
         or get_byte(b,26)<>0 or get_byte(b,27)<>0 or get_byte(b,28)>1 then exit; end if;
     elsif tag='PLTE' then
       if has_pixels or len not between 3 and 768 or len%3<>0 then exit; end if;
       has_palette:=true;
     elsif tag='IDAT' then
       if not has_pixels and (len<2 or get_byte(b,pos+8)%16<>8 or
          (get_byte(b,pos+8)*256+get_byte(b,pos+9))%31<>0) then exit; end if;
       has_pixels:=true;
     elsif tag='IEND' then
       if len=0 and pos+12=n and has_pixels and (color<>3 or has_palette)
          and w between 1 and 950 and h between 1 and 950 then return n; end if;
       exit;
     elsif tag='acTL' or tag !~ '^[a-z][A-Za-z]{3}$' then exit;
     end if;
     pos:=pos+len+12;
   end loop;
 elsif substring(b from 1 for 2)=decode('ffd8','hex') and substring(b from n-1)=decode('ffd9','hex') then
   pos:=2;
   while pos+4<n and get_byte(b,pos)=255 loop
     pos:=pos+1; marker:=get_byte(b,pos);
     if marker=255 then continue; end if;
     pos:=pos+1;
     len:=get_byte(b,pos)*256+get_byte(b,pos+1);
     if len<2 or pos+len>n-2 then exit; end if;
     if marker in (192,193,194) then
       if len<11 or w is not null or get_byte(b,pos+2)<>8 or len<>8+3*get_byte(b,pos+7) then exit; end if;
       h:=get_byte(b,pos+3)*256+get_byte(b,pos+4);
       w:=get_byte(b,pos+5)*256+get_byte(b,pos+6);
     elsif marker=196 then has_huffman:=len>=20;
     elsif marker=219 then has_palette:=len>=67;
     elsif marker=218 then
       if len>=8 and len=6+2*get_byte(b,pos+2) and pos+len<n-2 and has_huffman and has_palette and w between 1 and 950 and h between 1 and 950 then return n; end if;
       exit;
     end if;
     pos:=pos+len;
   end loop;
 end if;
 raise exception 'Choose a valid PNG or JPEG up to 950 × 950 pixels.';
end $$;

-- Cover imports and direct writes as well as gallery replacement through the API.
-- Existing legacy rows remain readable so owners can remove or replace them.
create or replace function sm.check_sample() returns trigger
language plpgsql set search_path=sm,pg_catalog as $$
begin
 perform sm.image_size(new.data);
 return new;
end $$;
create or replace trigger validate_sample before insert or update of data on sm.samples
 for each row execute function sm.check_sample();
create or replace trigger validate_photo before insert or update of data on sm.profile_photos
 for each row execute function sm.check_sample();
