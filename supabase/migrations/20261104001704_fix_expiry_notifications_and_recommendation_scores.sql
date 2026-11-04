-- Fix expiry alerts for both legacy expiry_date and timestamp-based expires_at.
-- Store recommendation scores on the same 0-100 scale used by RecommendationEngine.

alter table public.recommendations
  alter column match_score type numeric(5,2)
  using round(match_score::numeric, 2);

create or replace function public.sync_expiry_notifications()
returns integer
language plpgsql
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_warning_days integer;
  v_enabled boolean;
  v_type text;
  v_title text;
  v_message text;
  v_count integer := 0;
  v_today date := (now() at time zone 'Asia/Kuala_Lumpur')::date;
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
  v_warning_days := greatest(1, least(coalesce(v_warning_days, 3), 30));

  for v_item in
    select
      id,
      name,
      quantity,
      unit,
      low_stock_threshold,
      coalesce(
        expires_at,
        (expiry_date::timestamp at time zone 'Asia/Kuala_Lumpur')
          + interval '23 hours 59 minutes 59 seconds'
      ) as effective_expiry
    from public.pantry_items
    where user_id = v_user_id
      and (
        (
          coalesce(
            expires_at,
            (expiry_date::timestamp at time zone 'Asia/Kuala_Lumpur')
              + interval '23 hours 59 minutes 59 seconds'
          ) is not null
          and coalesce(
            expires_at,
            (expiry_date::timestamp at time zone 'Asia/Kuala_Lumpur')
              + interval '23 hours 59 minutes 59 seconds'
          ) <= now() + make_interval(days => v_warning_days)
        )
        or quantity <= low_stock_threshold
      )
  loop
    if v_item.effective_expiry is not null and v_item.effective_expiry < now() then
      v_type := 'expired';
      v_title := 'Ingredient expired';
      v_message := v_item.name || ' has passed its expiry date. Please check it before use.';
    elsif v_item.effective_expiry is not null then
      v_type := 'expiring_soon';
      v_title := 'Ingredient expiring soon';
      v_message := v_item.name || ' expires at ' ||
        to_char(v_item.effective_expiry at time zone 'Asia/Kuala_Lumpur', 'DD Mon YYYY, HH12:MI AM') || '.';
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
      now(), now(), v_today
    ) on conflict (user_id, pantry_item_id, type, notification_date)
      do nothing;

    if found then v_count := v_count + 1; end if;

    if v_item.quantity <= v_item.low_stock_threshold and v_type <> 'low_stock' then
      insert into public.notifications (
        user_id, pantry_item_id, type, title, message,
        scheduled_for, sent_at, notification_date
      ) values (
        v_user_id, v_item.id, 'low_stock', 'Ingredient low in stock',
        v_item.name || ' has only ' || v_item.quantity::text ||
          ' ' || coalesce(v_item.unit, '') || ' remaining.',
        now(), now(), v_today
      ) on conflict (user_id, pantry_item_id, type, notification_date)
        do nothing;
      if found then v_count := v_count + 1; end if;
    end if;
  end loop;

  return v_count;
end;
$function$;
