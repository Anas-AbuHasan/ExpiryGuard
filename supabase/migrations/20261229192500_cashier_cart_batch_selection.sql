create or replace function public.consume_store_cart(p_items jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  item record;
  barcode_value text;
  batch_id_value text;
  quantity_text text;
  target_quantity integer;
begin
  if auth.uid() is null or not exists (
    select 1 from public.stores s where s.owner_id = auth.uid()
  ) then
    raise exception 'STORE_REQUIRED';
  end if;
  if p_items is null or pg_catalog.jsonb_typeof(p_items) <> 'array'
     or pg_catalog.jsonb_array_length(p_items) = 0 then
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
    batch_id_value := nullif(btrim(item.value ->> 'batch_id'), '');
    quantity_text := item.value ->> 'quantity';
    if (barcode_value is null and batch_id_value is null)
       or (barcode_value is not null and batch_id_value is not null)
       or quantity_text is null
       or quantity_text !~ '^[1-9][0-9]{0,5}$' then
      raise exception 'INVALID_CASHIER_CART';
    end if;
  end loop;

  for item in
    select btrim(entry.value ->> 'barcode') as barcode,
           sum((entry.value ->> 'quantity')::bigint) as requested_quantity
    from pg_catalog.jsonb_array_elements(p_items) as entry(value)
    where nullif(btrim(entry.value ->> 'barcode'), '') is not null
    group by btrim(entry.value ->> 'barcode')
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

  for item in
    select btrim(entry.value ->> 'batch_id') as batch_id,
           sum((entry.value ->> 'quantity')::bigint) as requested_quantity
    from pg_catalog.jsonb_array_elements(p_items) as entry(value)
    where nullif(btrim(entry.value ->> 'batch_id'), '') is not null
    group by btrim(entry.value ->> 'batch_id')
  loop
    if item.requested_quantity > 2147483647 then
      raise exception 'INVALID_CASHIER_CART';
    end if;

    select p.quantity
    into target_quantity
    from public.product_batches p
    where p.batch_id = item.batch_id
      and p.store_id = auth.uid()::text
      and p.expiry_date::date >= current_date
    for update;

    if target_quantity is null then
      raise exception 'BARCODE_NOT_FOUND';
    end if;
    if item.requested_quantity > target_quantity then
      raise exception 'INSUFFICIENT_STOCK';
    end if;

    update public.product_batches p
    set quantity = p.quantity - item.requested_quantity,
        updated_at = now()
    where p.batch_id = item.batch_id
      and p.store_id = auth.uid()::text;
  end loop;
end;
$function$;
