-- ============================================================
-- ARTEX-Hermes bridge — جداول الحالة المركزية وتسليم المهام
-- تُنفَّذ في مشروع Supabase الموجود (artex-mobile) بعد migrations ريمو.
-- النمط مأخوذ من migrations ريمو: الجداول مقفولة بـRLS، والوصول عبر
-- service_role فقط (يتخطى RLS). لا يوجد أي وصول من متصفح.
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

-- استلام مهمة واحدة ذريًا (FOR UPDATE SKIP LOCKED) — نمط claim_task بتاع ريمو
create or replace function public.hb_claim_task(agent_id text)
returns public.hb_tasks
language plpgsql
security definer
set search_path = public
as $$
declare
  t public.hb_tasks;
begin
  update public.hb_tasks
     set status = 'claimed', claimed_by = agent_id, updated_at = now()
   where id = (
     select id from public.hb_tasks
      where status = 'pending'
      order by created_at
      for update skip locked
      limit 1
   )
  returning * into t;
  return t;
end;
$$;

create or replace function public.hb_complete_task(task_id uuid, new_status text, new_result jsonb default null, new_checkpoint jsonb default null)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if new_status not in ('done','failed') then
    raise exception 'invalid status %', new_status;
  end if;
  update public.hb_tasks
     set status = new_status,
         result = coalesce(new_result, result),
         checkpoint = coalesce(new_checkpoint, checkpoint),
         updated_at = now()
   where id = task_id and status = 'claimed';
end;
$$;

revoke all on function public.hb_claim_task(text) from public, anon, authenticated;
revoke all on function public.hb_complete_task(uuid, text, jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.hb_claim_task(text) to service_role;
grant execute on function public.hb_complete_task(uuid, text, jsonb, jsonb) to service_role;
