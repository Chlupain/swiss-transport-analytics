# Dimension Loading

Run [the dimension load](../sql/09_load_dimensions.sql) after importing daily exports and applying the [dimension definitions](../sql/07_create_dimensions.sql). The load reads the current contents of the staging view and writes changes to the warehouse. It scans all available days, even when only one new file has arrived.

## Static dimensions

The calendar covers 1 January 2020 through 31 December 2030 (4,018 days). The time dimension covers all 1,440 minutes of a day. Both use generated series and skip existing keys. Changes to time bands require an explicit update of existing rows.

## Source dimensions

| Dimension | Match columns | Behaviour on reload |
|---|---|---|
| Operator | operator_id | Update changed names and abbreviations from the latest operating day. |
| Stop | stop_id | Select the latest known name and latest available SLOID independently. Preserve an existing SLOID if no replacement is available. |
| Line | operator_id, line_id, line_name, train_type | Insert new combinations and reuse existing surrogate keys. |

Operator and stop updates follow SCD Type 1. Historical reports use current names. The line lookup preserves the label and train type observed for each event. No validity intervals are inferred from the exports.

## Evidence from 13–18 December 2026

The six daily exports contained 1,098,699 train events. The refreshed dimensions contained 54 operator IDs and 2,281 stop codes.

| Stop code prefix | Stop codes | With SLOID | Without SLOID |
|---|---:|---:|---:|
| 85 | 1,685 | 1,685 | 0 |
| Other numeric prefixes | 596 | 0 | 596 |
| Total | 2,281 | 1,685 | 596 |

The prefix describes the source code. Geographic classification requires verified location data. At event level, 103,083 records lacked a SLOID. A stop can appear many times, so event coverage and stop coverage answer different questions.

The [dependency checks](../sql/06_dimension_analysis.sql) identified 13 operator and line ID pairs with different labels across days. For operator 85:11, line ID 14391 appeared as S31 (type S) on 14–17 December and SN (type SN) on 18 December. Overwriting the earlier label would change historical train type totals.

## Checks before loading facts

1. Run the dimension load twice with unchanged sources. The second line insert should add zero rows.
2. Check that every staging event resolves to exactly one line using all four match columns. For this sample expect 1,098,699 joined events and zero unmatched events.
3. Recheck the event key across all loaded days. Investigate missing or repeated keys before applying uniqueness constraints.
