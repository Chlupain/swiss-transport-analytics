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

## Duplicate Detection and Removal

After extending the dataset to six operating days,
the proposed business key was validated against
1,098,699 railway records.

The analysis identified 77 duplicate key combinations,
all occurring on 18 December 2026 and affecting three
journeys operated by THURBO on line S1.

### Investigation Results

| Journey | Total Records | Distinct Records | Excess Records |
|---|---:|---:|---:|
| 11117-001 | 60 | 43 | 17 |
| 11118-001 | 52 | 26 | 26 |
| 11119-001 | 77 | 43 | 34 |
| Total | 189 | 112 | 77 |

A comparison of all available attributes confirmed that
the excess records were exact duplicates. The same
duplicates were present in the raw layer, ruling out
the staging transformations as their origin.

### Deduplication Strategy

A dedicated view, `staging.railway_deduplicated`,
removes exact duplicates using `SELECT DISTINCT`.

The original records remain available in the raw and
initial staging layers to support reproducibility,
data quality investigations and source comparisons.

Deduplication is performed across all attributes.
Records sharing the same business key but containing
different attribute values remain visible for further
investigation.

### Validation Results

| Layer | Records |
|---|---:|
| Raw | 1,098,699 |
| Staging | 1,098,699 |
| Deduplicated Staging | 1,098,622 |
| Removed Records | 77 |

A unique index on the fact table provides an additional
integrity constraint to prevent duplicate business keys
from entering the analytical model.
