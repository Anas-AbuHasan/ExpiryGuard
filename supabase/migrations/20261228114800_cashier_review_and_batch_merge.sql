drop index if exists public.product_batches_merge_key_uidx;

create unique index if not exists product_batches_barcode_expiry_uidx
  on public.product_batches (supplier_id, store_id, barcode, expiry_date)
  where barcode is not null and btrim(barcode) <> '';

create unique index if not exists product_batches_no_barcode_merge_uidx
  on public.product_batches (
    supplier_id,
    store_id,
    (lower(btrim(product_name))),
    production_date,
    expiry_date
  )
  where barcode is null or btrim(barcode) = '';

create or replace function public.add_product_batch(
  p_batch_id text,
  p_product_name text,
  p_production_date text,
  p_expiry_date text,
  p_quantity integer,
  p_barcode text,
  p_store_id text
)
returns text
language plpgsql
security definer
set search_path = ''
as $function$
declare
  supplier_label text;
  destination_name text;
  saved_batch_id text;
  normalized_barcode text := nullif(btrim(p_barcode), '');
begin
  if auth.uid() is null then
    raise exception 'AUTHENTICATION_REQUIRED';
  end if;
  if nullif(btrim(p_product_name), '') is null
     or nullif(btrim(p_production_date), '') is null
     or nullif(btrim(p_expiry_date), '') is null
     or p_quantity is null
     or p_quantity < 1 then
    raise exception 'INVALID_PRODUCT_BATCH';
  end if;
  if length(normalized_barcode) > 128 then
    raise exception 'INVALID_BARCODE';
  end if;
  if nullif(btrim(p_batch_id), '') is null then
    raise exception 'INVALID_BATCH_ID';
  end if;
  if btrim(p_production_date)::date > btrim(p_expiry_date)::date then
    raise exception 'PRODUCTION_AFTER_EXPIRY';
  end if;

  select coalesce(nullif(btrim(p.supplier_name), ''), p.full_name)
  into supplier_label
  from public.profiles p
  where p.id = auth.uid()
    and p.role = 'supplier';
  if supplier_label is null then
    raise exception 'SUPPLIER_REQUIRED';
  end if;

  select s.store_name
  into destination_name
  from public.supplier_stores l
  join public.stores s on s.store_id = l.store_id
  where l.supplier_id = auth.uid()
    and l.store_id = p_store_id
    and l.status = 'active';
  if destination_name is null then
    raise exception 'STORE_NOT_CONNECTED';
  end if;

  if normalized_barcode is not null then
    insert into public.product_batches (
      batch_id,
      product_name,
      production_date,
      expiry_date,
      quantity,
      supplier_id,
      supplier_name,
      store_id,
      store_name,
      barcode
    )
    values (
      p_batch_id,
      btrim(p_product_name),
      btrim(p_production_date),
      btrim(p_expiry_date),
      p_quantity,
      auth.uid(),
      supplier_label,
      p_store_id,
      destination_name,
      normalized_barcode
    )
    on conflict (supplier_id, store_id, barcode, expiry_date)
      where barcode is not null and btrim(barcode) <> ''
    do update set
      quantity = public.product_batches.quantity + excluded.quantity,
      updated_at = now()
    returning batch_id into saved_batch_id;
  else
    insert into public.product_batches (
      batch_id,
      product_name,
      production_date,
      expiry_date,
      quantity,
      supplier_id,
      supplier_name,
      store_id,
      store_name,
      barcode
    )
    values (
      p_batch_id,
      btrim(p_product_name),
      btrim(p_production_date),
      btrim(p_expiry_date),
      p_quantity,
      auth.uid(),
      supplier_label,
      p_store_id,
      destination_name,
      null
    )
    on conflict (
      supplier_id,
      store_id,
      (lower(btrim(product_name))),
      production_date,
      expiry_date
    )
      where barcode is null or btrim(barcode) = ''
    do update set
      quantity = public.product_batches.quantity + excluded.quantity,
      updated_at = now()
    returning batch_id into saved_batch_id;
  end if;

  return saved_batch_id;
end;
$function$;

create or replace function public.consume_store_cart(p_items jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  item record;
  barcode_value text;
  quantity_text text;
begin
  if auth.uid() is null or not exists (
    select 1 from public.stores s where s.owner_id = auth.uid()
  ) then
    raise exception 'STORE_REQUIRED';
  end if;
  if p_items is null or pg_catalog.jsonb_typeof(p_items) <> 'array' then
    raise exception 'INVALID_CASHIER_CART';
  end if;
  if pg_catalog.jsonb_array_length(p_items) = 0 then
    raise exception 'INVALID_CASHIER_CART';
  end if;

  for item in
    select entry.value
    from pg_catalog.jsonb_array_elements(p_items) as entry(value)
  loop
    if pg_catalog.jsonb_typeof(item.value) <> 'object' then
      raise exception 'INVALID_CASHIER_CART';
    end if;
    barcode_value := nullif(btrim(item.value ->> 'barcode'), '');
    quantity_text := item.value ->> 'quantity';
    if barcode_value is null
       or quantity_text is null
       or quantity_text !~ '^[1-9][0-9]{0,5}$' then
      raise exception 'INVALID_CASHIER_CART';
    end if;
  end loop;

  for item in
    select btrim(entry.value ->> 'barcode') as barcode,
           sum((entry.value ->> 'quantity')::bigint) as requested_quantity
    from pg_catalog.jsonb_array_elements(p_items) as entry(value)
    group by btrim(entry.value ->> 'barcode')
    order by btrim(entry.value ->> 'barcode')
  loop
    if item.requested_quantity > 2147483647 then
      raise exception 'INVALID_CASHIER_CART';
    end if;
    perform 1
    from public.consume_store_stock_by_barcode(
      item.barcode,
      item.requested_quantity::integer
    );
  end loop;
end;
$function$;

grant execute on function public.consume_store_cart(jsonb) to authenticated;
