BEGIN;

CREATE SCHEMA IF NOT EXISTS raw;
CREATE SCHEMA IF NOT EXISTS staging;
CREATE SCHEMA IF NOT EXISTS analytics;
CREATE SCHEMA IF NOT EXISTS reporting;

-- Preserve the 22 source fields in CSV order. Parse values in staging.
CREATE TABLE IF NOT EXISTS raw.railway (
    betriebstag text,
    fahrt_bezeichner text,
    betreiber_id text,
    betreiber_abk text,
    betreiber_name text,
    produkt_id text,
    linien_id text,
    linien_text text,
    umlauf_id text,
    verkehrsmittel_text text,
    zusatzfahrt_tf text,
    faellt_aus_tf text,
    bpuic text,
    haltestellen_name text,
    ankunftszeit text,
    an_prognose text,
    an_prognose_status text,
    abfahrtszeit text,
    ab_prognose text,
    ab_prognose_status text,
    durchfahrt_tf text,
    sloid text
);

COMMIT;

SELECT current_database() AS database_name, count(*) AS source_columns
FROM information_schema.columns
WHERE table_schema = 'raw' AND table_name = 'railway';
