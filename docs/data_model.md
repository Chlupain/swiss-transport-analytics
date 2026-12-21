# Railway Data Model

The warehouse supports analysis of train punctuality, measurement coverage and cancellations. The [dimension definitions](../sql/07_create_dimensions.sql) cover five dimensions in the `analytics` schema. The [fact table definition](../sql/08_create_facts.sql) links stop events to these dimensions.

## Business Process and Grain

One row in `analytics.fact_stop_events` represents one recorded event for a journey at a stop on an operating day. A train can visit the same stop twice during one journey. Both visits remain separate events, as do cancellations and pass-throughs.

Count distinct pairs of operating day and trip ID to count journeys. A single journey can have several cancellation flags, so a count of flagged events can exceed the number of affected journeys.

## Star Schema

Each dimension joins directly to the fact table. Scheduled arrival and scheduled departure use separate foreign keys to the same time dimension.

### Dimension Overview

| Table | Primary key | Attributes |
|---|---|---|
| dim_date | calendar_date | calendar_year, iso_year, quarter, month, day_of_month, iso_week, iso_weekday, weekday_name, is_weekend |
| dim_time | time_key | time_of_day, hour_of_day, minute_of_hour, time_band |
| dim_operator | operator_key | operator_id, operator_abbreviation, operator_name |
| dim_stop | stop_key | stop_id, stop_name, swiss_location_id |
| dim_line | line_key | operator_id, line_id, line_name, train_type, transport_type |

### Fact Table

The `analytics.fact_stop_events` table combines dimension references with event-level timestamps, status flags and delay measures.

| Role | Columns |
|---|---|
| Primary key | event_key |
| Date reference | operational_date → dim_date.calendar_date |
| Other dimension references | operator_key, stop_key, line_key |
| Nullable references to dim_time | scheduled_arrival_time_key, scheduled_departure_time_key |
| Source identifiers | trip_id, circulation_id |
| Local timestamps | scheduled_arrival, reported_arrival, scheduled_departure, reported_departure, scheduled_event_time |
| Reporting status | arrival_status, departure_status |
| Flags | is_additional_trip, is_cancelled, is_pass_through, is_measured_arrival, is_measured_departure |
| Measures | arrival_delay_seconds, departure_delay_seconds |

Full timestamps preserve seconds and calendar dates for journeys that cross midnight. A future weather join should use the event's calendar date and time after aligning time zones. The operating day may differ from the calendar date.

## Dimension Tables

### Operator Dimension

`dim_operator` uses a generated `operator_key` and retains `operator_id` as a unique business key. In the 13 December 2026 export, 52 operator IDs mapped to 46 distinct combinations of abbreviation and name. Grouping by those labels alone would merge distinct operator IDs.

### Stop Dimension

`dim_stop` uses a generated `stop_key` and retains `stop_id` as a unique business key. A source code can identify a platform. Station-level reporting will require a verified mapping between stop codes and stations.

The `swiss_location_id` column allows NULL because 14,719 of the 168,230 railway records in the initial export lacked a Swiss Location ID.

### Line Dimension

The [functional dependency analysis](../sql/06_dimension_analysis.sql) showed that several operators use the same technical line ID. The following combinations appeared on 13 December 2026.

| operator_id | line_id | line_name | train_type |
|---|---|---|---|
| 85:11 | 100 | ICE | ICE |
| 85:47 | 100 | S60 | S |
| 85:93 | 100 | R40 | R |

Joining on `line_id = '100'` alone would match all three rows for a single event. Within this export, each pair of `operator_id` and `line_id` mapped to one public label and one train type.

Expanding the sample to 1,098,699 source rows from 13–18 December 2026 revealed 13 operator and line ID pairs with multiple labels. Ten also had multiple train types. None of these conflicts occurred within a single operating day. For example, operator `80:8006D6` reported ID `22971` as RE87 on 15 December, RE20 on 16–17 December and RE87 again on 18 December.

Each row in `dim_line` represents an observed combination of `operator_id`, `line_id`, `line_name` and `train_type`. A unique index enforces this grain. The fact load matches all four fields to obtain `line_key`. A returning combination reuses its existing key. This preserves the label reported for each event without assuming that a change in label represents a permanent change to a physical route.

The current pipeline accepts rail records only, so `transport_type` is constant. Revisit the key before adding other modes. See [dimension loading](dimension_loading.md) for the loading rules.

### Date Dimension

`dim_date` uses the calendar date as its natural primary key. Calendar attributes support monthly, quarterly and weekday comparisons. Weekly reports should group by `iso_year` and `iso_week` together because the ISO week year can differ from the calendar year around New Year.

### Time Dimension

`dim_time` is designed for 1,440 rows, one per minute of the day. The key counts minutes since midnight.

```text
time_key = 60 * hour_of_day + minute_of_hour
```

For example, 08:15 corresponds to key 495. A train scheduled to arrive at 08:15 and depart at 08:17 references keys 495 and 497. Joining the same table under two aliases makes it a role-playing dimension.

## Design Decisions

### Star Schema vs. Snowflake Schema

The star schema keeps common reporting queries simple. For example, a single join to the date dimension provides month, quarter and weekday. Normalising these attributes into separate lookup tables would add joins while saving little space in a small calendar.

### Surrogate Keys vs. Natural Keys

Generated keys identify operators, stops and lines. The fact table also uses a generated event key. Source identifiers remain available for matching incoming records. Dates and minute slots have stable, directly computable keys.

### Degenerate Dimensions

The fact table keeps `trip_id` as a degenerate dimension. Grouping by operating day and trip ID supports journey-level analysis without an extra join. A separate trip dimension could become useful if the warehouse adds descriptors such as origin and destination.

### Measure Granularity

The [staging view](staging.md) calculates signed delays in seconds. Negative values represent early arrivals or departures. NULL indicates that an event did not qualify for measurement.

The project defines a punctual arrival as a measured arrival with a delay below 180 seconds. Reports should divide the number of punctual arrivals by all measured arrivals in the selected group. Return NULL when the denominator is zero. Computing the ratio from event counts gives each measured arrival equal weight.

### Stop Event Identity

The [initial exploration](data_exploration.md) identified journeys that visit the same stop twice. The event business key therefore includes the scheduled time of each visit. The scheduled arrival takes precedence. If it is missing, the scheduled departure supplies the event time while the arrival time key and arrival delay remain NULL.

| Layer | Columns used to identify a stop event |
|---|---|
| Staging | `operational_date`, `trip_id`, `stop_id`, `scheduled_event_time` |
| Fact table | `operational_date`, `trip_id`, `stop_key`, `scheduled_event_time` |

The fact load resolves each source `stop_id` to a unique `dim_stop.stop_key`. The composite unique index `uq_stop_event` enforces the warehouse combination. The generated `event_key` serves as the primary key.

### Validation Before Fact Loading

The [duplicate investigation](../sql/09a_investigate_duplicates.sql) identified 77 excess rows across three THURBO S1 journeys on 18 December 2026. All 77 were already present in the raw table. The [deduplicated view](../sql/09b_deduplicate_railway.sql) removes exact copies across all staging columns. It preserves rows that share a business key but differ in other attributes so that conflicts remain detectable.

| Check across 13–18 December 2026 | Result |
|---|---:|
| Raw rows | 1,098,699 |
| Staging rows | 1,098,699 |
| Distinct staging events | 1,098,622 |
| Incomplete or repeated business keys after deduplication | 0 |
| Rows after operator, stop, line and date lookups | 1,098,622 |
| Missing operator, stop, line or date matches | 0 |

All four lookups preserved the event count. These checks establish the expected input for the initial fact load. Repeat them for new operating days and verify the loaded facts separately.

### Fact Table Constraints

PostgreSQL generates both minute keys from their respective scheduled timestamps. A missing timestamp yields a NULL key. The generated event time must be present, so every row requires at least one scheduled timestamp. Omit these three generated columns and the identity key from the fact load.

All six foreign keys restrict deletion of referenced dimension rows. The load must still check that the operator and line belong together. Each measurement flag follows the eligibility rules in staging. For eligible events, the stored signed delay must equal the reported timestamp minus the scheduled timestamp in whole seconds. Other events require a NULL delay.
