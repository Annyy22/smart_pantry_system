-- Align recipe cooking/shopping RPCs with the current shopping_lists +
-- shopping_list_items schema used by the Flutter application.

-- Manual shopping items are valid even when they do not match the ingredient
-- catalogue. Keep ingredient_id optional for that workflow.
alter table if exists public.shopping_list_items
  alter column ingredient_id drop not null;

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
  v_ingredient record;
  v_stock record;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;
  if p_servings is null or p_servings <= 0 then
    raise exception 'Serving size must be greater than zero';
  end if;

  select base_servings into v_base_servings
  from public.recipes
  where id = p_recipe_id and is_active = true;

  if v_base_servings is null or v_base_servings <= 0 then
    raise exception 'Recipe not found or serving information is invalid';
  end if;

  v_factor := p_servings / v_base_servings;

  insert into public.cooking_history (
    user_id, recipe_id, selected_servings, status,
    confirmed_at, deduction_applied, updated_at
  ) values (
    v_user_id, p_recipe_id, p_servings, 'confirmed',
    now(), true, now()
  ) returning id into v_history_id;

  select id into v_list_id
  from public.shopping_lists
  where user_id = v_user_id and status = 'active'
  order by created_at desc
  limit 1;

  if v_list_id is null then
    insert into public.shopping_lists (user_id, name, status)
    values (v_user_id, 'My Shopping List', 'active')
    returning id into v_list_id;
  end if;

  for v_ingredient in
    select ri.ingredient_id, ri.quantity, ri.unit, i.name
    from public.recipe_ingredients ri
    join public.ingredients i on i.id = ri.ingredient_id
    where ri.recipe_id = p_recipe_id
      and coalesce(ri.is_optional, false) = false
  loop
    v_required := coalesce(v_ingredient.quantity, 0) * v_factor;
    v_remaining := v_required;

    for v_stock in
      select id, quantity
      from public.pantry_items
      where user_id = v_user_id
        and ingredient_id = v_ingredient.ingredient_id
        and lower(coalesce(unit, '')) = lower(coalesce(v_ingredient.unit, ''))
        and quantity > 0
      order by expiry_date asc nulls last, created_at asc
      for update
    loop
      exit when v_remaining <= 0;
      v_deducted := least(v_stock.quantity, v_remaining);

      update public.pantry_items
      set quantity = greatest(quantity - v_deducted, 0),
          updated_at = now()
      where id = v_stock.id and user_id = v_user_id;

      insert into public.cooking_activity_items (
        cooking_activity_id, ingredient_id, required_quantity,
        deducted_quantity, unit
      ) values (
        v_history_id, v_ingredient.ingredient_id, v_required,
        v_deducted, v_ingredient.unit
      );

      v_remaining := v_remaining - v_deducted;
    end loop;

    if v_remaining > 0 then
      insert into public.shopping_list_items (
        shopping_list_id, ingredient_id, item_name, quantity, unit,
        recipe_id, source, is_purchased
      ) values (
        v_list_id, v_ingredient.ingredient_id, v_ingredient.name,
        v_remaining, v_ingredient.unit, p_recipe_id, 'recipe', false
      );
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

  select base_servings into v_base_servings
  from public.recipes
  where id = p_recipe_id and is_active = true;

  if v_base_servings is null or v_base_servings <= 0 then
    raise exception 'Recipe not found or serving information is invalid';
  end if;
  v_factor := p_servings / v_base_servings;

  select id into v_list_id
  from public.shopping_lists
  where user_id = v_user_id and status = 'active'
  order by created_at desc
  limit 1;

  if v_list_id is null then
    insert into public.shopping_lists (user_id, name, status)
    values (v_user_id, 'My Shopping List', 'active')
    returning id into v_list_id;
  end if;

  for v_ingredient in
    select ri.ingredient_id, ri.quantity, ri.unit, i.name
    from public.recipe_ingredients ri
    join public.ingredients i on i.id = ri.ingredient_id
    where ri.recipe_id = p_recipe_id
      and coalesce(ri.is_optional, false) = false
  loop
    v_required := coalesce(v_ingredient.quantity, 0) * v_factor;

    select coalesce(sum(quantity), 0) into v_available
    from public.pantry_items
    where user_id = v_user_id
      and ingredient_id = v_ingredient.ingredient_id
      and lower(coalesce(unit, '')) = lower(coalesce(v_ingredient.unit, ''))
      and quantity > 0;

    v_missing := greatest(v_required - v_available, 0);

    select id into v_existing_id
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
          shopping_list_id, ingredient_id, item_name, quantity, unit,
          recipe_id, source, is_purchased
        ) values (
          v_list_id, v_ingredient.ingredient_id, v_ingredient.name,
          v_missing, v_ingredient.unit, p_recipe_id, 'recipe', false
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
      delete from public.shopping_list_items where id = v_existing_id;
    end if;

    v_existing_id := null;
  end loop;

  return v_count;
end;
$$;

revoke all on function public.generate_recipe_shopping_list(uuid, numeric)
  from public, anon;
grant execute on function public.generate_recipe_shopping_list(uuid, numeric)
  to authenticated;
