-- Original-source recipes have unmeasured/formula quantities. Record cooking
-- honestly without pretending to deduct measured pantry stock.
create or replace function public.record_source_recipe_cooking(p_recipe_id uuid, p_servings numeric)
returns uuid language plpgsql security invoker set search_path = '' as $$
declare result uuid;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_servings is null or p_servings <= 0 then raise exception 'Invalid servings'; end if;
  if not exists (select 1 from public.recipes where id=p_recipe_id and dataset_source='howtocook' and is_active) then
    raise exception 'Source recipe not found';
  end if;
  insert into public.cooking_history(user_id,recipe_id,selected_servings,status,confirmed_at,deduction_applied)
  values(auth.uid(),p_recipe_id,p_servings,'confirmed',now(),false) returning id into result;
  return result;
end;
$$;
revoke all on function public.record_source_recipe_cooking(uuid,numeric) from public,anon;
grant execute on function public.record_source_recipe_cooking(uuid,numeric) to authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('avatars','avatars',false,5242880,array['image/jpeg','image/png'])
on conflict(id) do nothing;

create policy "Users upload their own avatar" on storage.objects for insert to authenticated
with check(bucket_id='avatars' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy "Users read their own avatar objects" on storage.objects for select to authenticated
using(bucket_id='avatars' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy "Users delete their own avatar" on storage.objects for delete to authenticated
using(bucket_id='avatars' and (storage.foldername(name))[1]=(select auth.uid())::text);
