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

## End-user guide

### 1. Device requirements

| Requirement | Minimum / recommendation |
|---|---|
| Device | Android smartphone or tablet |
| Android version | Android 8.0 (API 26) or later |
| Internet | Required for account access, cloud pantry data, recipe services, and image/voice-assisted features |
| Camera | Required when scanning pantry ingredients or capturing shopping-list items |
| Microphone | Required when using voice input for the shopping list |
| Health Connect | Optional; required only if you want to import supported health and activity records |
| Storage | Enough free space to download and install the APK |

The application is currently an Android application. An iPhone/iOS installation package is not provided.

### 2. Get the application

**For ordinary users:** download the Android APK from the project's official GitHub Release or from the download location supplied by the project administrator. A GitHub Release download link will be added when an installable APK is published.

**Repository access note:** this repository is currently private. You must sign in to a GitHub account that has been granted access before you can view or download its source code. Creating a GitHub account alone does not grant access. The project owner must invite your GitHub username as a collaborator.

If you have repository access and need the source code:

1. Open [the Smart Pantry System repository](https://github.com/Annyy22/smart_pantry_system).
2. Sign in with an authorised GitHub account.
3. Select the `feature/voice-shopping-list` branch from the branch selector.
4. Select **Code → Download ZIP**.
5. Extract the downloaded ZIP file on your computer.

> **Important:** the ZIP contains Flutter project source code. It is not an Android installation file. Most users should install the APK supplied by the project administrator instead.

### 3. Install the APK on Android

1. Download the APK file (for example, `app-release.apk`) to the Android device.
2. Open the downloaded file using the device's Files or Downloads application.
3. If Android blocks the installation, open the displayed settings prompt and allow **Install unknown apps** for the browser or file manager used to open the APK. The wording varies by Android manufacturer.
4. Return to the APK and tap **Install**.
5. After installation, tap **Open** or launch **Smart Pantry System** from the application list.

Only install an APK obtained from a trusted project administrator or official project release. You can disable the temporary unknown-app installation permission after installation.

### 4. Create an account and sign in

1. Open Smart Pantry System.
2. Select the registration or sign-up option.
3. Enter a valid email address and create a password as requested by the application.
4. Submit the registration form.
5. If email confirmation is enabled, open the confirmation email and follow its link before signing in. Check the spam/junk folder if it is not in the inbox.
6. Return to the application and sign in with the registered email address and password.
7. If you forget your password, use the password-recovery option and follow the email instructions.

A GitHub account is not needed to register for or use the Smart Pantry application. The in-app account is separate from GitHub.

### 5. First-time setup and permissions

- **Internet:** connect to Wi-Fi or mobile data before signing in and using cloud-based features.
- **Camera / photos:** grant access when you choose to take or select an ingredient or shopping-list image. You can still enter items manually if you do not use image recognition.
- **Microphone:** grant access when using voice input for shopping-list items. Manual text entry remains available.
- **Health Connect:** this is optional. Connect it and grant the requested data permissions only if you want supported health information to appear in the Health area. You can skip this and use the available manual-entry option.
- **Notifications:** allow notifications if you want the application to display its supported in-app alerts. Notification behaviour may depend on Android settings.

You can manage application permissions later through **Android Settings → Apps → Smart Pantry System → Permissions** (the exact menu names may differ by device).

### 6. Main application functions

| Function | User guideline |
|---|---|
| Profile and preferences | Set dietary restrictions, allergies, preferred cuisines, meal types, health goals, and other available preferences. Keep allergy and dietary information accurate. |
| Pantry | Add food items manually or use the image-assisted flow. Review and correct the recognised item name, quantity, unit, and expiry date before saving. |
| Expiry monitoring | Review Fresh, Expiring Soon, and Expired items. Check dates carefully and update an item's expiry information when necessary. |
| Recipe recommendations | Browse suggested recipes and review their ingredients and preparation information before cooking. Recommendations are informational and are not medical advice. |
| Cooking Guide | Follow the displayed cooking steps and use the step timer when needed. Confirm completion only after cooking; the application may update cooking history and pantry quantities. |
| Shopping List | Add items manually, from an image, or with voice input. Review the recognised text and quantity before saving. Mark items as purchased when appropriate. |
| Health | View supported imported records when Health Connect is connected, or use manual entry where available. Imported data depends on the permissions and records available from the connected source. |

### 7. Basic usage and data accuracy

- Check item names, quantities, units, and expiry dates after adding or recognising pantry items.
- Confirm recipe ingredients and quantities before starting to cook.
- Do not rely on an image-recognition result without reviewing it.
- Keep your sign-in credentials private and sign out on shared devices.
- The health-related information and recipe suggestions are for general informational purposes only. They do not replace professional medical or dietary advice.

### 8. Troubleshooting

| Issue | What to do |
|---|---|
| Cannot access the GitHub repository | Confirm that you are signed in to the correct GitHub account and ask the repository owner to grant access. |
| APK cannot be installed | Confirm Android 8.0/API 26 or later, download the APK again from a trusted source, and check the Android unknown-app installation permission. |
| Cannot sign in after registration | Check whether email confirmation is required, confirm the email address, and try password recovery if necessary. |
| Image recognition does not return a result | Check the internet connection, use a clear image with good lighting, and enter the item manually if recognition is unavailable. |
| Voice input does not work | Check microphone permission and device speech-service availability, or enter the shopping item manually. |
| Health records are missing | Confirm that Health Connect is installed, the relevant permissions are granted, and records exist in the connected source. Manual entry may be used where available. |
| Weather information is unavailable | Check the internet connection. Weather context is an optional external-service feature and may not always be available. |

## Build an Android APK with GitHub Actions (maintainer guide)

This section is for the project owner or an authorised repository maintainer. It is not required by ordinary app users.

A workflow is provided at `.github/workflows/build-android-apk.yml`. It builds a release-mode APK when code is pushed to `feature/voice-shopping-list`, or when the workflow is started manually.

### 1. Run the GitHub Actions workflow

1. Sign in to GitHub with an account that has permission to access and run workflows in this repository.
2. Open the [Smart Pantry System repository](https://github.com/Annyy22/smart_pantry_system).
3. Select the **Actions** tab.
4. Select **Build Android APK** in the workflow list.
5. Select **Run workflow**, choose `feature/voice-shopping-list`, and confirm **Run workflow**.
6. Open the new workflow run and wait until the build job finishes successfully.

A push to `feature/voice-shopping-list` also starts the workflow automatically.

### 2. Download the generated APK

1. Open the completed workflow run.
2. Scroll to the **Artifacts** section.
3. Download the `smart-pantry-android-apk` artifact.
4. Extract the downloaded artifact ZIP.
5. The Android package is named `app-release.apk`. Transfer it to an Android 8.0/API 26+ device and follow the installation instructions above.

GitHub Actions artifacts are temporary build outputs and are available only to people who can access this private repository. To distribute the app to users who do not have repository access, publish the APK through a GitHub Release in a public repository or provide it through another trusted distribution channel.

### 3. Build locally (alternative)

On a computer with Flutter and Android SDK installed, open a terminal in the extracted project directory and run:

```bash
flutter pub get
flutter build apk --release
```

The generated APK is located at:

```text
build/app/outputs/flutter-apk/app-release.apk
```

To include the optional OpenWeather configuration at build time, run:

```bash
flutter build apk --release --dart-define=OPENWEATHER_API_KEY=YOUR_KEY
```

Do not commit API secrets to the repository. Gemini recognition uses the server-side Supabase Edge Function secret described in the Supabase section; it should not be embedded in the APK.

### 4. Signing and production distribution notice

The current Android Gradle configuration assigns the **debug signing configuration** to the release build. This is suitable for a project demonstration or controlled testing, but it is not a production release-signing arrangement. Before public production distribution or Google Play publication, configure a private upload/release keystore, store its passwords and key alias in GitHub Actions Secrets, and update the Android release signing configuration. Never commit the keystore or its passwords to Git.

The APK workflow does not deploy or change the Supabase backend. The configured Supabase project and its Edge Function must remain available for the cloud-backed application features.

