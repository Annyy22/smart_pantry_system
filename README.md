# Smart Pantry System

Production-oriented Flutter + Supabase implementation of the Smart Pantry final-year project. It uses Provider/ChangeNotifier MVVM, Supabase email authentication, an RLS-protected PostgreSQL database, transactional cooking and shopping RPCs, Gemini image recognition, OpenWeather context, and Android Health Connect.

## Implemented modules

- Email registration with real confirmation email, login, resend cooldown handling, password recovery, and verified password change.
- Editable profile with dietary restrictions, allergies, cuisines, meal types, health goal, preparation-time preference, and expiry notification settings.
- Pantry create/read/update/delete, camera/gallery recognition, editable AI result, expiry classification, and low-stock tracking.
- Personalised recipe ranking using pantry availability, expiring food, restrictions, allergies, time, difficulty, health records, goals, and weather.
- Serving-size calculation, recipe shortage generation, and explicit cooking confirmation with atomic pantry deduction.
- Shopping create/read/update/delete, recipe association, purchased state, and purchased-item transfer into the pantry.
- Health Connect permission, import, disconnect, dashboard, and manual-entry fallback.
- In-app expiry, expired, and low-stock notifications with read/unread state.

See [functional coverage](docs/FUNCTIONAL_COVERAGE.md) and [MVVM architecture](docs/MVVM_ARCHITECTURE.md).

## Supabase

The client is already linked to project `jgcfonrkmseuvoojbkvi` in `lib/core/config/supabase_config.dart`. With `supabase_flutter: 2.9.1`, initialization must use `anonKey:`; the value may still be a modern `sb_publishable_...` key.

The live project already has the Data API grants, RLS-compatible view, database functions, notifications, starter recipes, and authenticated `recognize-ingredients` Edge Function. Never add a secret or service-role key to Flutter source.

In Supabase Dashboard, add this value under **Authentication → URL Configuration → Redirect URLs**:

```text
com.anny.smartpantry://login-callback/
```

Email confirmation remains enabled. Supabase sends the confirmation to the real address supplied at sign-up. A `429 over_email_send_rate_limit` response means the user must wait for the number of seconds stated in the error before requesting another message.

## External configuration

Gemini recognition is deliberately keyless in source. Add its secret to the deployed Edge Function environment:

```bash
supabase secrets set GEMINI_API_KEY=YOUR_KEY --project-ref jgcfonrkmseuvoojbkvi
```

OpenWeather is also optional and compiled in without storing a key:

```bash
flutter run --dart-define=OPENWEATHER_API_KEY=YOUR_KEY
```

Without either key, manual pantry entry and cached/no-weather recommendations remain operational.

## Run on Android

1. Install current Flutter stable and Android Studio.
2. Run `flutter pub get`.
3. Start an Android API 26+ emulator/device.
4. Run `flutter run --dart-define=OPENWEATHER_API_KEY=YOUR_KEY` (the define may be omitted).
5. Install or update Health Connect, then grant only the requested permissions when testing Health.

For a different Supabase project, apply both files in `supabase/migrations/` and deploy `supabase/functions/recognize-ingredients/` with JWT verification enabled.
