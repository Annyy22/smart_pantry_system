create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  insert into public.profiles (
    id,
    username,
    display_name,
    dietary_lifestyle,
    preferences
  )
  values (
    new.id,
    null,
    coalesce(
      nullif(new.raw_user_meta_data ->> 'display_name', ''),
      split_part(coalesce(new.email, ''), '@', 1)
    ),
    'omnivore',
    jsonb_build_object(
      'goals', '[]'::jsonb,
      'daily_meal_reminders', true
    )
  )
  on conflict (id) do nothing;

  insert into public.pantries (user_id)
  values (new.id)
  on conflict (user_id) do nothing;

  return new;
end;
$function$;

update public.profiles
set dietary_lifestyle = coalesce(dietary_lifestyle, 'omnivore'),
    preferences =
      jsonb_build_object(
        'goals', '[]'::jsonb,
        'daily_meal_reminders', true
      ) || coalesce(preferences, '{}'::jsonb),
    updated_at = now()
where dietary_lifestyle is null
   or preferences is null
   or not (preferences ? 'goals')
   or not (preferences ? 'daily_meal_reminders');
