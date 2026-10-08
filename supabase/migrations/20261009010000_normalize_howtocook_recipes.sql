-- Normalize imported HowToCook recipe content.
-- Keeps the original dataset fields but removes obvious tool entries and Markdown noise,
-- and backfills a useful cook time from the imported description when available.

UPDATE public.recipes
SET ingredients = ARRAY(
  SELECT trim(x)
  FROM unnest(ingredients) AS x
  WHERE trim(x) <> ''
    AND x !~ '(平底锅|电压力锅|砂锅|空气炸锅|炒锅（带盖）|炒锅$|炖煮锅|高压锅|电饭煲|烤箱|秒表|计时器|锅铲|擀面杖|砧板|案板|保鲜袋|喷壶|刷子|模具|锡纸|厨房纸|刮板)'
),
instructions = ARRAY(
  SELECT trim(
    regexp_replace(
      regexp_replace(
        regexp_replace(
          regexp_replace(
            regexp_replace(x, '^#{1,6}[[:space:]]*', '', 'g'),
            '\*\*([^*]+)\*\*', '\\1', 'g'
          ),
          '\*([^*]+)\*', '\\1', 'g'
        ),
        '!\\[[^\\]]*\\]\\([^)]*\\)', '', 'g'
      ),
      '^[-*>][[:space:]]*', '', 'g'
    )
  )
  FROM unnest(instructions) AS x
  WHERE trim(regexp_replace(regexp_replace(x, '^#{1,6}[[:space:]]*', '', 'g'), '^[-*>][[:space:]]*', '', 'g')) <> ''
    AND x NOT ILIKE '%如果您遵循本指南%'
),
updated_at = now()
WHERE dataset_source = 'howtocook';

WITH parsed AS (
  SELECT
    id,
    regexp_match(coalesce(description, ''), '约(?:需)?[[:space:]]*([0-9]+)[~-]([0-9]+)[[:space:]]*分钟') AS range_minutes,
    regexp_match(coalesce(description, ''), '约(?:需)?[[:space:]]*([0-9]+)[[:space:]]*分钟') AS single_minutes,
    regexp_match(coalesce(description, ''), '约(?:需)?[[:space:]]*([0-9]+)[[:space:]]*小时') AS hours
  FROM public.recipes
  WHERE dataset_source = 'howtocook'
),
values_to_apply AS (
  SELECT
    id,
    CASE
      WHEN range_minutes IS NOT NULL
        THEN round(((range_minutes[1])::numeric + (range_minutes[2])::numeric) / 2)::int
      WHEN single_minutes IS NOT NULL
        THEN (single_minutes[1])::int
      WHEN hours IS NOT NULL
        THEN (hours[1])::int * 60
      ELSE NULL
    END AS total_minutes
  FROM parsed
)
UPDATE public.recipes r
SET cook_time = v.total_minutes,
    updated_at = now()
FROM values_to_apply v
WHERE r.id = v.id
  AND v.total_minutes IS NOT NULL;