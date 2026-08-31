-- The Epicurious import did not provide prep/cook times or difficulty.
-- Populate deterministic estimates from recipe complexity so time and difficulty
-- filters display useful values without changing the four hand-authored recipes.
update public.recipes
set
  prep_time = greatest(10, least(30, 5 + cardinality(coalesce(ingredients, '{}'::text[])) * 2)),
  cook_time = greatest(15, least(75, 10 + cardinality(coalesce(instructions, '{}'::text[])) * 5)),
  difficulty = case
    when cardinality(coalesce(ingredients, '{}'::text[])) >= 16
      or cardinality(coalesce(instructions, '{}'::text[])) >= 9 then 'hard'
    when cardinality(coalesce(ingredients, '{}'::text[])) >= 9
      or cardinality(coalesce(instructions, '{}'::text[])) >= 5 then 'medium'
    else 'easy'
  end,
  updated_at = now()
where dataset_source = 'kaggle_epicurious'
  and (coalesce(prep_time, 0) = 0 or coalesce(cook_time, 0) = 0);
