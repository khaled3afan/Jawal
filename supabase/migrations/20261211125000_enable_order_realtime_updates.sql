-- Publish order changes so buyers and merchants receive live dashboard updates.
-- Row-level security on public.orders limits visible changes to authenticated participants.
alter publication supabase_realtime add table public.orders;
