-- Backfill conservative weather suitability tags for existing recipes.
-- This is intentionally based on the recipe title and description only.
-- Do not infer weather suitability from cooking time or meal_type.
-- Safe to rerun: existing tags are preserved and duplicate tags are removed.

with classified as (
  select
    id,
    case
      when lower(coalesce(title, '') || ' ' || coalesce(description, ''))
        ~ '(soup|broth|stew|porridge|congee|hotpot|chowder|potage|hot drink)'
      then array['rainy-weather', 'cool-weather']::text[]
      else '{}'::text[]
    end
    ||
    case
      when lower(coalesce(title, '') || ' ' || coalesce(description, ''))
        ~ '(salad|ceviche|gazpacho|smoothie|sorbet|ice cream|cold noodle|fresh roll|fruit bowl)'
      then array['hot-weather']::text[]
      else '{}'::text[]
    end as inferred_tags
  from public.recipes
  where is_active = true
)
update public.recipes r
set
  weather_tags = (
    select coalesce(array_agg(distinct tag order by tag), '{}'::text[])
    from unnest(coalesce(r.weather_tags, '{}'::text[]) || c.inferred_tags) as tag
  ),
  updated_at = now()
from classified c
where r.id = c.id
  and cardinality(c.inferred_tags) > 0
  and not (coalesce(r.weather_tags, '{}'::text[]) @> c.inferred_tags);

-- Verification:
-- select count(*) filter (where cardinality(weather_tags) > 0) as tagged,
--        count(*) filter (where weather_tags @> array['rainy-weather']::text[]) as rainy,
--        count(*) filter (where weather_tags @> array['cool-weather']::text[]) as cool,
--        count(*) filter (where weather_tags @> array['hot-weather']::text[]) as hot
-- from public.recipes where is_active = true;
