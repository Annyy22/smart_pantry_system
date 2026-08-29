# Functional Requirement Coverage

All listed requirements have an implementation path. “Configured” means the feature works after the named third-party key or device permission is supplied; no private provider key is committed to the app.

| ID | Status | Implementation |
|---|---|---|
| FN101–FN102 | Complete | Supabase email/password registration, real confirmation email, and authentication |
| FN103–FN106 | Complete | Profile form stores diet, allergies, health goal, preferences, and editable account details |
| FN107 | Complete | Current-password reauthentication precedes password update |
| FN201–FN205 | Complete | Pantry add, full inventory fields, list, edit, and delete |
| FN206–FN209 | Configured | Camera/gallery → authenticated Gemini Edge Function → editable verification form; manual fallback remains available |
| FN210 | Complete | Database view derives fresh, expiring-soon, and expired status from date and user threshold |
| FN211–FN212 | Complete | Confirmed cooking RPC deducts quantities atomically; view and alerts expose unavailable/low stock |
| FN301–FN305 | Complete | Ranking uses pantry match, diet, allergies, time, difficulty, and expiring ingredients |
| FN306 | Configured | OpenWeather context changes ranking when `OPENWEATHER_API_KEY` is supplied; cached/no-weather fallback is safe |
| FN307 | Complete | Authorised Health Connect or manual health records and profile goals influence ranking |
| FN308–FN310 | Complete | Recipe detail shows ingredients, instructions, time, nutrition, servings, and scaled quantities |
| FN311–FN313 | Complete | Deduction happens only after explicit cook confirmation; cancellation performs no mutation |
| FN401–FN405 | Complete | Android Health Connect discovery, permission request, granted-data import, and dashboard |
| FN406–FN408 | Complete | Manual activity entry, graceful unsupported/denied fallback, and disconnect/revoke |
| FN501–FN502 | Complete | RPC computes shortages for selected servings and stores name, quantity, unit, and recipe |
| FN503–FN506 | Complete | Shopping-list add, edit, remove, purchase toggle, and transfer-to-pantry form |
| FN507–FN509 | Complete | Database monitoring generates deduplicated in-app expiring-soon and expired notifications |

## Acceptance notes

- AI recognition needs the server-side `GEMINI_API_KEY` secret.
- Live weather needs the client build-time `OPENWEATHER_API_KEY` define.
- Health Connect requires Android API 26+, an available Health Connect provider, and user-granted permissions.
- Notifications are delivered through the in-app notification centre. Native push/background delivery is outside FN501–FN509 and would require FCM/APNs scheduling.
