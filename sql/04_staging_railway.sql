CREATE OR REPLACE VIEW staging.railway AS
WITH typed_data AS (
    SELECT
        TO_DATE(NULLIF(TRIM(betriebstag), ''), 'DD.MM.YYYY') AS operational_date,
        NULLIF(TRIM(fahrt_bezeichner), '') AS trip_id,
        NULLIF(TRIM(betreiber_id), '') AS operator_id,
        NULLIF(TRIM(betreiber_abk), '') AS operator_abbreviation,
        NULLIF(TRIM(betreiber_name), '') AS operator_name,
        LOWER(NULLIF(TRIM(produkt_id), '')) AS transport_type,
        NULLIF(TRIM(linien_id), '') AS line_id,
        NULLIF(TRIM(linien_text), '') AS line_name,
        NULLIF(TRIM(umlauf_id), '') AS circulation_id,
        NULLIF(TRIM(verkehrsmittel_text), '') AS train_type,
        NULLIF(TRIM(zusatzfahrt_tf), '')::boolean AS is_additional_trip,
        NULLIF(TRIM(faellt_aus_tf), '')::boolean AS is_cancelled,
        NULLIF(TRIM(bpuic), '') AS stop_id,
        NULLIF(TRIM(haltestellen_name), '') AS stop_name,

        -- Since not every date has the same format
        TO_DATE(LEFT(NULLIF(TRIM(ankunftszeit), ''), 10), 'DD.MM.YYYY')
            + SUBSTRING(NULLIF(TRIM(ankunftszeit), '') FROM 12)::time AS scheduled_arrival,
        TO_DATE(LEFT(NULLIF(TRIM(an_prognose), ''), 10), 'DD.MM.YYYY')
            + SUBSTRING(NULLIF(TRIM(an_prognose), '') FROM 12)::time AS reported_arrival,
        UPPER(NULLIF(TRIM(an_prognose_status), '')) AS arrival_status,
        TO_DATE(LEFT(NULLIF(TRIM(abfahrtszeit), ''), 10), 'DD.MM.YYYY')
            + SUBSTRING(NULLIF(TRIM(abfahrtszeit), '') FROM 12)::time AS scheduled_departure,
        TO_DATE(LEFT(NULLIF(TRIM(ab_prognose), ''), 10), 'DD.MM.YYYY')
            + SUBSTRING(NULLIF(TRIM(ab_prognose), '') FROM 12)::time AS reported_departure,
        UPPER(NULLIF(TRIM(ab_prognose_status), '')) AS departure_status,
        NULLIF(TRIM(durchfahrt_tf), '')::boolean AS is_pass_through,
        NULLIF(TRIM(sloid), '') AS swiss_location_id
    FROM raw.railway
),
classified AS (
    SELECT
        t.*,
        (is_cancelled IS FALSE AND is_pass_through IS FALSE
            AND scheduled_arrival IS NOT NULL AND reported_arrival IS NOT NULL
            AND arrival_status = 'REAL') IS TRUE AS is_measured_arrival,
        (is_cancelled IS FALSE AND is_pass_through IS FALSE
            AND scheduled_departure IS NOT NULL AND reported_departure IS NOT NULL
            AND departure_status = 'REAL') IS TRUE AS is_measured_departure
    FROM typed_data AS t
)
SELECT
    operational_date, trip_id, operator_id, operator_abbreviation, operator_name,
    transport_type, line_id, line_name, circulation_id, train_type,
    is_additional_trip, is_cancelled, stop_id, stop_name,
    scheduled_arrival, reported_arrival, arrival_status,
    scheduled_departure, reported_departure, departure_status,
    is_pass_through, swiss_location_id,
    COALESCE(scheduled_arrival, scheduled_departure) AS scheduled_event_time,
    CASE WHEN is_measured_arrival THEN
        EXTRACT(EPOCH FROM (reported_arrival - scheduled_arrival))
    END AS arrival_delay_seconds,
    CASE WHEN is_measured_departure THEN
        EXTRACT(EPOCH FROM (reported_departure - scheduled_departure))
    END AS departure_delay_seconds,
    is_measured_arrival,
    is_measured_departure
FROM classified;
