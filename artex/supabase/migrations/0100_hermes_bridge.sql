-- ============================================================
-- ARTEX-Hermes bridge — جداول الحالة المركزية وتسليم المهام
-- تُنفَّذ في مشروع Supabase الموجود (artex-mobile) بعد migrations ريمو.
-- نفس عقد ريمو: دوال SECURITY DEFINER متاحة لـ service_role فقط،
-- استلام ذري FOR UPDATE SKIP LOCKED، ومهلة lease ترجّع المهمة للطابور
-- لو الجهاز وقف في النص (سيناريو توقف Codespaces).
-- لا يوجد أي وصول من متصفح.
-- ============================================================

create table if not exists public.hb_state (
  key text primary key,
  value jsonb not null,
  updated_at timestamptz not null default now()
);

create table if not exists public.hb_tasks (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  payload jsonb not null default '{}'::jsonb,
  status text not null default 'pending'
    check (status in ('pending','claimed','done','failed')),
  claimed_by text,
  lease_expires_at timestamptz,
  attempts int not null default 0,
  max_attempts int not null default 3,
  result jsonb,
  checkpoint jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.hb_checkpoints (
  id bigint generated always as identity primary key,
  host text not null,
  session_id text,
  note text,
  created_at timestamptz not null default now()
);

alter table public.hb_state enable row level security;
alter table public.hb_tasks enable row level security;
alter table public.hb_checkpoints enable row level security;

-- لا سياسات لأي دور عام: anon و authenticated لا يرون شيئًا.
-- service_role يتخطى RLS (BYPASSRLS) فيصل وحده عبر PostgREST.
revoke all on public.hb_state from anon, authenticated;
revoke all on public.hb_tasks from anon, authenticated;
revoke all on public.hb_checkpoints from anon, authenticated;

-- استلام مهمة واحدة ذريًا: pending، أو claimed انتهت مهلتها (جهاز مات)
-- ولسه عندها محاولات. نمط claim_task بتاع ريمو.
create or replace function public.hb_claim_task(p_agent_id text, p_lease_seconds int default 300)
returns setof public.hb_tasks
language plpgsql
security definer
set search_path = public
as $$
declare
  v_task public.hb_tasks;
begin
  select t.* into v_task
    from public.hb_tasks t
   where (t.status = 'pending'
          or (t.status = 'claimed'
              and t.lease_expires_at < now()
              and t.attempts < t.max_attempts))
   order by t.created_at
   for update skip locked
   limit 1;

  if v_task.id is null then
    return;
  end if;

  update public.hb_tasks t
     set status = 'claimed',
         claimed_by = p_agent_id,
         lease_expires_at = now() + make_interval(secs => p_lease_seconds),
         attempts = t.attempts + 1,
         updated_at = now()
   where t.id = v_task.id
  returning * into v_task;

  return next v_task;
end;
$$;

create or replace function public.hb_complete_task(p_task_id uuid, p_status text, p_result jsonb default null, p_checkpoint jsonb default null)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_status not in ('done','failed') then
    raise exception 'invalid status %', p_status;
  end if;
  update public.hb_tasks
     set status = p_status,
         result = coalesce(p_result, result),
         checkpoint = coalesce(p_checkpoint, checkpoint),
         lease_expires_at = null,
         updated_at = now()
   where id = p_task_id and status = 'claimed';
end;
$$;

revoke all on function public.hb_claim_task(text, int) from public, anon, authenticated;
revoke all on function public.hb_complete_task(uuid, text, jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.hb_claim_task(text, int) to service_role;
grant execute on function public.hb_complete_task(uuid, text, jsonb, jsonb) to service_role;
