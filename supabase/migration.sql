alter table public.profiles
  add column if not exists supplier_name text;

update public.profiles
set supplier_name = full_name
where role = 'supplier'
  and nullif(btrim(supplier_name), '') is null;

update public.supplier_stores links
set supplier_name = profiles.supplier_name
from public.profiles
where profiles.id = links.supplier_id
  and profiles.role = 'supplier'
  and nullif(btrim(profiles.supplier_name), '') is not null;

update public.product_batches batches
set supplier_name = profiles.supplier_name
from public.profiles
where profiles.id = batches.supplier_id
  and profiles.role = 'supplier'
  and nullif(btrim(profiles.supplier_name), '') is not null;

alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check
  check (role in ('supplier', 'store', 'household'));

create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  user_role text := coalesce(new.raw_user_meta_data ->> 'role', 'supplier');
  full_name text := coalesce(new.raw_user_meta_data ->> 'full_name', '');
  supplier_name text := nullif(
    btrim(new.raw_user_meta_data ->> 'supplier_name'),
    ''
  );
  store_name text := nullif(btrim(new.raw_user_meta_data ->> 'store_name'), '');
  invite_code text;
begin
  if user_role not in ('supplier', 'store', 'household') then
    raise exception 'Invalid account role';
  end if;

  if user_role = 'store' and store_name is null then
    raise exception 'Store name is required';
  end if;
  if user_role = 'supplier' and supplier_name is null then
    raise exception 'Supplier name is required';
  end if;

  insert into public.profiles (
    id, uid, full_name, supplier_name, email, role, is_active
  )
  values (
    new.id,
    new.id::text,
    full_name,
    supplier_name,
    coalesce(new.email, ''),
    user_role,
    true
  );

  if user_role = 'store' then
    loop
      invite_code := upper(
        substr(replace(pg_catalog.gen_random_uuid()::text, '-', ''), 1, 8)
      );
      exit when not exists (
        select 1 from public.store_invites where code = invite_code
      );
    end loop;

    insert into public.stores (
      store_id, store_name, owner_id, invitation_code, is_active
    )
    values (
      new.id::text,
      store_name,
      new.id,
      invite_code,
      true
    );

    insert into public.store_invites (
      code, store_id, store_name, active
    )
    values (
      invite_code,
      new.id::text,
      store_name,
      true
    );
  end if;

  return new;
end;
$function$;

create or replace function public.update_my_profile(
  p_full_name text,
  p_supplier_name text default null,
  p_store_name text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  account_id uuid := auth.uid();
  account_role text;
begin
  if account_id is null then
    raise exception 'Authentication is required';
  end if;
  if nullif(btrim(p_full_name), '') is null then
    raise exception 'Full name is required';
  end if;

  select role into account_role
  from public.profiles
  where id = account_id
  for update;

  if account_role is null then
    raise exception 'Profile not found';
  end if;
  if account_role = 'supplier' and nullif(btrim(p_supplier_name), '') is null then
    raise exception 'Supplier name is required';
  end if;
  if account_role = 'store' and nullif(btrim(p_store_name), '') is null then
    raise exception 'Store name is required';
  end if;

  update public.profiles
  set full_name = btrim(p_full_name),
      supplier_name = case
        when account_role = 'supplier' then btrim(p_supplier_name)
        else supplier_name
      end
  where id = account_id;

  if account_role = 'supplier' then
    update public.supplier_stores
    set supplier_name = btrim(p_supplier_name)
    where supplier_id = account_id;
    update public.product_batches
    set supplier_name = btrim(p_supplier_name)
    where supplier_id = account_id;
  elsif account_role = 'store' then
    update public.stores
    set store_name = btrim(p_store_name)
    where owner_id = account_id;
    if not found then
      raise exception 'Store profile not found';
    end if;
    update public.store_invites
    set store_name = btrim(p_store_name)
    where store_id = account_id::text;
    update public.supplier_stores
    set store_name = btrim(p_store_name)
    where store_id = account_id::text;
    update public.product_batches
    set store_name = btrim(p_store_name)
    where store_id = account_id::text;
  end if;
end;
$function$;

grant execute on function public.update_my_profile(text, text, text)
  to authenticated;

create table if not exists public.households (
  id uuid primary key default gen_random_uuid(),
  invite_code text not null unique default upper(substr(md5(random()::text), 1, 8)),
  created_by uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.household_memberships (
  user_id uuid primary key references auth.users(id) on delete cascade,
  household_id uuid not null references public.households(id) on delete cascade
);

create table if not exists public.household_items (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  name text not null,
  production_date date,
  expiry_date date not null,
  quantity integer not null check (quantity > 0),
  barcode text,
  created_at timestamptz not null default now()
);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  body text not null,
  type text not null,
  entity_type text not null,
  entity_id text,
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create table if not exists public.notification_delivery_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  platform text not null,
  token text not null,
  updated_at timestamptz not null default now(),
  unique (user_id, platform, token)
);

alter table public.notifications enable row level security;
alter table public.notification_delivery_tokens enable row level security;

drop policy if exists "notifications own read" on public.notifications;
create policy "notifications own read" on public.notifications
  for select using (auth.uid() = user_id);

drop policy if exists "notifications own update" on public.notifications;
create policy "notifications own update" on public.notifications
  for update using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "device tokens own manage" on public.notification_delivery_tokens;
create policy "device tokens own manage" on public.notification_delivery_tokens
  for all using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create or replace function public.notify_store_product_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  target_user uuid;
  action_text text;
  batch_name text;
  batch_id text;
  event_type text;
begin
  if tg_op = 'DELETE' then
    batch_name := coalesce(old.product_name, 'منتج');
    batch_id := old.batch_id;
    event_type := 'product_deleted';
    action_text := 'تم حذف المنتج';
    select s.owner_id into target_user
    from public.stores s
    where s.store_id = old.store_id
    limit 1;
  else
    batch_name := coalesce(new.product_name, 'منتج');
    batch_id := new.batch_id;
    event_type := case when tg_op = 'INSERT' then 'product_added' else 'product_updated' end;
    action_text := case when tg_op = 'INSERT' then 'تمت إضافة منتج جديد' else 'تم تحديث منتج' end;
    select s.owner_id into target_user
    from public.stores s
    where s.store_id = new.store_id
    limit 1;
  end if;

  if target_user is not null then
    insert into public.notifications (
      user_id, title, body, type, entity_type, entity_id
    ) values (
      target_user,
      action_text,
      batch_name,
      event_type,
      'product_batch',
      batch_id
    );
  end if;
  return coalesce(new, old);
end;
$$;

drop trigger if exists on_product_batch_notification on public.product_batches;
create trigger on_product_batch_notification
after insert or update or delete on public.product_batches
for each row execute function public.notify_store_product_change();

create or replace function public.notify_household_item_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  member record;
  item_name text;
  item_id text;
  event_type text;
  action_text text;
  household_id_value uuid;
begin
  if tg_op = 'DELETE' then
    item_name := coalesce(old.name, 'منتج');
    item_id := old.id::text;
    household_id_value := old.household_id;
    event_type := 'household_item_deleted';
    action_text := 'تم حذف منتج من قائمة البيت';
  else
    item_name := coalesce(new.name, 'منتج');
    item_id := new.id::text;
    household_id_value := new.household_id;
    event_type := case when tg_op = 'INSERT' then 'household_item_added' else 'household_item_updated' end;
    action_text := case when tg_op = 'INSERT' then 'تمت إضافة منتج جديد للبيت' else 'تم تحديث منتج في البيت' end;
  end if;

  for member in
    select hm.user_id
    from public.household_memberships hm
    where hm.household_id = household_id_value
  loop
    insert into public.notifications (
      user_id, title, body, type, entity_type, entity_id
    ) values (
      member.user_id,
      action_text,
      item_name,
      event_type,
      'household_item',
      item_id
    );
  end loop;
  return coalesce(new, old);
end;
$$;

drop trigger if exists on_household_item_notification on public.household_items;
create trigger on_household_item_notification
after insert or update or delete on public.household_items
for each row execute function public.notify_household_item_change();

create or replace function public.generate_expiry_notifications()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  added_count integer := 0;
  row record;
  member record;
  target_user uuid;
  remaining integer;
  status_name text;
  title_text text;
begin
  for row in
    select p.batch_id as entity_id,
           p.product_name as item_name,
           p.expiry_date,
           p.store_id
    from public.product_batches p
  loop
    remaining := row.expiry_date::date - current_date;
    if remaining <= 0 then
      status_name := 'expired';
      title_text := 'منتج منتهي';
    elsif remaining <= 3 then
      status_name := 'urgent';
      title_text := 'تنبيه عاجل لانتهاء منتج';
    elsif remaining <= 7 then
      status_name := 'expiring_soon';
      title_text := 'قرب انتهاء منتج';
    else
      continue;
    end if;

    select s.owner_id into target_user
    from public.stores s
    where s.store_id = row.store_id
    limit 1;

    if target_user is not null and not exists (
      select 1
      from public.notifications n
      where n.user_id = target_user
        and n.type = status_name
        and n.entity_type = 'product_batch'
        and n.entity_id = row.entity_id
        and n.created_at::date = current_date
    ) then
      insert into public.notifications (
        user_id, title, body, type, entity_type, entity_id
      ) values (
        target_user,
        title_text,
        row.item_name,
        status_name,
        'product_batch',
        row.entity_id
      );
      added_count := added_count + 1;
    end if;
  end loop;

  for row in
    select hi.id::text as entity_id,
           hi.name as item_name,
           hi.expiry_date,
           hi.household_id
    from public.household_items hi
  loop
    remaining := row.expiry_date::date - current_date;
    if remaining <= 0 then
      status_name := 'expired';
      title_text := 'منتج منتهي في البيت';
    elsif remaining <= 3 then
      status_name := 'urgent';
      title_text := 'تنبيه عاجل في البيت';
    elsif remaining <= 7 then
      status_name := 'expiring_soon';
      title_text := 'قرب انتهاء منتج في البيت';
    else
      continue;
    end if;

    for member in
      select hm.user_id
      from public.household_memberships hm
      where hm.household_id = row.household_id
    loop
      if not exists (
        select 1
        from public.notifications n
        where n.user_id = member.user_id
          and n.type = status_name
          and n.entity_type = 'household_item'
          and n.entity_id = row.entity_id
          and n.created_at::date = current_date
      ) then
        insert into public.notifications (
          user_id, title, body, type, entity_type, entity_id
        ) values (
          member.user_id,
          title_text,
          row.item_name,
          status_name,
          'household_item',
          row.entity_id
        );
        added_count := added_count + 1;
      end if;
    end loop;
  end loop;
  return added_count;
end;
$$;

alter table public.household_items
  add column if not exists production_date date;

update public.household_items
set production_date = expiry_date
where production_date is null;

alter table public.household_items
  alter column production_date set not null;

alter table public.household_items
  drop constraint if exists household_items_production_before_expiry_check;
alter table public.household_items
  add constraint household_items_production_before_expiry_check
  check (production_date <= expiry_date);

alter table public.households enable row level security;
alter table public.household_memberships enable row level security;
alter table public.household_items enable row level security;

alter table public.profiles replica identity full;
alter table public.stores replica identity full;
alter table public.store_invites replica identity full;
alter table public.supplier_stores replica identity full;
alter table public.product_batches replica identity full;
alter table public.households replica identity full;
alter table public.household_memberships replica identity full;
alter table public.household_items replica identity full;
alter table public.notifications replica identity full;
alter table public.notification_delivery_tokens replica identity full;

create extension if not exists pg_net;

create or replace function public.dispatch_notification_push()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  dispatch_secret text;
begin
  select decrypted_secret into dispatch_secret
  from vault.decrypted_secrets
  where name = 'push_dispatch_secret'
  limit 1;

  perform net.http_post(
    url := 'https://yxtlcsxqeohkwvzlsxwc.supabase.co/functions/v1/send-fcm',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-expiryguard-secret', coalesce(dispatch_secret, '')
    ),
    body := jsonb_build_object(
      'user_id', new.user_id,
      'title', new.title,
      'body', new.body,
      'type', new.type,
      'entity_type', new.entity_type,
      'entity_id', new.entity_id
    )
  );
  return new;
end;
$$;

drop trigger if exists on_notification_push_dispatch on public.notifications;
create trigger on_notification_push_dispatch
after insert on public.notifications
for each row execute function public.dispatch_notification_push();

do $$
begin
  begin
    alter publication supabase_realtime add table public.profiles;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.stores;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.store_invites;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.supplier_stores;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.product_batches;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.households;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.household_memberships;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.household_items;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.notifications;
  exception when duplicate_object then null;
  end;
  begin
    alter publication supabase_realtime add table public.notification_delivery_tokens;
  exception when duplicate_object then null;
  end;
end $$;

drop policy if exists "household members read" on public.households;
create policy "household members read" on public.households
  for select using (exists (
    select 1 from public.household_memberships m
    where m.household_id = households.id and m.user_id = auth.uid()
  ));

drop policy if exists "authenticated find household by invite" on public.households;
create policy "authenticated find household by invite" on public.households
  for select using (auth.role() = 'authenticated');

drop policy if exists "household creators create" on public.households;
create policy "household creators create" on public.households
  for insert with check (auth.uid() = created_by);

drop policy if exists "household membership own" on public.household_memberships;
create policy "household membership own" on public.household_memberships
  for all using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "household items members" on public.household_items;
create policy "household items members" on public.household_items
  for all using (exists (
    select 1 from public.household_memberships m
    where m.household_id = household_items.household_id
      and m.user_id = auth.uid()
  ))
  with check (exists (
    select 1 from public.household_memberships m
    where m.household_id = household_items.household_id
      and m.user_id = auth.uid()
  ));

do $$
begin
  begin
    create extension if not exists pg_cron;
  exception when insufficient_privilege then
    raise notice 'pg_cron requires Supabase project permissions';
  end;
end $$;

do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    if exists (
      select 1
      from cron.job
      where jobname = 'expiryguard-expiry-notifications'
    ) then
      perform cron.unschedule('expiryguard-expiry-notifications');
    end if;
    perform cron.schedule(
      'expiryguard-expiry-notifications',
      '0 8 * * *',
      'select public.generate_expiry_notifications();'
    );
  end if;
end $$;
