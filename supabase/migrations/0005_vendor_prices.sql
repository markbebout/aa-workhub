-- WorkHub: only admins can change the vendor price sheets
-- Run once in Supabase: SQL Editor -> New query -> paste -> Run. Safe to run again.
--
-- The agreed vendor prices (Vendor prices page) live in the settings row
-- "vendorprices". Everyone on the team can read them; like the price book,
-- only admins can change them. Editors can still change other settings.

drop policy if exists "editors write settings"  on public.settings;
drop policy if exists "editors change settings" on public.settings;

create policy "editors write settings" on public.settings for insert to authenticated
  with check (public.can_edit() and (id not in ('pricebook', 'vendorprices') or public.is_admin()));
create policy "editors change settings" on public.settings for update to authenticated
  using (public.can_edit() and (id not in ('pricebook', 'vendorprices') or public.is_admin()))
  with check (public.can_edit() and (id not in ('pricebook', 'vendorprices') or public.is_admin()));
