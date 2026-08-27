# Smart Pantry System

Flutter + Supabase implementation of the Smart Pantry final-year project. The application follows MVVM and implements:

- email/password registration, login and password reset;
- profile, allergies, dietary preferences, health goal and notification settings;
- pantry create/read/update/delete with expiry and low-stock status;
- camera/gallery ingredient capture followed by user verification;
- recipe catalogue, filters, serving-size scaling and cooking confirmation;
- atomic pantry deduction and automatic shopping shortages through a PostgreSQL RPC;
- shopping-list create/read/update/delete, purchase tracking and move-to-pantry;
- Health dashboard with optional connection state and manual activity CRUD.

## Architecture

```text
View (Flutter screens/widgets)
  -> ViewModel (ChangeNotifier / Provider)
    -> Repository (domain-oriented Supabase access)
      -> Supabase Auth + Postgres Data API + RPC
```

The publishable Supabase key is safe for client use. Never place a secret/service-role key in this app. User data is protected by RLS and `auth.uid()` ownership policies.

## Run

1. Install Flutter stable and Android Studio.
2. Run `flutter pub get`.
3. Run `flutter run -d edge` for web, or select an Android emulator/device.
4. Apply the SQL migration under `supabase/migrations/` to enable Data API grants, the cooking transaction, and starter recipes.

If platform files need regeneration for a newer Flutter release, run `flutter create .` from this directory and keep the existing `lib/`, `pubspec.yaml`, and `supabase/` content.
