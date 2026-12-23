-- Operator performance across the full history in reporting.v_stop_events.
-- Run the view definition once before executing the two reports.

CREATE OR REPLACE VIEW reporting.v_operator_metrics AS
WITH metrics AS (
    SELECT
        o.operator_id,
        o.operator_abbreviation,
        o.operator_name,

        COUNT(*) AS total_events,
        COUNT(DISTINCT (e.operational_date, e.trip_id)) AS total_trips,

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
    JOIN analytics.dim_operator AS o
        ON e.operator_key = o.operator_key
    GROUP BY o.operator_id, o.operator_abbreviation, o.operator_name
)
SELECT
    m.*,
    100.0 * m.punctual_arrivals / NULLIF(m.valid_arrivals, 0) AS punctuality_pct,
    100.0 * m.valid_arrivals / NULLIF(m.expected_arrivals, 0)
        AS arrival_measurement_coverage_pct
FROM metrics AS m;

-- 1. Include every operator, even if it has no valid arrivals.
SELECT
    operator_id, operator_abbreviation, operator_name,
    total_trips, total_events, cancelled_events,
    expected_arrivals, measured_arrivals, arrival_anomalies,
    valid_arrivals, punctual_arrivals, delayed_arrivals,
    avg_delay_seconds, median_delay_seconds, p95_delay_seconds,
    ROUND(punctuality_pct, 2) AS punctuality_pct,
    ROUND(arrival_measurement_coverage_pct, 2) AS arrival_measurement_coverage_pct
FROM reporting.v_operator_metrics
ORDER BY total_trips DESC, operator_id;

-- 2. Benchmark all valid arrivals before filtering the ranking population.
WITH benchmarked AS (
    SELECT
        m.*,
        100.0 * SUM(punctual_arrivals) OVER ()
            / NULLIF(SUM(valid_arrivals) OVER (), 0) AS network_pct
    FROM reporting.v_operator_metrics AS m
),
ranked AS (
    SELECT
        b.*,
        ROW_NUMBER() OVER (ORDER BY punctuality_pct DESC, operator_id) AS row_num,
        RANK() OVER (ORDER BY punctuality_pct DESC) AS punctuality_rank,
        DENSE_RANK() OVER (ORDER BY punctuality_pct DESC) AS dense_rank_position
    FROM benchmarked AS b
    WHERE valid_arrivals >= 1000
      AND arrival_measurement_coverage_pct >= 80
)
SELECT
    operator_id, operator_abbreviation, operator_name,
    total_trips, valid_arrivals,
    ROUND(arrival_measurement_coverage_pct, 2) AS arrival_measurement_coverage_pct,
    ROUND(punctuality_pct, 2) AS punctuality_pct,
    ROUND(network_pct, 2) AS network_punctuality_pct,
    ROUND(punctuality_pct - network_pct, 2) AS difference_pp,
    row_num, punctuality_rank, dense_rank_position
FROM ranked
ORDER BY row_num;
