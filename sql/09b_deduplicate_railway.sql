-- ============================================================
-- Deduplicated Railway Events
-- Remove exact duplicate records while preserving distinct
-- stop events and the original source data.
-- ============================================================

CREATE OR REPLACE VIEW staging.railway_deduplicated AS

SELECT DISTINCT *
FROM staging.railway;