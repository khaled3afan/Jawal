
alter table public.email_outbox
  add column if not exists next_attempt_at timestamptz,
  add column if not exists last_attempt_at timestamptz;

create or replace function private.retry_failed_transactional_emails()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row record;
  v_token text;
  v_delay integer;
  v_request_id bigint;
  v_count integer := 0;
begin
  select decrypted_secret into v_token
  from vault.decrypted_secrets
  where name = 'jawal_edge_service_role_jwt';

  if v_token is null then
    raise exception 'Missing Vault secret jawal_edge_service_role_jwt';
  end if;

  update public.email_outbox
     set status = 'failed',
         last_error = coalesce(last_error, 'Maximum attempts reached; stale send was stopped'),
         next_attempt_at = null
   where status = 'sending'
     and attempts >= 5
     and coalesce(last_attempt_at, created_at) < now() - interval '10 minutes';

  for v_row in
    select id, attempts, status
      from public.email_outbox
     where attempts < 5
       and (
         (status = 'failed' and (next_attempt_at is null or next_attempt_at <= now()))
         or
         (status = 'pending' and (
           (next_attempt_at is not null and next_attempt_at <= now())
           or (next_attempt_at is null and created_at <= now() - interval '5 minutes')
         ))
         or
         (status = 'sending' and coalesce(last_attempt_at, created_at) <= now() - interval '10 minutes')
       )
     order by created_at
     limit 20
     for update skip locked
  loop
    v_delay := least(16, greatest(2, (power(2::numeric, v_row.attempts))::integer));

    update public.email_outbox
       set status = 'pending',
           next_attempt_at = now() + make_interval(mins => v_delay)
     where id = v_row.id;

    begin
      v_request_id := net.http_post(
        url := 'https://xcgyliicitfyersrkgza.supabase.co/functions/v1/send-transactional-email',
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'Authorization', 'Bearer ' || v_token
        ),
        body := jsonb_build_object(
          'type', 'INSERT',
          'schema', 'public',
          'table', 'email_outbox',
          'record', jsonb_build_object('id', v_row.id)
        ),
        timeout_milliseconds := 5000
      );
      v_count := v_count + 1;
    exception when others then
      update public.email_outbox
         set status = 'failed',
             next_attempt_at = now() + make_interval(mins => v_delay),
             last_error = left('Retry scheduling failed: ' || sqlerrm, 1000)
       where id = v_row.id;
    end;
  end loop;

  return v_count;
end;
$$;

revoke all on function private.retry_failed_transactional_emails() from public, anon, authenticated;
grant execute on function private.retry_failed_transactional_emails() to postgres;

select cron.schedule(
  'jawal-transactional-email-retry',
  '* * * * *',
  'select private.retry_failed_transactional_emails();'
);

select cron.alter_job(
  job_id := (select jobid from cron.job where jobname = 'jawal-transactional-email-retry'),
  active := false
);
