-- ============================================================
-- Reporting layer
-- Centralise data quality rules and KPI eligibility criteria.
-- ============================================================

CREATE SCHEMA IF NOT EXISTS reporting;


-- ============================================================
-- Stop event reporting view
-- Preserve all fact records and flag suspected date anomalies.
-- ============================================================

CREATE OR REPLACE VIEW reporting.v_stop_events AS

WITH quality_flags AS (
    SELECT
        f.*,

        -- Detect suspected one-day timestamp offsets.
        (
            f.is_measured_arrival
            AND f.arrival_delay_seconds BETWEEN -90000 AND -82800
            AND f.reported_arrival::DATE
                = f.scheduled_arrival::DATE - 1
        ) IS TRUE AS has_arrival_date_anomaly,

        (
            f.is_measured_departure
            AND f.departure_delay_seconds BETWEEN -90000 AND -82800
            AND f.reported_departure::DATE
                = f.scheduled_departure::DATE - 1
        ) IS TRUE AS has_departure_date_anomaly

    FROM analytics.fact_stop_events AS f
),

eligible_events AS (
    SELECT
        q.*,

        -- Eligible measurements for analytical reporting.
        q.is_measured_arrival
            AND NOT q.has_arrival_date_anomaly
            AS is_valid_arrival,

        q.is_measured_departure
            AND NOT q.has_departure_date_anomaly
            AS is_valid_departure

    FROM quality_flags AS q
)

SELECT
    e.*,

    -- Punctuality classification.
    CASE
        WHEN e.is_valid_arrival
        THEN e.arrival_delay_seconds < 180
    END AS is_punctual_arrival,

    -- Delay measures for analytical aggregation.
    CASE
        WHEN e.is_valid_arrival
        THEN e.arrival_delay_seconds
    END AS valid_arrival_delay_seconds,

    CASE
        WHEN e.is_valid_departure
        THEN e.departure_delay_seconds
    END AS valid_departure_delay_seconds

FROM eligible_events AS e;