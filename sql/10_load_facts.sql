-- ============================================================
-- Fact table load
-- Resolve dimension keys and load deduplicated stop events.
-- Skip existing events to support idempotent execution.
-- ============================================================

BEGIN;

INSERT INTO analytics.fact_stop_events (
    operational_date,
    operator_key,
    stop_key,
    line_key,

    trip_id,
    circulation_id,
    scheduled_arrival,
    reported_arrival,
    scheduled_departure,
    reported_departure,
    arrival_delay_seconds,
    departure_delay_seconds,
    arrival_status,
    departure_status,
    is_cancelled,
    is_additional_trip,
    is_pass_through,
    is_measured_arrival,
    is_measured_departure
)

SELECT
    d.calendar_date AS operational_date,
    o.operator_key,
    s.stop_key,
    l.line_key,

    r.trip_id,
    r.circulation_id,
    r.scheduled_arrival,
    r.reported_arrival,
    r.scheduled_departure,
    r.reported_departure,
    r.arrival_delay_seconds,
    r.departure_delay_seconds,
    r.arrival_status,
    r.departure_status,
    r.is_cancelled,
    r.is_additional_trip,
    r.is_pass_through,
    r.is_measured_arrival,
    r.is_measured_departure

FROM staging.railway_deduplicated AS r

JOIN analytics.dim_operator AS o
    ON r.operator_id = o.operator_id

JOIN analytics.dim_stop AS s
    ON r.stop_id = s.stop_id

JOIN analytics.dim_line AS l
    ON r.operator_id = l.operator_id
    AND r.line_id = l.line_id
    AND r.line_name = l.line_name
    AND r.train_type = l.train_type

JOIN analytics.dim_date AS d
    ON r.operational_date = d.calendar_date

ON CONFLICT (
    operational_date,
    trip_id,
    stop_key,
    scheduled_event_time
)
DO NOTHING;

COMMIT;