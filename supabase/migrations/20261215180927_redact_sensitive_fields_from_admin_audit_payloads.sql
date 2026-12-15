create or replace function private.capture_admin_audit_log()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old jsonb;
  v_new jsonb;
  v_entity_id text;
  v_redacted text[] := array[
    'customer_name','customer_phone','customer_note','merchant_note',
    'comment','details','note','admin_note','moderation_note',
    'email','phone','contact_phone','whatsapp','transaction_reference',
    'wallet_number_snapshot','wallet_name_snapshot','whatsapp_number_snapshot',
    'instructions_snapshot','address','location','opening_hours',
    'preferred_latitude','preferred_longitude','logo_url','image_url'
  ];
begin
  if auth.uid() is null or not private.is_admin() then
    if tg_op = 'DELETE' then return old; else return new; end if;
  end if;

  if tg_op in ('UPDATE','DELETE') then v_old := to_jsonb(old) - v_redacted; end if;
  if tg_op in ('INSERT','UPDATE') then v_new := to_jsonb(new) - v_redacted; end if;
  v_entity_id := coalesce(v_new->>'id',v_old->>'id',v_new->>'user_id',v_old->>'user_id',
                          v_new->>'product_id',v_old->>'product_id');

  insert into public.admin_audit_logs(actor_id,action,entity_table,entity_id,old_data,new_data)
  values(auth.uid(),tg_op,tg_table_name,v_entity_id,v_old,v_new);

  if tg_op = 'DELETE' then return old; else return new; end if;
end;
$$;
revoke all on function private.capture_admin_audit_log() from public, anon, authenticated;
