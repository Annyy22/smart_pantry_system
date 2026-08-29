-- These two indexes duplicate indexes from the base Smart Pantry schema.
-- Keep the original indexes and remove only the later duplicates.
drop index if exists public.health_records_user_recorded_idx;
drop index if exists public.notifications_user_read_idx;
