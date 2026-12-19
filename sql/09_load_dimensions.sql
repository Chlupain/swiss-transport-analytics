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

COMMIT;