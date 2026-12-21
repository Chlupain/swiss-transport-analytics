-- Inspect a single duplicated stop event.

SELECT *
FROM staging.railway
WHERE operational_date = DATE '2026-12-18'
    AND trip_id = 'ch:1:sjyid:100046:11117-001'
    AND stop_id = '8503424'
    AND scheduled_event_time =
        TIMESTAMP '2026-12-18 07:43:00';

-- Determine the number of exact duplicate records.

SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT r) AS distinct_records,
    COUNT(*) - COUNT(DISTINCT r) AS exact_duplicates
FROM staging.railway AS r;

-- Identify journeys affected by duplicate stop events.

WITH duplicate_events AS (
    SELECT
        operational_date,
        trip_id,
        stop_id,
        scheduled_event_time,
        COUNT(*) AS event_count

    FROM staging.railway

    GROUP BY
        operational_date,
        trip_id,
        stop_id,
        scheduled_event_time

    HAVING COUNT(*) > 1
)

SELECT
    operational_date,
    trip_id,
    COUNT(*) AS duplicate_groups,
    SUM(event_count) AS affected_records,
    SUM(event_count - 1) AS excess_records

FROM duplicate_events

GROUP BY
    operational_date,
    trip_id

ORDER BY duplicate_groups DESC;

-- Inspect operators and service classifications
-- of the affected journeys.

SELECT
    trip_id,
    operator_id,
    operator_name,
    line_id,
    line_name,
    train_type,
    COUNT(*) AS records

FROM staging.railway

WHERE operational_date = DATE '2026-12-18'
    AND trip_id IN (
        'ch:1:sjyid:100046:11117-001',
        'ch:1:sjyid:100046:11118-001',
        'ch:1:sjyid:100046:11119-001'
    )

GROUP BY
    trip_id,
    operator_id,
    operator_name,
    line_id,
    line_name,
    train_type

ORDER BY trip_id;

-- Check whether exact duplicates already exist
-- in the raw source records.

SELECT
    fahrt_bezeichner,

    COUNT(*) AS total_records,

    COUNT(DISTINCT r) AS distinct_records,

    COUNT(*) - COUNT(DISTINCT r) AS exact_duplicates

FROM raw.railway AS r

WHERE betriebstag = '18.12.2026'
    AND fahrt_bezeichner IN (
        'ch:1:sjyid:100046:11117-001',
        'ch:1:sjyid:100046:11118-001',
        'ch:1:sjyid:100046:11119-001'
    )

GROUP BY fahrt_bezeichner

ORDER BY fahrt_bezeichner;