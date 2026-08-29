-- Smart Pantry Flutter Data API access.
-- RLS ownership policies already exist; these grants expose only the operations
-- that each authenticated client needs. The internal reset-code table remains private.
grant usage on schema public to authenticated;

grant select, insert, update, delete on table
  public.profiles,
  public.pantries,
  public.pantry_items,
  public.shopping_list,
  public.cooking_history,
  public.cooking_activity_items,
  public.user_allergies,
  public.health_goals,
  public.ingredient_recognitions,
  public.recognition_results,
  public.health_connections,
  public.health_records,
  public.weather_data,
  public.recommendations,
  public.notifications
to authenticated;

grant select on table
  public.ingredient_categories,
  public.ingredients,
  public.recipes,
  public.recipe_ingredients,
  public.pantry_items_with_status
to authenticated;

-- Ensure the status view evaluates queries with the caller's RLS privileges.
alter view public.pantry_items_with_status set (security_invoker = true);

alter table public.notifications
  add column if not exists notification_date date not null default current_date;

create unique index if not exists notifications_daily_item_type_uidx
  on public.notifications (user_id, pantry_item_id, type, notification_date);

create index if not exists pantry_items_user_expiry_idx
  on public.pantry_items (user_id, expiry_date);
create index if not exists pantry_items_user_ingredient_idx
  on public.pantry_items (user_id, ingredient_id);

revoke all on table public.password_reset_codes from anon, authenticated;

-- Atomically records a cooked recipe, deducts earliest-expiring stock first,
-- and creates shopping items for shortages. SECURITY INVOKER keeps RLS active.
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

  if v_base_servings is null then
    raise exception 'Recipe not found';
  end if;

  v_factor := p_servings / v_base_servings;

  insert into public.cooking_history (
    user_id, recipe_id, selected_servings, status,
    confirmed_at, deduction_applied, updated_at
  ) values (
    v_user_id, p_recipe_id, p_servings, 'confirmed',
    now(), true, now()
  ) returning id into v_history_id;

  for v_ingredient in
    select ri.ingredient_id, ri.quantity, ri.unit, i.name
    from public.recipe_ingredients ri
    join public.ingredients i on i.id = ri.ingredient_id
    where ri.recipe_id = p_recipe_id and ri.is_optional = false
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
      set quantity = quantity - v_deducted, updated_at = now()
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
      insert into public.shopping_list (
        user_id, item_name, quantity, unit,
        recipe_id, ingredient_id, source
      ) values (
        v_user_id, v_ingredient.name, v_remaining, v_ingredient.unit,
        p_recipe_id, v_ingredient.ingredient_id, 'recipe'
      );
    end if;
  end loop;

  return v_history_id;
end;
$$;

revoke all on function public.confirm_cooking(uuid, numeric) from public, anon;
grant execute on function public.confirm_cooking(uuid, numeric) to authenticated;

-- Generates or updates recipe shortages without changing pantry quantities.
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

  if v_base_servings is null then
    raise exception 'Recipe not found';
  end if;
  v_factor := p_servings / v_base_servings;

  for v_ingredient in
    select ri.ingredient_id, ri.quantity, ri.unit, i.name
    from public.recipe_ingredients ri
    join public.ingredients i on i.id = ri.ingredient_id
    where ri.recipe_id = p_recipe_id and ri.is_optional = false
  loop
    v_required := v_ingredient.quantity * v_factor;
    select coalesce(sum(quantity), 0) into v_available
    from public.pantry_items
    where user_id = v_user_id
      and ingredient_id = v_ingredient.ingredient_id
      and lower(coalesce(unit, '')) = lower(v_ingredient.unit)
      and quantity > 0;
    v_missing := greatest(v_required - v_available, 0);

    select id into v_existing_id
    from public.shopping_list
    where user_id = v_user_id
      and recipe_id = p_recipe_id
      and ingredient_id = v_ingredient.ingredient_id
      and source = 'recipe'
      and is_purchased = false
    order by created_at
    limit 1
    for update;

    if v_missing > 0 then
      if v_existing_id is null then
        insert into public.shopping_list (
          user_id, item_name, quantity, unit,
          recipe_id, ingredient_id, source
        ) values (
          v_user_id, v_ingredient.name, v_missing, v_ingredient.unit,
          p_recipe_id, v_ingredient.ingredient_id, 'recipe'
        );
      else
        update public.shopping_list
        set quantity = v_missing,
            unit = v_ingredient.unit,
            updated_at = now()
        where id = v_existing_id and user_id = v_user_id;
      end if;
      v_count := v_count + 1;
    elsif v_existing_id is not null then
      delete from public.shopping_list
      where id = v_existing_id and user_id = v_user_id;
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

-- Creates one in-app notification per item/type/day for expiry and low stock.
create or replace function public.sync_expiry_notifications()
returns integer
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_warning_days integer;
  v_enabled boolean;
  v_type text;
  v_title text;
  v_message text;
  v_count integer := 0;
  v_item record;
begin
  if v_user_id is null then
    raise exception 'Authentication required';
  end if;

  select expiry_warning_days, notification_enabled
  into v_warning_days, v_enabled
  from public.profiles
  where id = v_user_id;

  if coalesce(v_enabled, true) = false then
    return 0;
  end if;
  v_warning_days := coalesce(v_warning_days, 3);

  for v_item in
    select id, name, quantity, unit, expiry_date, low_stock_threshold
    from public.pantry_items
    where user_id = v_user_id
      and (
        expiry_date <= current_date + v_warning_days
        or quantity <= low_stock_threshold
      )
  loop
    if v_item.expiry_date < current_date then
      v_type := 'expired';
      v_title := 'Ingredient expired';
      v_message := v_item.name || ' passed its expiry date.';
    elsif v_item.expiry_date <= current_date + v_warning_days then
      v_type := 'expiring_soon';
      v_title := 'Ingredient expiring soon';
      v_message := v_item.name || ' expires on ' || v_item.expiry_date::text || '.';
    else
      v_type := 'low_stock';
      v_title := 'Ingredient low in stock';
      v_message := v_item.name || ' has only ' || v_item.quantity::text ||
        ' ' || coalesce(v_item.unit, '') || ' remaining.';
    end if;

    insert into public.notifications (
      user_id, pantry_item_id, type, title, message,
      scheduled_for, sent_at, notification_date
    ) values (
      v_user_id, v_item.id, v_type, v_title, v_message,
      now(), now(), current_date
    ) on conflict (user_id, pantry_item_id, type, notification_date)
      do nothing;

    if found then v_count := v_count + 1; end if;

    if v_item.quantity <= v_item.low_stock_threshold and
       v_type <> 'low_stock' then
      insert into public.notifications (
        user_id, pantry_item_id, type, title, message,
        scheduled_for, sent_at, notification_date
      ) values (
        v_user_id, v_item.id, 'low_stock', 'Ingredient low in stock',
        v_item.name || ' has only ' || v_item.quantity::text ||
          ' ' || coalesce(v_item.unit, '') || ' remaining.',
        now(), now(), current_date
      ) on conflict (user_id, pantry_item_id, type, notification_date)
        do nothing;
      if found then v_count := v_count + 1; end if;
    end if;
  end loop;

  return v_count;
end;
$$;

revoke all on function public.sync_expiry_notifications() from public, anon;
grant execute on function public.sync_expiry_notifications() to authenticated;

-- Starter catalogue used by the Stitch recipe views.
do $$
declare
  v_recipe_id uuid;
begin
  if not exists (select 1 from public.recipes where title = 'Malaysian Chicken Rice') then
    insert into public.recipes (
      title, description, ingredients, instructions, meal_type, difficulty,
      prep_time, cook_time, base_servings, serving_size, calories,
      protein_content, cuisine_type, spice_level, dietary_tags, allergen_tags
    ) values (
      'Malaysian Chicken Rice',
      'Comforting ginger chicken with fragrant rice and a light garlic dressing.',
      array['Chicken Breast', 'Rice', 'Garlic', 'Ginger'],
      array['Season the chicken with salt and ginger.', 'Cook the rice until tender.', 'Pan-sear or steam the chicken until fully cooked.', 'Slice and serve the chicken over rice with garlic dressing.'],
      'dinner', 'medium', 20, 30, 2, 2, 560, 38, 'Malaysian', 'mild',
      array['high_protein'], array[]::text[]
    ) returning id into v_recipe_id;

    insert into public.recipe_ingredients (recipe_id, ingredient_id, quantity, unit, preparation_note)
    select v_recipe_id, i.id, x.quantity, x.unit, x.note
    from (values
      ('Chicken Breast', 300::numeric, 'g', 'sliced'),
      ('Rice', 180::numeric, 'g', 'rinsed'),
      ('Garlic', 12::numeric, 'g', 'minced'),
      ('Ginger', 15::numeric, 'g', 'sliced')
    ) as x(name, quantity, unit, note)
    join public.ingredients i on i.name = x.name;
  end if;

  if not exists (select 1 from public.recipes where title = 'Tomato Egg Stir Fry') then
    insert into public.recipes (
      title, description, ingredients, instructions, meal_type, difficulty,
      prep_time, cook_time, base_servings, serving_size, calories,
      protein_content, cuisine_type, spice_level, dietary_tags, allergen_tags
    ) values (
      'Tomato Egg Stir Fry',
      'A quick, savoury home-style dish with soft eggs and juicy tomatoes.',
      array['Egg', 'Tomato', 'Cooking Oil'],
      array['Beat the eggs and season lightly.', 'Scramble the eggs until just set, then remove.', 'Cook tomatoes until softened.', 'Return eggs to the pan, combine and serve.'],
      'lunch', 'easy', 8, 10, 2, 2, 310, 18, 'Chinese', 'none',
      array['vegetarian'], array['egg']
    ) returning id into v_recipe_id;

    insert into public.recipe_ingredients (recipe_id, ingredient_id, quantity, unit)
    select v_recipe_id, i.id, x.quantity, x.unit
    from (values
      ('Egg', 4::numeric, 'piece'),
      ('Tomato', 300::numeric, 'g'),
      ('Cooking Oil', 15::numeric, 'ml')
    ) as x(name, quantity, unit)
    join public.ingredients i on i.name = x.name;
  end if;

  if not exists (select 1 from public.recipes where title = 'Tofu Vegetable Rice Bowl') then
    insert into public.recipes (
      title, description, ingredients, instructions, meal_type, difficulty,
      prep_time, cook_time, base_servings, serving_size, calories,
      protein_content, cuisine_type, spice_level, dietary_tags, allergen_tags
    ) values (
      'Tofu Vegetable Rice Bowl',
      'Crisp tofu and colourful vegetables served over warm rice.',
      array['Tofu', 'Cabbage', 'Carrot', 'Rice'],
      array['Cook the rice.', 'Pan-sear tofu until golden.', 'Stir-fry cabbage and carrot.', 'Assemble everything in a bowl and serve.'],
      'dinner', 'easy', 15, 20, 2, 2, 470, 22, 'Asian', 'mild',
      array['vegetarian', 'vegan'], array['soy']
    ) returning id into v_recipe_id;

    insert into public.recipe_ingredients (recipe_id, ingredient_id, quantity, unit)
    select v_recipe_id, i.id, x.quantity, x.unit
    from (values
      ('Tofu', 250::numeric, 'g'),
      ('Cabbage', 180::numeric, 'g'),
      ('Carrot', 120::numeric, 'g'),
      ('Rice', 160::numeric, 'g')
    ) as x(name, quantity, unit)
    join public.ingredients i on i.name = x.name;
  end if;

  if not exists (select 1 from public.recipes where title = 'Creamy Spinach Pasta') then
    insert into public.recipes (
      title, description, ingredients, instructions, meal_type, difficulty,
      prep_time, cook_time, base_servings, serving_size, calories,
      protein_content, cuisine_type, spice_level, dietary_tags, allergen_tags
    ) values (
      'Creamy Spinach Pasta',
      'A simple creamy pasta that makes fresh spinach the star.',
      array['Pasta', 'Spinach', 'Milk', 'Garlic'],
      array['Boil pasta until al dente.', 'Cook garlic and spinach until wilted.', 'Add milk and simmer gently.', 'Toss in pasta and serve immediately.'],
      'dinner', 'easy', 10, 18, 2, 2, 520, 20, 'Italian', 'none',
      array['vegetarian'], array['milk', 'gluten']
    ) returning id into v_recipe_id;

    insert into public.recipe_ingredients (recipe_id, ingredient_id, quantity, unit)
    select v_recipe_id, i.id, x.quantity, x.unit
    from (values
      ('Pasta', 200::numeric, 'g'),
      ('Spinach', 160::numeric, 'g'),
      ('Milk', 180::numeric, 'ml'),
      ('Garlic', 10::numeric, 'g')
    ) as x(name, quantity, unit)
    join public.ingredients i on i.name = x.name;
  end if;
end;
$$;
