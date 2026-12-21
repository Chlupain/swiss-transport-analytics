-- Create dimension tables for the railway data warehouse.
-- Each dimension is directly referenced by the stop event fact table.

BEGIN;

-- ============================================================
-- Operator dimension
-- ============================================================

CREATE TABLE IF NOT EXISTS analytics.dim_operator (
    operator_key INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    operator_id TEXT NOT NULL UNIQUE,
    operator_abbreviation TEXT,
    operator_name TEXT NOT NULL
);


-- ============================================================
-- Stop dimension
-- Swiss Location IDs are optional due to incomplete source data.
-- ============================================================

CREATE TABLE IF NOT EXISTS analytics.dim_stop (
    stop_key INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    stop_id TEXT NOT NULL UNIQUE,
    stop_name TEXT NOT NULL,
    swiss_location_id TEXT
);


-- ============================================================
-- Line dimension
-- The technical line ID can be shared across operators.
-- ============================================================

CREATE TABLE IF NOT EXISTS analytics.dim_line (
    line_key INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    operator_id TEXT NOT NULL,
    line_id TEXT NOT NULL,
    line_name TEXT NOT NULL,
    train_type TEXT NOT NULL,
    transport_type TEXT NOT NULL
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_line_service
ON analytics.dim_line (
    operator_id,
    line_id,
    line_name,
    train_type
);

-- ============================================================
-- Date dimension
-- Calendar attributes are validated against the source date.
-- ============================================================

CREATE TABLE IF NOT EXISTS analytics.dim_date (
    calendar_date DATE PRIMARY KEY,
    calendar_year SMALLINT NOT NULL,
    iso_year SMALLINT NOT NULL,
    quarter SMALLINT NOT NULL,
    month SMALLINT NOT NULL,
    day_of_month SMALLINT NOT NULL,
    iso_week SMALLINT NOT NULL,
    iso_weekday SMALLINT NOT NULL,
    weekday_name TEXT NOT NULL,
    is_weekend BOOLEAN NOT NULL,

    CONSTRAINT chk_calendar_year
        CHECK (calendar_year = EXTRACT(YEAR FROM calendar_date)),

    CONSTRAINT chk_iso_year
        CHECK (iso_year = EXTRACT(ISOYEAR FROM calendar_date)),

    CONSTRAINT chk_quarter
        CHECK (quarter = EXTRACT(QUARTER FROM calendar_date)),

    CONSTRAINT chk_month
        CHECK (month = EXTRACT(MONTH FROM calendar_date)),

    CONSTRAINT chk_day_of_month
        CHECK (day_of_month = EXTRACT(DAY FROM calendar_date)),

    CONSTRAINT chk_iso_week
        CHECK (iso_week = EXTRACT(WEEK FROM calendar_date)),

    CONSTRAINT chk_iso_weekday
        CHECK (iso_weekday = EXTRACT(ISODOW FROM calendar_date)),

    CONSTRAINT chk_is_weekend
        CHECK (is_weekend = (iso_weekday IN (6, 7)))
);


-- ============================================================
-- Time dimension
-- One row per minute of the day.
-- The time key represents the number of minutes since midnight.
-- ============================================================

CREATE TABLE IF NOT EXISTS analytics.dim_time (
    time_key SMALLINT PRIMARY KEY
        CHECK (time_key BETWEEN 0 AND 1439),

    time_of_day TIME NOT NULL UNIQUE,

    hour_of_day SMALLINT NOT NULL
        CHECK (hour_of_day BETWEEN 0 AND 23),

    minute_of_hour SMALLINT NOT NULL
        CHECK (minute_of_hour BETWEEN 0 AND 59),

    time_band TEXT NOT NULL,

    CONSTRAINT chk_time_key
        CHECK (time_key = 60 * hour_of_day + minute_of_hour),

    CONSTRAINT chk_time_of_day
        CHECK (time_of_day = MAKE_TIME(hour_of_day, minute_of_hour, 0))
);

COMMIT;