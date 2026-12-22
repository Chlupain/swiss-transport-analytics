-- Railway fact validation. Run after 10_load_facts.sql.

-- 1. Reconcile row counts across pipeline layers.
SELECT
    (SELECT COUNT(*) FROM raw.railway) AS raw_events,
    (SELECT COUNT(*) FROM staging.railway) AS staging_events,
    (SELECT COUNT(*) FROM staging.railway_deduplicated) AS deduplicated_events,
    (SELECT COUNT(*) FROM analytics.fact_stop_events) AS fact_events;

-- 2. Check for duplicate event business keys.
SELECT operational_date, trip_id, stop_key, scheduled_event_time, COUNT(*) AS events
FROM analytics.fact_stop_events
GROUP BY operational_date, trip_id, stop_key, scheduled_event_time
HAVING COUNT(*) > 1;

-- 3. Check that the selected line belongs to the event's operator.
SELECT
    f.event_key, f.operational_date, f.trip_id, f.line_key,
    o.operator_id AS event_operator_id,
    l.operator_id AS line_operator_id
FROM analytics.fact_stop_events AS f
JOIN analytics.dim_operator AS o ON f.operator_key = o.operator_key
JOIN analytics.dim_line AS l ON f.line_key = l.line_key
WHERE o.operator_id IS DISTINCT FROM l.operator_id;

-- 4. Use all stop events as the denominator, including journey endpoints.
SELECT
    COUNT(*) AS total_events,
    COUNT(*) FILTER (WHERE is_measured_arrival) AS measured_arrivals,
    COUNT(*) FILTER (WHERE is_measured_departure) AS measured_departures,
    COUNT(*) FILTER (WHERE is_cancelled) AS cancelled_events,
    COUNT(*) FILTER (WHERE is_pass_through) AS pass_through_events,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE is_measured_arrival) / NULLIF(COUNT(*), 0),
        2
    ) AS arrival_coverage_pct,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE is_measured_departure) / NULLIF(COUNT(*), 0),
        2
    ) AS departure_coverage_pct
FROM analytics.fact_stop_events;

-- 5. Profile signed arrival delays in seconds, retaining extreme observations.
SELECT
    MIN(arrival_delay_seconds) AS min_delay_seconds,
    MAX(arrival_delay_seconds) AS max_delay_seconds,
    ROUND(AVG(arrival_delay_seconds), 2) AS avg_delay_seconds,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY arrival_delay_seconds) AS median_delay_seconds,
    PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY arrival_delay_seconds) AS p95_delay_seconds,
    PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY arrival_delay_seconds) AS p99_delay_seconds
FROM analytics.fact_stop_events
WHERE is_measured_arrival;

-- 6. Inspect both tails. The one-hour threshold is for review only.
SELECT
    f.operational_date, f.trip_id, o.operator_id, s.stop_id, s.stop_name,
    f.scheduled_arrival, f.reported_arrival, f.arrival_status,
    f.arrival_delay_seconds,
    COUNT(*) OVER () AS events_for_review
FROM analytics.fact_stop_events AS f
JOIN analytics.dim_stop AS s ON f.stop_key = s.stop_key
JOIN analytics.dim_operator AS o ON f.operator_key = o.operator_key
WHERE f.is_measured_arrival
  AND ABS(f.arrival_delay_seconds) >= 3600
ORDER BY ABS(f.arrival_delay_seconds) DESC, f.event_key
LIMIT 20;
