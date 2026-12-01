begin;
alter table public.h2_barbers add column active boolean not null default true;
-- Keep historical appointment references while removing the deleted barber's public profile.
create function h2_internal.remove_staff() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if old.role='barber' then
  update public.h2_barbers set active=false,name='Former barber',area='',specialty='',initials='–',bio='',home=false where id=old.barber_id;
  update public.h2_slots set taken=true where barber_id=old.barber_id and starts_at>now();
  update public.h2_bookings set status='cancelled' where barber_id=old.barber_id and status in ('requested','confirmed');
  delete from public.h2_messages where barber_id=old.barber_id;
  delete from public.h2_blocks where barber_id=old.barber_id;
 elsif old.role='owner' then
  delete from h2_internal.invites where shop_id=old.shop_id;
  update public.h2_shops set name='Former shop' where id=old.shop_id and not exists(select 1 from public.h2_barbers where shop_id=old.shop_id and active);
 end if;
 return old;
end $$;
revoke all on function h2_internal.remove_staff() from public,anon,authenticated;
create trigger before_staff_removal before delete on public.h2_team for each row execute function h2_internal.remove_staff();
create function h2_internal.validate_active_profile() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if not exists(select 1 from public.h2_barbers where id=new.barber_id and active) then raise exception 'This profile is closed.'; end if;
 return new;
end $$;
revoke all on function h2_internal.validate_active_profile() from public,anon,authenticated;
create trigger live_staff_slot before insert on public.h2_slots for each row execute function h2_internal.validate_active_profile();
create trigger live_staff_booking before insert on public.h2_bookings for each row execute function h2_internal.validate_active_profile();
create trigger live_staff_message before insert on public.h2_messages for each row execute function h2_internal.validate_active_profile();
create index h2_invite_shop on h2_internal.invites(shop_id);
create index h2_report_author on h2_internal.reports(reporter);
create index h2_shop_staff on public.h2_barbers(shop_id);
create index h2_block_barber on public.h2_blocks(barber_id);
create index h2_block_author on public.h2_blocks("by");
create index h2_booking_service on public.h2_bookings(service_id);
create index h2_booking_slot on public.h2_bookings(slot_id);
create index h2_message_barber on public.h2_messages(barber_id);
create index h2_message_author on public.h2_messages(sender_id);
create index h2_team_shop on public.h2_team(shop_id);
commit;
