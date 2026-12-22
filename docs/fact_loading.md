# Railway fact loading and validation

The [fact load](../sql/10_load_facts.sql) populates `analytics.fact_stop_events` from `staging.railway_deduplicated`. Each row represents one recorded stop event. A journey can contribute multiple arrivals, departures and cancellation flags. See the [data model](data_model.md) for the grain and constraints.

## Loading rules

1. Load the dimensions first. Verify that every event matches exactly one date, operator, stop and line. An inner join silently drops unmatched events.
2. Resolve operators by `operator_id` and stops by `stop_id`. Match lines on `operator_id`, `line_id`, `line_name` and `train_type` together. The operating day maps to `dim_date.calendar_date`.
3. Insert timestamps, identifiers, signed delays, statuses and flags in one transaction. PostgreSQL generates the event identity, both scheduled minute keys and the event time. The event time uses scheduled arrival when available and scheduled departure otherwise.
4. Run the [validation queries](../sql/11_validate_facts.sql) against the same operating days in both layers. These are manual checks after commit. They do not roll back a completed load.

## Reruns and corrections

Staging removes exact copies. The fact table enforces uniqueness on `(operational_date, trip_id, stop_key, scheduled_event_time)`. With `ON CONFLICT DO NOTHING`, rerunning the load against unchanged inputs leaves the existing events intact.

The load assumes historical exports are immutable. If a reported delay changes from 120 to 180 seconds under the same key, the stored value remains 120. A change to a key field can create a second event. Check for conflicting source rows before loading each batch. Investigate discrepancies before accepting a correction.

## Initial validation, 13–18 December 2026

| Layer | Rows |
|---|---:|
| Raw railway records | 1,098,699 |
| Staging records | 1,098,699 |
| Deduplicated staging events | 1,098,622 |
| Loaded stop events | 1,098,622 |

The 77 excess rows came from three THURBO S1 journeys on 18 December. The repeated load left the event count unchanged. Checks 2 and 3 returned no duplicate event keys or operator and line inconsistencies.

### Measurement profile

| Indicator | Events | Share of all events |
|---|---:|---:|
| Measured arrivals | 865,192 | 78.75% |
| Measured departures | 868,951 | 79.09% |
| Cancellation flags | 9,836 | — |
| Pass-through flags | 192 | — |

An event can have both a measured arrival and a measured departure. The denominator includes journey endpoints with no scheduled arrival or departure. For reporting on measurement availability, restrict the denominator to eligible scheduled events and publish the eligibility rules.

### Signed arrival delays

| Statistic | Seconds |
|---|---:|
| Minimum | −86,745 |
| Median | 34 |
| Mean | 42.91 |
| 95th percentile | 199 |
| 99th percentile | 396 |
| Maximum | 19,554 |

The minimum places a reported arrival 24 hours, 5 minutes and 45 seconds before schedule. It would count as punctual under the project's rule of less than 180 seconds late. Review the source dates and the surrounding journey before publishing punctuality results. The profile retains all measured observations.

## Reconciliation and review

Query 6 displays up to 20 events with absolute arrival delays of at least one hour and counts all qualifying events. The threshold is for investigation only. Preserve the source timestamps until the cause is understood.
