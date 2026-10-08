create or replace function public.search_cook_by_ingredients(
  p_ingredients text[],
  p_limit integer default 60
)
returns table(id uuid)
language sql
stable
security invoker
as $$
  with patterns(ingredient, pattern) as (
    values
      ('tomato', '(^|[^a-z])tomatoes?([^a-z]|$)'),
      ('broccoli', '(^|[^a-z])broccoli([^a-z]|$)'),
      ('carrot', '(^|[^a-z])carrots?([^a-z]|$)'),
      ('cabbage', '(^|[^a-z])cabbages?([^a-z]|$)'),
      ('spinach', '(^|[^a-z])spinach([^a-z]|$)'),
      ('onion', '(^|[^a-z])onions?([^a-z]|$)'),
      ('garlic', '(^|[^a-z])garlic([^a-z]|$)'),
      ('ginger', '(^|[^a-z])ginger([^a-z]|$)'),
      ('potato', '(^|[^a-z])potatoes?([^a-z]|$)'),
      ('sweet potato', '(^|[^a-z])sweet[ -]potatoes?([^a-z]|$)'),
      ('radish', '(^|[^a-z])radishes?([^a-z]|$)'),
      ('mushroom', '(^|[^a-z])mushrooms?([^a-z]|$)'),
      ('cucumber', '(^|[^a-z])cucumbers?([^a-z]|$)'),
      ('bell pepper', '(^|[^a-z])bell[ -]peppers?([^a-z]|$)'),
      ('eggplant', '(^|[^a-z])eggplants?([^a-z]|$)'),
      ('corn', '(^|[^a-z])corn([^a-z]|$)'),
      ('lettuce', '(^|[^a-z])lettuce([^a-z]|$)'),
      ('bok choy', '(^|[^a-z])bok[ -]choy([^a-z]|$)'),
      ('sweet potato leaves', '(^|[^a-z])sweet[ -]potato[ -]leaves?([^a-z]|$)'),
      ('chicken', '(^|[^a-z])chicken([^a-z]|$)'),
      ('beef', '(^|[^a-z])(beef|minced beef|ground beef)([^a-z]|$)'),
      ('pork', '(^|[^a-z])pork([^a-z]|$)'),
      ('lamb', '(^|[^a-z])lamb([^a-z]|$)'),
      ('duck', '(^|[^a-z])duck([^a-z]|$)'),
      ('egg', '(^|[^a-z])eggs?([^a-z]|$)'),
      ('tofu', '(^|[^a-z])tofu([^a-z]|$)'),
      ('fish', '(^|[^a-z])(fish|salmon|tuna|cod|tilapia|mackerel|sardine|sardines|anchovy|anchovies|trout)([^a-z]|$)'),
      ('prawn', '(^|[^a-z])(prawns?|shrimp)([^a-z]|$)'),
      ('crab', '(^|[^a-z])crabs?([^a-z]|$)'),
      ('squid', '(^|[^a-z])squid([^a-z]|$)'),
      ('rice', '(^|[^a-z])rice([^a-z]|$)'),
      ('noodles', '(^|[^a-z])(noodles?|ramen|vermicelli)([^a-z]|$)'),
      ('pasta', '(^|[^a-z])pastas?([^a-z]|$)'),
      ('bread', '(^|[^a-z])bread([^a-z]|$)'),
      ('flour', '(^|[^a-z])flour([^a-z]|$)'),
      ('apple', '(^|[^a-z])apples?([^a-z]|$)'),
      ('banana', '(^|[^a-z])bananas?([^a-z]|$)'),
      ('orange', '(^|[^a-z])oranges?([^a-z]|$)'),
      ('lemon', '(^|[^a-z])lemons?([^a-z]|$)'),
      ('lime', '(^|[^a-z])limes?([^a-z]|$)'),
      ('mango', '(^|[^a-z])mangoes?([^a-z]|$)'),
      ('avocado', '(^|[^a-z])avocados?([^a-z]|$)'),
      ('milk', '(^|[^a-z])milk([^a-z]|$)'),
      ('yogurt', '(^|[^a-z])(yogurt|yoghurt)([^a-z]|$)'),
      ('cheese', '(^|[^a-z])cheese([^a-z]|$)'),
      ('butter', '(^|[^a-z])butter([^a-z]|$)')
  ),
  selected as (
    select distinct lower(trim(value)) as ingredient
    from unnest(coalesce(p_ingredients, array[]::text[])) as value
    where trim(value) <> ''
  ),
  wanted as (
    select s.ingredient, p.pattern
    from selected s
    join patterns p using (ingredient)
  ),
  matched as (
    select r.id, w.ingredient
    from public.recipes r
    cross join wanted w
    where r.is_active = true
      and cardinality(coalesce(r.instructions, array[]::text[])) > 0
      and exists (
        select 1
        from unnest(coalesce(r.ingredients, array[]::text[])) as raw_ingredient
        where raw_ingredient ~* w.pattern
          and not (
            (w.ingredient = 'chicken' and raw_ingredient ~* 'chicken[[:space:]-]*(stock|broth|bouillon)')
            or
            (w.ingredient = 'fish' and raw_ingredient ~* '(fish|seafood)[[:space:]-]*(sauce|stock|broth)')
          )
      )
    group by r.id, w.ingredient
  )
  select m.id
  from matched m
  group by m.id
  having count(*) = (select count(*) from wanted)
     and (select count(*) from wanted) > 0
  order by m.id
  limit least(greatest(coalesce(p_limit, 60), 1), 100);
$$;

revoke all on function public.search_cook_by_ingredients(text[], integer) from public;
grant execute on function public.search_cook_by_ingredients(text[], integer) to authenticated;
