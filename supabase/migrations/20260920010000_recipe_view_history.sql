-- Recent recipe-view history for the Me screen.
-- The client only exposes 7, 14, or 30 days and prunes older rows.

create table if not exists public.recipe_view_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  recipe_id uuid not null references public.recipes(id) on delete cascade,
  viewed_at timestamptz not null default now(),
  unique (user_id, recipe_id)
);

alter table public.recipe_view_history enable row level security;

revoke all on table public.recipe_view_history from anon, authenticated;
grant select, insert, update, delete on table public.recipe_view_history to authenticated;

drop policy if exists "Users can view their own recipe history"
  on public.recipe_view_history;
drop policy if exists "Users can create their own recipe history"
  on public.recipe_view_history;
drop policy if exists "Users can update their own recipe history"
  on public.recipe_view_history;
drop policy if exists "Users can delete their own recipe history"
  on public.recipe_view_history;

create policy "Users can view their own recipe history"
on public.recipe_view_history for select
to authenticated
using ((select auth.uid()) = user_id);

create policy "Users can create their own recipe history"
on public.recipe_view_history for insert
to authenticated
with check ((select auth.uid()) = user_id);

create policy "Users can update their own recipe history"
on public.recipe_view_history for update
to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create policy "Users can delete their own recipe history"
on public.recipe_view_history for delete
to authenticated
using ((select auth.uid()) = user_id);

create index if not exists recipe_view_history_user_viewed_idx
  on public.recipe_view_history (user_id, viewed_at desc);
