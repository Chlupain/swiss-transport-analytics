-- One record per stop event, including repeated visits on the same trip.
BEGIN;

CREATE TABLE IF NOT EXISTS analytics.fact_stop_events (
    event_key BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    operational_date DATE NOT NULL,
    operator_key INTEGER NOT NULL,
    stop_key INTEGER NOT NULL,
    line_key INTEGER NOT NULL,

    trip_id TEXT NOT NULL,
    circulation_id TEXT,

    scheduled_arrival TIMESTAMP,
    reported_arrival TIMESTAMP,
    scheduled_departure TIMESTAMP,
    reported_departure TIMESTAMP,

    scheduled_event_time TIMESTAMP GENERATED ALWAYS AS (
        COALESCE(scheduled_arrival, scheduled_departure)
    ) STORED NOT NULL,

    scheduled_arrival_time_key SMALLINT GENERATED ALWAYS AS (
        EXTRACT(HOUR FROM scheduled_arrival)::integer * 60
        + EXTRACT(MINUTE FROM scheduled_arrival)::integer
    ) STORED,
    scheduled_departure_time_key SMALLINT GENERATED ALWAYS AS (
        EXTRACT(HOUR FROM scheduled_departure)::integer * 60
        + EXTRACT(MINUTE FROM scheduled_departure)::integer
    ) STORED,

    arrival_delay_seconds INTEGER,
    departure_delay_seconds INTEGER,

    arrival_status TEXT,
    departure_status TEXT,
    is_cancelled BOOLEAN,
    is_additional_trip BOOLEAN,
    is_pass_through BOOLEAN,
    is_measured_arrival BOOLEAN NOT NULL,
    is_measured_departure BOOLEAN NOT NULL,

    CONSTRAINT fk_event_date FOREIGN KEY (operational_date)
        REFERENCES analytics.dim_date (calendar_date) ON DELETE RESTRICT,
    CONSTRAINT fk_event_operator FOREIGN KEY (operator_key)
        REFERENCES analytics.dim_operator (operator_key) ON DELETE RESTRICT,
    CONSTRAINT fk_event_stop FOREIGN KEY (stop_key)
        REFERENCES analytics.dim_stop (stop_key) ON DELETE RESTRICT,
    CONSTRAINT fk_event_line FOREIGN KEY (line_key)
        REFERENCES analytics.dim_line (line_key) ON DELETE RESTRICT,
    CONSTRAINT fk_event_arrival_time FOREIGN KEY (scheduled_arrival_time_key)
        REFERENCES analytics.dim_time (time_key) ON DELETE RESTRICT,
    CONSTRAINT fk_event_departure_time FOREIGN KEY (scheduled_departure_time_key)
        REFERENCES analytics.dim_time (time_key) ON DELETE RESTRICT,


    CONSTRAINT chk_arrival_eligibility CHECK (
        is_measured_arrival = ((
            is_cancelled IS FALSE AND is_pass_through IS FALSE
            AND scheduled_arrival IS NOT NULL AND reported_arrival IS NOT NULL
            AND arrival_status = 'REAL'
        ) IS TRUE)
    ),
    CONSTRAINT chk_departure_eligibility CHECK (
        is_measured_departure = ((
            is_cancelled IS FALSE AND is_pass_through IS FALSE
            AND scheduled_departure IS NOT NULL AND reported_departure IS NOT NULL
            AND departure_status = 'REAL'
        ) IS TRUE)
    ),
    CONSTRAINT chk_arrival_delay CHECK (
        is_measured_arrival = (arrival_delay_seconds IS NOT NULL)
        AND (NOT is_measured_arrival OR
             arrival_delay_seconds = EXTRACT(EPOCH FROM (reported_arrival - scheduled_arrival)))
    ),
    CONSTRAINT chk_departure_delay CHECK (
        is_measured_departure = (departure_delay_seconds IS NOT NULL)
        AND (NOT is_measured_departure OR
             departure_delay_seconds = EXTRACT(EPOCH FROM (reported_departure - scheduled_departure)))
    )
);

-- Enforce uniqueness of recorded stop events after
-- exact duplicate removal in the staging layer.

CREATE UNIQUE INDEX IF NOT EXISTS uq_stop_event
ON analytics.fact_stop_events (
    operational_date,
    trip_id,
    stop_key,
    scheduled_event_time
);

-- Candidate business key. Validate across several operating days before enabling.
-- ALTER TABLE analytics.fact_stop_events
--     ADD CONSTRAINT uq_stop_event
--     UNIQUE (operational_date, trip_id, stop_key, scheduled_event_time);

COMMIT;
