insert into public.mobile_operators (name,slug,is_active,is_demo)
values
  ('سيريتل','syriatel',true,false),
  ('MTN سوريا','mtn-syria',true,false)
on conflict (slug) do update
set name=excluded.name, is_active=true, is_demo=false, updated_at=now();