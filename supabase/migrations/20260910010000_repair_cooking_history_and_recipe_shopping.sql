-- Repair the current Smart Pantry shopping/cooking schema.
-- This migration is intentionally additive so it can repair projects created
-- from older ERD/schema versions without deleting user data.

create table if not exists public.shopping_lists (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null default 'My Shopping List',
  status text not null default 'active',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.shopping_lists
  add column if not exists user_id uuid references auth.users(id) on delete cascade,
  add column if not exists name text not null default 'My Shopping List',
  add column if not exists status text not null default 'active',
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

create table if not exists public.shopping_list_items (
  id uuid primary key default gen_random_uuid(),
  shopping_list_id uuid not null references public.shopping_lists(id) on delete cascade,
  ingredient_id uuid references public.ingredients(id) on delete set null,
  item_name text not null,
  quantity numeric not null default 1,
  unit text not null default 'piece',
  recipe_id uuid references public.recipes(id) on delete set null,
  source text not null default 'manual',
  is_purchased boolean not null default false,
  purchased_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.shopping_list_items
  add column if not exists shopping_list_id uuid references public.shopping_lists(id) on delete cascade,
  add column if not exists ingredient_id uuid references public.ingredients(id) on delete set null,
  add column if not exists item_name text,
  add column if not exists quantity numeric not null default 1,
  add column if not exists unit text not null default 'piece',
  add column if not exists recipe_id uuid references public.recipes(id) on delete set null,
  add column if not exists source text not null default 'manual',
  add column if not exists is_purchased boolean not null default false,
  add column if not exists purchased_at timestamptz,
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

alter table public.shopping_list_items
  alter column ingredient_id drop not null;

create index if not exists shopping_lists_user_status_idx
  on public.shopping_lists (user_id, status);
create index if not exists shopping_list_items_list_idx
  on public.shopping_list_items (shopping_list_id);
create index if not exists shopping_list_items_recipe_idx
  on public.shopping_list_items (recipe_id);
create index if not exists shopping_list_items_ingredient_idx
  on public.shopping_list_items (ingredient_id);

create table if not exists public.cooking_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  recipe_id uuid not null references public.recipes(id) on delete cascade,
  selected_servings numeric not null default 1,
  status text not null default 'confirmed',
  confirmed_at timestamptz not null default now(),
  deduction_applied boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.cooking_history
  add column if not exists user_id uuid references auth.users(id) on delete cascade,
  add column if not exists recipe_id uuid references public.recipes(id) on delete cascade,
  add column if not exists selected_servings numeric not null default 1,
  add column if not exists status text not null default 'confirmed',
  add column if not exists confirmed_at timestamptz not null default now(),
  add column if not exists deduction_applied boolean not null default false,
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

create index if not exists cooking_history_user_confirmed_idx
  on public.cooking_history (user_id, confirmed_at desc);

alter table public.shopping_lists enable row level security;
alter table public.shopping_list_items enable row level security;
alter table public.cooking_history enable row level security;

drop policy if exists "shopping_lists_select_own" on public.shopping_lists;
create policy "shopping_lists_select_own"
  on public.shopping_lists for select
  to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "shopping_lists_insert_own" on public.shopping_lists;
create policy "shopping_lists_insert_own"
  on public.shopping_lists for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "shopping_lists_update_own" on public.shopping_lists;
create policy "shopping_lists_update_own"
  on public.shopping_lists for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "shopping_lists_delete_own" on public.shopping_lists;
create policy "shopping_lists_delete_own"
  on public.shopping_lists for delete
  to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "shopping_list_items_select_own" on public.shopping_list_items;
create policy "shopping_list_items_select_own"
  on public.shopping_list_items for select
  to authenticated
  using (
    exists (
      select 1
      from public.shopping_lists sl
      where sl.id = shopping_list_id
        and sl.user_id = (select auth.uid())
    )
  );

drop policy if exists "shopping_list_items_insert_own" on public.shopping_list_items;
create policy "shopping_list_items_insert_own"
  on public.shopping_list_items for insert
  to authenticated
  with check (
    exists (
      select 1
      from public.shopping_lists sl
      where sl.id = shopping_list_id
        and sl.user_id = (select auth.uid())
    )
  );

drop policy if exists "shopping_list_items_update_own" on public.shopping_list_items;
create policy "shopping_list_items_update_own"
  on public.shopping_list_items for update
  to authenticated
  using (
    exists (
      select 1
      from public.shopping_lists sl
      where sl.id = shopping_list_id
        and sl.user_id = (select auth.uid())
    )
  )
  with check (
    exists (
      select 1
      from public.shopping_lists sl
      where sl.id = shopping_list_id
        and sl.user_id = (select auth.uid())
    )
  );

drop policy if exists "shopping_list_items_delete_own" on public.shopping_list_items;
create policy "shopping_list_items_delete_own"
  on public.shopping_list_items for delete
  to authenticated
  using (
    exists (
      select 1
      from public.shopping_lists sl
      where sl.id = shopping_list_id
        and sl.user_id = (select auth.uid())
    )
  );

drop policy if exists "cooking_history_select_own" on public.cooking_history;
create policy "cooking_history_select_own"
  on public.cooking_history for select
  to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "cooking_history_insert_own" on public.cooking_history;
create policy "cooking_history_insert_own"
  on public.cooking_history for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

grant select, insert, update, delete
  on public.shopping_lists, public.shopping_list_items
  to authenticated;
grant select, insert on public.cooking_history to authenticated;

create or replace function public.confirm_cooking(
  p_recipe_id uuid,
  p_servings numeric
) returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_history_id uuid;
  v_list_id uuid;
  v_base_servings numeric;
  v_factor numeric;
  v_required numeric;
  v_remaining numeric;
  v_deducted numeric;
  v_existing_item_id uuid;
  v_ingredient record;
  v_stock record;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;
  if p_servings is null or p_servings <= 0 then
    raise exception 'Serving size must be greater than zero';
  end if;

  select base_servings
    into v_base_servings
  from public.recipes
  where id = p_recipe_id
    and is_active = true;

  if v_base_servings is null or v_base_servings <= 0 then
    raise exception 'Recipe not found or serving information is invalid';
  end if;

  v_factor := p_servings / v_base_servings;

  insert into public.cooking_history (
    user_id,
    recipe_id,
    selected_servings,
    status,
    confirmed_at,
    deduction_applied,
    updated_at
  ) values (
    v_user_id,
    p_recipe_id,
    p_servings,
    'confirmed',
    now(),
    true,
    now()
  )
  returning id into v_history_id;

  select id
    into v_list_id
  from public.shopping_lists
  where user_id = v_user_id
    and status = 'active'
  order by created_at desc
  limit 1;

  if v_list_id is null then
    insert into public.shopping_lists (user_id, name, status)
    values (v_user_id, 'My Shopping List', 'active')
    returning id into v_list_id;
  end if;

  for v_ingredient in
    select
      ri.ingredient_id,
      coalesce(ri.quantity, 0) as quantity,
      coalesce(ri.unit, '') as unit,
      i.name
    from public.recipe_ingredients ri
    join public.ingredients i on i.id = ri.ingredient_id
    where ri.recipe_id = p_recipe_id
      and coalesce(ri.is_optional, false) = false
  loop
    v_required := v_ingredient.quantity * v_factor;
    v_remaining := v_required;

    for v_stock in
      select id, quantity
      from public.pantry_items
      where user_id = v_user_id
        and ingredient_id = v_ingredient.ingredient_id
        and lower(coalesce(unit, '')) = lower(v_ingredient.unit)
        and quantity > 0
      order by expiry_date asc nulls last, created_at asc
      for update
    loop
      exit when v_remaining <= 0;

      v_deducted := least(v_stock.quantity, v_remaining);

      update public.pantry_items
      set quantity = greatest(quantity - v_deducted, 0),
          updated_at = now()
      where id = v_stock.id
        and user_id = v_user_id;

      v_remaining := v_remaining - v_deducted;
    end loop;

    if v_remaining > 0 then
      v_existing_item_id := null;

      select id
        into v_existing_item_id
      from public.shopping_list_items
      where shopping_list_id = v_list_id
        and recipe_id = p_recipe_id
        and ingredient_id = v_ingredient.ingredient_id
        and source = 'recipe'
        and is_purchased = false
      order by created_at
      limit 1
      for update;

      if v_existing_item_id is null then
        insert into public.shopping_list_items (
          shopping_list_id,
          ingredient_id,
          item_name,
          quantity,
          unit,
          recipe_id,
          source,
          is_purchased
        ) values (
          v_list_id,
          v_ingredient.ingredient_id,
          v_ingredient.name,
          v_remaining,
          v_ingredient.unit,
          p_recipe_id,
          'recipe',
          false
        );
      else
        update public.shopping_list_items
        set quantity = quantity + v_remaining,
            unit = v_ingredient.unit,
            item_name = v_ingredient.name,
            updated_at = now()
        where id = v_existing_item_id;
      end if;
    end if;
  end loop;

  return v_history_id;
end;
$$;

revoke all on function public.confirm_cooking(uuid, numeric) from public, anon;
grant execute on function public.confirm_cooking(uuid, numeric) to authenticated;

create or replace function public.generate_recipe_shopping_list(
  p_recipe_id uuid,
  p_servings numeric
) returns integer
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_list_id uuid;
  v_base_servings numeric;
  v_factor numeric;
  v_required numeric;
  v_available numeric;
  v_missing numeric;
  v_count integer := 0;
  v_existing_id uuid;
  v_ingredient record;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;
  if p_servings is null or p_servings <= 0 then
    raise exception 'Serving size must be greater than zero';
  end if;

  select base_servings
    into v_base_servings
  from public.recipes
  where id = p_recipe_id
    and is_active = true;

  if v_base_servings is null or v_base_servings <= 0 then
    raise exception 'Recipe not found or serving information is invalid';
  end if;

  v_factor := p_servings / v_base_servings;

  select id
    into v_list_id
  from public.shopping_lists
  where user_id = v_user_id
    and status = 'active'
  order by created_at desc
  limit 1;

  if v_list_id is null then
    insert into public.shopping_lists (user_id, name, status)
    values (v_user_id, 'My Shopping List', 'active')
    returning id into v_list_id;
  end if;

  for v_ingredient in
    select
      ri.ingredient_id,
      coalesce(ri.quantity, 0) as quantity,
      coalesce(ri.unit, '') as unit,
      i.name
    from public.recipe_ingredients ri
    join public.ingredients i on i.id = ri.ingredient_id
    where ri.recipe_id = p_recipe_id
      and coalesce(ri.is_optional, false) = false
  loop
    v_required := v_ingredient.quantity * v_factor;

    select coalesce(sum(quantity), 0)
      into v_available
    from public.pantry_items
    where user_id = v_user_id
      and ingredient_id = v_ingredient.ingredient_id
      and lower(coalesce(unit, '')) = lower(v_ingredient.unit)
      and quantity > 0;

    v_missing := greatest(v_required - v_available, 0);
    v_existing_id := null;

    select id
      into v_existing_id
    from public.shopping_list_items
    where shopping_list_id = v_list_id
      and recipe_id = p_recipe_id
      and ingredient_id = v_ingredient.ingredient_id
      and source = 'recipe'
      and is_purchased = false
    order by created_at
    limit 1
    for update;

    if v_missing > 0 then
      if v_existing_id is null then
        insert into public.shopping_list_items (
          shopping_list_id,
          ingredient_id,
          item_name,
          quantity,
          unit,
          recipe_id,
          source,
          is_purchased
        ) values (
          v_list_id,
          v_ingredient.ingredient_id,
          v_ingredient.name,
          v_missing,
          v_ingredient.unit,
          p_recipe_id,
          'recipe',
          false
        );
      else
        update public.shopping_list_items
        set quantity = v_missing,
            unit = v_ingredient.unit,
            item_name = v_ingredient.name,
            updated_at = now()
        where id = v_existing_id;
      end if;
      v_count := v_count + 1;
    elsif v_existing_id is not null then
      delete from public.shopping_list_items
      where id = v_existing_id;
    end if;
  end loop;

  return v_count;
end;
$$;

revoke all on function public.generate_recipe_shopping_list(uuid, numeric)
  from public, anon;
grant execute on function public.generate_recipe_shopping_list(uuid, numeric)
  to authenticated;
