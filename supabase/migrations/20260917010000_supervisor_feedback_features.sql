-- Smart Pantry supervisor-feedback data support.
-- Keeps the legacy date columns for existing functions while preserving exact
-- purchase/expiry timestamps for the Flutter client.

alter table public.pantry_items
  add column if not exists purchased_at timestamptz,
  add column if not exists expires_at timestamptz;

update public.pantry_items
set purchased_at = purchase_date::timestamp at time zone 'UTC'
where purchased_at is null
  and purchase_date is not null;

update public.pantry_items
set expires_at = (expiry_date::timestamp + interval '23 hours 59 minutes 59 seconds') at time zone 'UTC'
where expires_at is null
  and expiry_date is not null;

create index if not exists pantry_items_user_purchased_at_idx
  on public.pantry_items (user_id, purchased_at desc);
create index if not exists pantry_items_user_expires_at_idx
  on public.pantry_items (user_id, expires_at);

create table if not exists public.recipe_user_actions (
  user_id uuid not null references auth.users(id) on delete cascade,
  recipe_id uuid not null references public.recipes(id) on delete cascade,
  is_liked boolean not null default false,
  is_saved boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, recipe_id)
);

alter table public.recipe_user_actions enable row level security;

revoke all on table public.recipe_user_actions from anon, authenticated;
grant select, insert, update, delete on table public.recipe_user_actions to authenticated;

create policy "Users can view their own recipe actions"
on public.recipe_user_actions for select
to authenticated
using ((select auth.uid()) = user_id);

create policy "Users can create their own recipe actions"
on public.recipe_user_actions for insert
to authenticated
with check ((select auth.uid()) = user_id);

create policy "Users can update their own recipe actions"
on public.recipe_user_actions for update
to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create policy "Users can delete their own recipe actions"
on public.recipe_user_actions for delete
to authenticated
using ((select auth.uid()) = user_id);

create index if not exists recipe_user_actions_user_liked_idx
  on public.recipe_user_actions (user_id, is_liked)
  where is_liked = true;
create index if not exists recipe_user_actions_user_saved_idx
  on public.recipe_user_actions (user_id, is_saved)
  where is_saved = true;
