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
