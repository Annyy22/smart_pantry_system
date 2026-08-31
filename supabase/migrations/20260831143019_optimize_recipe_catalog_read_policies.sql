drop policy if exists ingredients_authenticated_read on public.ingredients;
create policy ingredients_authenticated_read
on public.ingredients
for select
to authenticated
using (
  (select auth.uid()) is not null
  and coalesce(
    (((select auth.jwt()) ->> 'is_anonymous')::boolean),
    false
  ) = false
);

drop policy if exists recipe_ingredients_authenticated_read on public.recipe_ingredients;
create policy recipe_ingredients_authenticated_read
on public.recipe_ingredients
for select
to authenticated
using (
  (select auth.uid()) is not null
  and coalesce(
    (((select auth.jwt()) ->> 'is_anonymous')::boolean),
    false
  ) = false
);
