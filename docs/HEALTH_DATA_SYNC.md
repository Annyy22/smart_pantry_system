# Smart Pantry Health data sync

## Data source

The app reads health information on-device through the Flutter `health` package:
- Android: Google Health Connect. Health Connect may contain data written by a phone, smartwatch companion app, or other connected fitness apps.
- iOS: Apple HealthKit.

The app stores daily summaries in Supabase `public.health_records`. The
`source` column identifies app ingestion as `health_connect`; metadata records
the local calendar date, source app names (where supplied by the platform), and
sample count. The app does not read the watch directly.

## Sync behavior

- Activity summaries are calculated for the current local calendar day, not a rolling 24-hour window.
- Steps use the platform total-step interval API.
- Android active calories and sleep use Health Connect aggregate reads when available.
- Android heart rate uses the platform aggregate average when available; other platforms fall back to averaging the returned samples.
- Supabase replaces only the imported metric rows for the current local day and metric type.

## Source priority and limitations

On Android, open **Health Connect → Manage data → Data sources and priority**.
Check that the intended watch/phone companion app is enabled and placed at the
desired priority. Health Connect's aggregate API deduplicates overlapping
Activity and Sleep records according to the user's priority order. Other
measurement types, including heart-rate samples, may still include records from
multiple contributing apps. The app stores the contributing source app names
when the platform exposes them so the Health History can show where the samples
came from. Heart-rate aggregation can still combine samples from multiple apps;
source priority is not a universal de-duplication rule for every metric.

The phone's dashboard may use different date boundaries, selected source apps,
or aggregation rules. Compare the same local date and the same metric in both
places. A Health Connect read permission does not guarantee that every source
app has synchronized its latest watch data into Health Connect.

## Validation still required

Run a device test after the watch has synchronized with Health Connect:
1. Compare today's steps in Health Connect and Smart Pantry.
2. Compare today's active calories.
3. Compare last night's sleep.
4. Compare the displayed heart-rate summary and source app names.
5. Repeat after changing Health Connect source priority and syncing again.

The repository changes improve local-day alignment and use aggregate reads for
supported Android metrics, but actual parity must be confirmed on the user's
phone/watch because source apps, permissions, and their sync schedules vary.
