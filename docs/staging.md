# Railway staging

The [staging view](../sql/04_staging_railway.sql) preserves one row per source event in `raw.railway`. A trip can visit the same stop twice, so staging keeps both visits. Queries see committed imports without a refresh. PostgreSQL evaluates the transformations at query time. If repeated dashboard queries become expensive, we can measure that cost before deciding whether to persist the results.

## Types and time handling

The view trims text, converts blank fields to NULL and keeps identifiers as text. It converts the operating day to a date and parses each event's own calendar date and local time. This preserves journeys across midnight. Scheduled times usually have minute precision, while reported times can include seconds. Weather joins will later also require a common time basis.

## Delay measurements

Arrival and departure qualify independently. Both require a scheduled time, a reported time, a REAL status and explicit false values for cancellation and pass-through. Unknown flags exclude the event from delay calculations. The source row remains available for coverage analysis.

Delay is reported time minus scheduled time in seconds. A train arriving at 08:14:30 for a scheduled 08:15 arrival has a delay of −30 seconds. A forecast for the same time yields NULL. Zero means the train arrived on time.

## Candidate key and validation

The proposed key combines operating day, trip ID, stop ID and scheduled event time. The event time falls back to scheduled departure when scheduled arrival is missing. This fallback applies only to the key. It never substitutes for a missing arrival in a delay calculation.

Run the [validation queries](../sql/05_validate_staging.sql) after loading data. Compare row counts, inspect measurement flags and review incomplete or repeated keys after type conversion. For 13 December 2026 the raw profile contains 168,230 train records and 133,433 REAL arrival statuses. The number of eligible measurements must be checked separately.
