-- Network performance | Run after 12_create_reporting_layer.sql.

-- 1. Network performance across all loaded operating days.
WITH metrics AS (
    SELECT
        MIN(e.operational_date) AS first_operating_day,
        MAX(e.operational_date) AS last_operating_day,
        COUNT(DISTINCT e.operational_date) AS total_operating_days,
        COUNT(*) AS total_events,
        COUNT(DISTINCT (e.operational_date, e.trip_id)) AS total_trips,
        COUNT(DISTINCT e.operator_key) AS total_operators,
        COUNT(DISTINCT e.stop_key) AS total_stops,
        COUNT(*) FILTER (WHERE e.is_cancelled) AS cancelled_events,

        COUNT(*) FILTER (
            WHERE e.scheduled_arrival IS NOT NULL
              AND e.is_cancelled IS FALSE
              AND e.is_pass_through IS FALSE
        ) AS expected_arrivals,
        COUNT(*) FILTER (WHERE e.is_measured_arrival) AS measured_arrivals,
        COUNT(*) FILTER (WHERE e.has_arrival_date_anomaly) AS arrival_anomalies,
        COUNT(*) FILTER (WHERE e.is_valid_arrival) AS valid_arrivals,
        COUNT(*) FILTER (WHERE e.is_punctual_arrival) AS punctual_arrivals,
        COUNT(*) FILTER (WHERE e.is_punctual_arrival IS FALSE) AS delayed_arrivals,

        ROUND(AVG(e.valid_arrival_delay_seconds), 2) AS avg_delay_seconds,
        PERCENTILE_CONT(0.50) WITHIN GROUP (
            ORDER BY e.valid_arrival_delay_seconds
        ) AS median_delay_seconds,
        PERCENTILE_CONT(0.95) WITHIN GROUP (
            ORDER BY e.valid_arrival_delay_seconds
        ) AS p95_delay_seconds
    FROM reporting.v_stop_events AS e
)
SELECT
    m.*,
    ROUND(
        100.0 * m.punctual_arrivals / NULLIF(m.valid_arrivals, 0), 2
    ) AS punctuality_pct,
    ROUND(
        100.0 * m.valid_arrivals / NULLIF(m.expected_arrivals, 0), 2
    ) AS arrival_measurement_coverage_pct
FROM metrics AS m;

-- 2. Daily performance by operating day.
WITH metrics AS (
    SELECT
        e.operational_date,
        d.weekday_name,
        d.is_weekend,
        COUNT(*) AS total_events,
        COUNT(DISTINCT (e.operational_date, e.trip_id)) AS total_trips,
        COUNT(DISTINCT e.operator_key) AS total_operators,
        COUNT(DISTINCT e.stop_key) AS total_stops,
        COUNT(*) FILTER (WHERE e.is_cancelled) AS cancelled_events,

        COUNT(*) FILTER (
            WHERE e.scheduled_arrival IS NOT NULL
              AND e.is_cancelled IS FALSE
              AND e.is_pass_through IS FALSE
        ) AS expected_arrivals,
        COUNT(*) FILTER (WHERE e.is_measured_arrival) AS measured_arrivals,
        COUNT(*) FILTER (WHERE e.has_arrival_date_anomaly) AS arrival_anomalies,
        COUNT(*) FILTER (WHERE e.is_valid_arrival) AS valid_arrivals,
        COUNT(*) FILTER (WHERE e.is_punctual_arrival) AS punctual_arrivals,
        COUNT(*) FILTER (WHERE e.is_punctual_arrival IS FALSE) AS delayed_arrivals,

        ROUND(AVG(e.valid_arrival_delay_seconds), 2) AS avg_delay_seconds,
        PERCENTILE_CONT(0.50) WITHIN GROUP (
            ORDER BY e.valid_arrival_delay_seconds
        ) AS median_delay_seconds,
        PERCENTILE_CONT(0.95) WITHIN GROUP (
            ORDER BY e.valid_arrival_delay_seconds
        ) AS p95_delay_seconds
    FROM reporting.v_stop_events AS e
    JOIN analytics.dim_date AS d ON d.calendar_date = e.operational_date
    GROUP BY e.operational_date, d.weekday_name, d.is_weekend
)
SELECT
    m.*,
    ROUND(
        100.0 * m.punctual_arrivals / NULLIF(m.valid_arrivals, 0), 2
    ) AS punctuality_pct,
    ROUND(
        100.0 * m.valid_arrivals / NULLIF(m.expected_arrivals, 0), 2
    ) AS arrival_measurement_coverage_pct
FROM metrics AS m
ORDER BY m.operational_date;

-- 3. Classify journeys by the cancellation flags on their observed events.
WITH trip_summary AS (
    SELECT
        operational_date,
        trip_id,
        COUNT(*) AS total_events,
        COUNT(*) FILTER (WHERE is_cancelled) AS cancelled_events,
        COUNT(*) FILTER (WHERE is_cancelled IS NULL) AS unknown_events
    FROM reporting.v_stop_events
    GROUP BY operational_date, trip_id
)
SELECT
    COUNT(*) AS total_trips,
    COUNT(*) FILTER (
        WHERE cancelled_events = 0 AND unknown_events = 0
    ) AS operated_trips,
    COUNT(*) FILTER (
        WHERE cancelled_events > 0
          AND cancelled_events < total_events
          AND unknown_events = 0
    ) AS partially_cancelled_trips,
    COUNT(*) FILTER (WHERE cancelled_events = total_events) AS fully_cancelled_trips,
    COUNT(*) FILTER (WHERE unknown_events > 0) AS unclassified_trips,
    COUNT(*) FILTER (WHERE cancelled_events > 0) AS affected_trips,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE cancelled_events > 0)
        / NULLIF(COUNT(*), 0), 2
    ) AS affected_trips_pct
FROM trip_summary;
