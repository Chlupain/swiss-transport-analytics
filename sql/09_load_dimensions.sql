BEGIN;

-- ============================================================
-- Time dimension
-- Generate one record for each minute of the day.
-- ============================================================

INSERT INTO analytics.dim_time (
    time_key,
    time_of_day,
    hour_of_day,
    minute_of_hour,
    time_band
)
SELECT
    minute_index AS time_key,

    TIME '00:00:00'
        + minute_index * INTERVAL '1 minute' AS time_of_day,

    minute_index / 60 AS hour_of_day,

    minute_index % 60 AS minute_of_hour,

    CASE
        WHEN minute_index / 60 BETWEEN 6 AND 9
            THEN 'Morning peak'
        WHEN minute_index / 60 BETWEEN 10 AND 15
            THEN 'Daytime'
        WHEN minute_index / 60 BETWEEN 16 AND 19
            THEN 'Evening peak'
        ELSE 'Night'
    END AS time_band

FROM GENERATE_SERIES(0, 1439) AS t(minute_index)
ON CONFLICT (time_key) DO NOTHING;


-- ============================================================
-- Date dimension
-- Generate a continuous calendar from 2020 through 2030.
-- ============================================================

INSERT INTO analytics.dim_date (
    calendar_date,
    calendar_year,
    iso_year,
    quarter,
    month,
    day_of_month,
    iso_week,
    iso_weekday,
    weekday_name,
    is_weekend
)
SELECT
    generated_date::DATE AS calendar_date,
    EXTRACT(YEAR FROM generated_date) AS calendar_year,
    EXTRACT(ISOYEAR FROM generated_date) AS iso_year,
    EXTRACT(QUARTER FROM generated_date) AS quarter,
    EXTRACT(MONTH FROM generated_date) AS month,
    EXTRACT(DAY FROM generated_date) AS day_of_month,
    EXTRACT(WEEK FROM generated_date) AS iso_week,
    EXTRACT(ISODOW FROM generated_date) AS iso_weekday,
    TO_CHAR(generated_date, 'FMDay') AS weekday_name,
    EXTRACT(ISODOW FROM generated_date) IN (6, 7) AS is_weekend

FROM GENERATE_SERIES(
    TIMESTAMP '2020-01-01',
    TIMESTAMP '2030-12-31',
    INTERVAL '1 day'
) AS t(generated_date)
ON CONFLICT (calendar_date) DO NOTHING;

-- ============================================================
-- Operator dimension
-- Apply SCD Type 1 updates using the latest available records.
-- ============================================================

INSERT INTO analytics.dim_operator AS target (
    operator_id,
    operator_abbreviation,
    operator_name
)
SELECT DISTINCT ON (operator_id)
    operator_id,
    operator_abbreviation,
    operator_name
FROM staging.railway
WHERE operator_id IS NOT NULL
ORDER BY
    operator_id,
    operational_date DESC NULLS LAST

ON CONFLICT (operator_id)
DO UPDATE SET
    operator_abbreviation = EXCLUDED.operator_abbreviation,
    operator_name = EXCLUDED.operator_name
WHERE
    target.operator_abbreviation IS DISTINCT FROM EXCLUDED.operator_abbreviation
    OR target.operator_name IS DISTINCT FROM EXCLUDED.operator_name;


-- ============================================================
-- Stop dimension
-- Apply SCD Type 1 updates while preserving known SLOIDs.
-- ============================================================

WITH latest_stops AS (
    SELECT DISTINCT ON (stop_id)
        stop_id,
        stop_name
    FROM staging.railway
    WHERE stop_id IS NOT NULL
      AND stop_name IS NOT NULL
    ORDER BY
        stop_id,
        operational_date DESC NULLS LAST,
        stop_name
),

latest_sloids AS (
    SELECT DISTINCT ON (stop_id)
        stop_id,
        swiss_location_id
    FROM staging.railway
    WHERE stop_id IS NOT NULL
      AND swiss_location_id IS NOT NULL
    ORDER BY
        stop_id,
        operational_date DESC NULLS LAST,
        swiss_location_id
)

INSERT INTO analytics.dim_stop AS target (
    stop_id,
    stop_name,
    swiss_location_id
)

SELECT
    s.stop_id,
    s.stop_name,
    sl.swiss_location_id
FROM latest_stops s
LEFT JOIN latest_sloids sl
    ON s.stop_id = sl.stop_id

ON CONFLICT (stop_id)
DO UPDATE SET
    stop_name = EXCLUDED.stop_name,
    swiss_location_id = COALESCE(
        EXCLUDED.swiss_location_id,
        target.swiss_location_id
    )
WHERE
    target.stop_name IS DISTINCT FROM EXCLUDED.stop_name
    OR (
        EXCLUDED.swiss_location_id IS NOT NULL
        AND target.swiss_location_id
            IS DISTINCT FROM EXCLUDED.swiss_location_id
    );

-- ============================================================
-- Line dimension
-- Preserve distinct service classifications across operating
-- days using a composite business key.
-- ============================================================

INSERT INTO analytics.dim_line (
    operator_id,
    line_id,
    line_name,
    train_type,
    transport_type
)
SELECT DISTINCT
    operator_id,
    line_id,
    line_name,
    train_type,
    transport_type
FROM staging.railway
WHERE operator_id IS NOT NULL
    AND line_id IS NOT NULL
    AND line_name IS NOT NULL
    AND train_type IS NOT NULL
    AND transport_type IS NOT NULL

ON CONFLICT (
    operator_id,
    line_id,
    line_name,
    train_type
)
DO NOTHING;

COMMIT;