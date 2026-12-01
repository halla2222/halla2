-- Run once on a new Halla2 Supabase project (PostgreSQL).
begin;
create schema h2_internal;
revoke all on schema h2_internal from public;
grant usage on schema h2_internal to authenticated;
create table public.h2_shops(id uuid primary key default gen_random_uuid(),name text not null);
create table public.h2_barbers(id uuid primary key default gen_random_uuid(),shop_id uuid not null references public.h2_shops,name text not null,area text not null,specialty text not null,initials text not null,color text not null default 'teal',home boolean not null default false,bio text not null default '');
create table public.h2_services(id text primary key,name text not null,minutes integer not null check(minutes between 1 and 60),price numeric(8,2) not null check(price>=0));
create table public.h2_team(user_id uuid primary key references auth.users on delete cascade,role text not null check(role in ('barber','owner')),barber_id uuid unique references public.h2_barbers,shop_id uuid references public.h2_shops,check((role='barber' and barber_id is not null and shop_id is null) or (role='owner' and shop_id is not null and barber_id is null)));
create table public.h2_slots(id uuid primary key default gen_random_uuid(),barber_id uuid not null references public.h2_barbers,starts_at timestamptz not null,taken boolean not null default false,unique(barber_id,starts_at),check(extract(minute from starts_at at time zone 'Asia/Beirut')=0 and extract(second from starts_at at time zone 'Asia/Beirut')=0));
create table public.h2_bookings(id uuid primary key,client_id uuid not null references auth.users on delete cascade,barber_id uuid not null references public.h2_barbers,slot_id uuid not null references public.h2_slots,starts_at timestamptz not null,status text not null check(status in ('requested','confirmed','completed','cancelled')),service_id text not null references public.h2_services,service_name text not null,minutes integer not null,price numeric(8,2) not null,client_name text not null check(length(client_name) between 1 and 80),visit text not null check(visit in ('shop','home')),address text not null default '' check(length(address)<=240));
create unique index h2_one_booking on public.h2_bookings(slot_id) where status in ('requested','confirmed','completed');
create index h2_client_bookings on public.h2_bookings(client_id,starts_at);
create index h2_staff_bookings on public.h2_bookings(barber_id,starts_at);
create table public.h2_messages(id uuid primary key,client_id uuid not null references auth.users on delete cascade,barber_id uuid not null references public.h2_barbers,sender_id uuid not null references auth.users on delete cascade,body text not null default '' check(length(body)<=1000),photo text not null default '' check(length(photo)<=180000 and (photo='' or photo ~ '^data:image/jpeg;base64,[A-Za-z0-9+/=]+$')),created_at timestamptz not null default now(),check(body<>'' or photo<>''));
create index h2_chat on public.h2_messages(client_id,barber_id,created_at);
create table public.h2_blocks(client_id uuid not null references auth.users on delete cascade,barber_id uuid not null references public.h2_barbers,"by" uuid not null references auth.users on delete cascade,primary key(client_id,barber_id,"by"));
create table h2_internal.reports(message_id uuid references public.h2_messages on delete cascade,reporter uuid references auth.users on delete cascade,created_at timestamptz not null default now(),primary key(message_id,reporter));
alter table h2_internal.reports enable row level security;
create table h2_internal.invites(code uuid primary key default gen_random_uuid(),shop_id uuid not null references public.h2_shops,expires_at timestamptz not null default now()+interval '48 hours');
alter table h2_internal.invites enable row level security;

-- Membership is assigned by the service operator. A client cannot promote themselves.
create function h2_internal.staff(b uuid) returns boolean language sql stable security invoker set search_path='' as $$
 select exists(select 1 from public.h2_team t join public.h2_barbers x on x.id=b
 where t.user_id=(select auth.uid()) and (t.barber_id=b or t.shop_id=x.shop_id)); $$;
create function h2_internal.chat_member(c uuid,b uuid) returns boolean language sql stable security invoker set search_path='' as $$
 select (select auth.uid())=c or exists(select 1 from public.h2_team t where t.user_id=(select auth.uid()) and t.barber_id=b); $$;
do $$ declare n text; begin
 foreach n in array array['shops','barbers','services','team','slots','bookings','messages','blocks'] loop
   execute format('alter table public.%I enable row level security','h2_'||n);
   execute format('revoke all on public.%I from public,anon,authenticated','h2_'||n);
   execute format('grant select on public.%I to authenticated','h2_'||n);
 end loop;
 foreach n in array array['shops','barbers','services','slots'] loop
   execute format('grant select on public.%I to anon','h2_'||n);
   execute format('create policy catalog on public.%I for select to anon,authenticated using(true)','h2_'||n);
 end loop;
end $$;
create policy own_identity on public.h2_team for select to authenticated using(user_id=(select auth.uid()));
create policy bookings on public.h2_bookings for select to authenticated using(client_id=(select auth.uid()) or h2_internal.staff(barber_id));
create policy messages on public.h2_messages for select to authenticated using(h2_internal.chat_member(client_id,barber_id));
create policy blocks on public.h2_blocks for select to authenticated using(h2_internal.chat_member(client_id,barber_id));
create function h2_internal.lb_mobile(phone text) returns boolean language sql immutable strict security invoker set search_path='' as $$select phone ~ '^[+]?961((?:(?:3|81)[0-9]|7(?:[01][0-9]|6[013-9]|8[7-9]|9[0-4]))[0-9]{5})$'$$;
revoke all on function h2_internal.lb_mobile(text) from public,anon,authenticated;
create function h2_internal.booking_action(op text,p jsonb) returns void language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); s public.h2_slots; b public.h2_bookings; srv public.h2_services; bid uuid; cid uuid; target text; t timestamptz; addr text;
begin
 if u is null or not exists(select 1 from auth.users where id=u and (op='delete_account' or (phone_confirmed_at is not null and h2_internal.lb_mobile(phone)))) then raise exception 'Sign in first.'; end if;
 if op='reserve' then
   if exists(select 1 from public.h2_team where user_id=u) then raise exception 'Use a client account to book.'; end if;
   select * into s from public.h2_slots where id=(p->>'slot_id')::uuid for update;
   if exists(select 1 from public.h2_bookings where id=(p->>'id')::uuid and client_id=u) then return; end if;
   if s.id is null or s.taken or s.starts_at<=now() then raise exception 'This time is no longer available.'; end if;
   select * into strict srv from public.h2_services where id=p->>'service_id';
   addr:=case when p->>'visit'='home' then trim(p->>'address') else '' end;
   if p->>'visit'='home' and (coalesce(addr,'')='' or not (select home from public.h2_barbers where id=s.barber_id)) then raise exception 'A home visit needs a supported barber and address.'; end if;
   insert into public.h2_bookings values ((p->>'id')::uuid,u,s.barber_id,s.id,s.starts_at,'requested',srv.id,srv.name,srv.minutes,srv.price,trim(p->>'client_name'),p->>'visit',addr);
   update public.h2_slots set taken=true where id=s.id;
 elsif op='status' then
   select * into strict b from public.h2_bookings where id=(p->>'id')::uuid for update;
   if b.client_id<>u and not h2_internal.staff(b.barber_id) then raise exception 'Appointment unavailable.'; end if;
   target:=p->>'status'; if target=b.status then return; end if;
   if not coalesce((target='cancelled' and b.status in ('requested','confirmed')) or (h2_internal.staff(b.barber_id) and ((target='confirmed' and b.status='requested') or (target='completed' and b.status='confirmed' and b.starts_at<=now()))),false) then raise exception 'That change is unavailable.'; end if;
   update public.h2_bookings set status=target where id=b.id;
   if target='cancelled' then update public.h2_slots set taken=false where id=b.slot_id; end if;
 elsif op='slot' then
   bid:=(p->>'barber_id')::uuid; t:=(p->>'starts_at')::timestamptz;
   if not h2_internal.staff(bid) or t<=now() then raise exception 'Choose an authorized barber and future time.'; end if;
   insert into public.h2_slots(barber_id,starts_at) values(bid,t) on conflict(barber_id,starts_at) do nothing;
 elsif op in ('send','block','report') then
   bid:=(p->>'barber_id')::uuid; cid:=(p->>'client_id')::uuid;
   if not coalesce(h2_internal.chat_member(cid,bid),false) then raise exception 'Private conversation.'; end if;
   perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(bid::text||cid::text,0));
   if op='block' then insert into public.h2_blocks values(cid,bid,u) on conflict do nothing;
   elsif op='report' then
     if not exists(select 1 from public.h2_messages where id=(p->>'message_id')::uuid and client_id=cid and barber_id=bid and sender_id<>u) then raise exception 'Choose a received message.'; end if;
     insert into h2_internal.reports(message_id,reporter) values((p->>'message_id')::uuid,u) on conflict do nothing;
   else
     if exists(select 1 from public.h2_blocks where client_id=cid and barber_id=bid) then raise exception 'This conversation is blocked.'; end if;
     if u<>cid and not exists(select 1 from public.h2_messages where client_id=cid and barber_id=bid) then raise exception 'Client must start the conversation.'; end if;
     if exists(select 1 from public.h2_messages where id=(p->>'id')::uuid and sender_id=u) then return; end if;
     insert into public.h2_messages(id,client_id,barber_id,sender_id,body,photo) values((p->>'id')::uuid,cid,bid,u,trim(coalesce(p->>'body','')),coalesce(p->>'photo',''));
   end if;
 elsif op='delete_account' then
   if p->>'confirm' is distinct from 'DELETE' then raise exception 'Confirmation required.'; end if;
   update public.h2_slots set taken=false where id in (select slot_id from public.h2_bookings where client_id=u and starts_at>now() and status in ('requested','confirmed'));
   delete from auth.users where id=u;
 else raise exception 'Unknown action.'; end if;
end $$;
create function public.h2_action(op text,p jsonb) returns void language sql security invoker set search_path='' as $$select h2_internal.booking_action(op,p)$$;
revoke all on all functions in schema h2_internal from public,anon,authenticated;
grant execute on function h2_internal.staff(uuid),h2_internal.chat_member(uuid,uuid),h2_internal.booking_action(text,jsonb) to authenticated;
revoke all on function public.h2_action(text,jsonb) from public,anon;
grant execute on function public.h2_action(text,jsonb) to authenticated;
-- A new owner creates a new shop. Joining an existing shop requires a private, expiring invitation.
create function h2_internal.onboard(kind text,p jsonb) returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); shop uuid; barber uuid; invite uuid; label text:=left(trim(p->>'name'),80); area text:=left(trim(p->>'area'),80);
begin
 if u is null then raise exception 'Sign in first.'; end if;
 perform 1 from auth.users where id=u and phone_confirmed_at is not null and h2_internal.lb_mobile(phone) for update; if not found then raise exception 'Sign in first.'; end if;
 if kind='invite' then
  select shop_id into strict shop from public.h2_team where user_id=u and role='owner';
  insert into h2_internal.invites(shop_id) values(shop) returning code into invite; return invite;
 end if;
 if exists(select 1 from public.h2_team where user_id=u) then raise exception 'Your account already has a staff role.'; end if;
 if exists(select 1 from public.h2_bookings where client_id=u and status in ('requested','confirmed')) then raise exception 'Finish or cancel your client appointments before switching roles.'; end if;
 if coalesce(label,'')='' or coalesce(area,'')='' then raise exception 'Enter a name and area.'; end if;
 if kind in ('owner','independent') then
  insert into public.h2_shops(name) values(label) returning id into shop;
 elsif kind='join' then
  delete from h2_internal.invites where code=(p->>'code')::uuid and expires_at>now() returning shop_id into shop;
  if shop is null then raise exception 'This invite is invalid or expired.'; end if;
 else raise exception 'Unknown membership option.'; end if;
 if kind='owner' then insert into public.h2_team(user_id,role,shop_id) values(u,'owner',shop);
 else
  insert into public.h2_barbers(shop_id,name,area,specialty,initials,home,bio) values(shop,label,area,left(trim(coalesce(p->>'specialty','Haircuts')),120),upper(left(label,2)),coalesce((p->>'home')::boolean,false),left(trim(coalesce(p->>'bio','')),500)) returning id into barber;
  insert into public.h2_team(user_id,role,barber_id) values(u,'barber',barber);
 end if; return shop;
end $$;
create function public.h2_onboard(kind text,p jsonb) returns uuid language sql security invoker set search_path='' as $$select h2_internal.onboard(kind,p)$$;
revoke all on function h2_internal.onboard(text,jsonb),public.h2_onboard(text,jsonb) from public,anon,authenticated;
grant execute on function h2_internal.onboard(text,jsonb),public.h2_onboard(text,jsonb) to authenticated;
insert into public.h2_services(id,name,minutes,price) values ('cut','Haircut',45,20),('beard','Beard trim',30,12),('cut-beard','Haircut & beard',60,30);
-- Enable this function as the Before User Created hook in Authentication > Hooks.
create function public.h2_before_signup(event jsonb) returns jsonb language sql immutable security invoker set search_path='' as $$
 select case when coalesce(h2_internal.lb_mobile(event->'user'->>'phone'),false) then '{}'::jsonb
 else jsonb_build_object('error',jsonb_build_object('http_code',403,'message','Halla2 requires a Lebanese mobile number.')) end $$;
revoke all on function public.h2_before_signup(jsonb) from public,anon,authenticated;
grant usage on schema h2_internal to supabase_auth_admin;
grant execute on function h2_internal.lb_mobile(text),public.h2_before_signup(jsonb) to supabase_auth_admin;
commit;
