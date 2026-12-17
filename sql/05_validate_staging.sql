-- Inspect all loaded days. The two counts should match and should be positive.
SELECT (SELECT COUNT(*) FROM raw.railway) AS raw_rows,
       (SELECT COUNT(*) FROM staging.railway) AS staged_rows;

-- For 13.12.2026 expect 168230 rows and 133433 REAL arrival statuses.
-- Measured counts can be smaller. Both error counts should be zero.
SELECT operational_date,
       COUNT(*) AS events,
       COUNT(*) FILTER (WHERE arrival_status = 'REAL') AS real_arrival_status,
       COUNT(*) FILTER (WHERE is_measured_arrival) AS measured_arrivals,
       COUNT(*) FILTER (WHERE is_measured_departure) AS measured_departures,
       COUNT(*) FILTER (WHERE is_measured_arrival IS DISTINCT FROM
           (arrival_delay_seconds IS NOT NULL)
           OR is_measured_departure IS DISTINCT FROM
           (departure_delay_seconds IS NOT NULL)) AS flag_delay_mismatches,
       COUNT(*) FILTER (WHERE (is_cancelled IS NOT FALSE OR is_pass_through IS NOT FALSE)
           AND (arrival_delay_seconds IS NOT NULL OR departure_delay_seconds IS NOT NULL))
           AS excluded_with_delay
FROM staging.railway
GROUP BY operational_date
ORDER BY operational_date;

-- Review any returned groups before enforcing this candidate key. Should return nothing.
SELECT operational_date, trip_id, stop_id, scheduled_event_time, COUNT(*) AS events
FROM staging.railway
GROUP BY operational_date, trip_id, stop_id, scheduled_event_time
HAVING COUNT(*) > 1 OR operational_date IS NULL OR trip_id IS NULL
    OR stop_id IS NULL OR scheduled_event_time IS NULL
ORDER BY operational_date, trip_id, scheduled_event_time;

-- Check the arithmetic manually, including early arrivals.
SELECT trip_id, stop_name, scheduled_arrival, reported_arrival, arrival_delay_seconds
FROM staging.railway
WHERE is_measured_arrival AND arrival_delay_seconds < 0
LIMIT 10;
