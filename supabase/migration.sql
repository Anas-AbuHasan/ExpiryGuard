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
  store_name text := nullif(btrim(new.raw_user_meta_data ->> 'store_name'), '');
  invite_code text;
begin
  if user_role not in ('supplier', 'store', 'household') then
    raise exception 'Invalid account role';
  end if;

  if user_role = 'store' and store_name is null then
    raise exception 'Store name is required';
  end if;

  insert into public.profiles (
    id, uid, full_name, email, role, is_active
  )
  values (
    new.id,
    new.id::text,
    full_name,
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
