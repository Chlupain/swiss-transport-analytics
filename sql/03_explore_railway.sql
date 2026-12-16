--  Calculate each train types share of all recorded stop events.
SELECT 
    verkehrsmittel_text AS train_type, 
    COUNT(*) AS event_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS event_share_pct
FROM raw.railway
GROUP BY verkehrsmittel_text
ORDER BY event_count DESC, train_type;

-- Rank the ten busiest operator IDs by trip count.
-- Include the operating day because journey IDs may recur across days.
SELECT
    betreiber_id AS operator_id,
    STRING_AGG(
        DISTINCT betreiber_name,
        ' / ' ORDER BY betreiber_name
    ) AS operator_names,
    COUNT(
        DISTINCT (betriebstag, fahrt_bezeichner)
    ) AS trip_count,
    COUNT(*) AS event_count
FROM raw.railway
GROUP BY betreiber_id
ORDER BY trip_count DESC, operator_id
LIMIT 10;

-- Find trips with zero or multiple missing scheduled arrivals.
-- On 13 December, only trip 87:87_LEX:96282:000 had two missing arrival times.
-- All other trips have exactly one missing arrival time.
SELECT
    betriebstag,
    fahrt_bezeichner,
    COUNT(*) FILTER (
        WHERE ankunftszeit IS NULL
    ) AS missing_arrivals
FROM raw.railway
GROUP BY betriebstag, fahrt_bezeichner
HAVING COUNT(*) FILTER (
    WHERE ankunftszeit IS NULL
) <> 1
ORDER BY betriebstag, fahrt_bezeichner;


-- Measure arrival data coverage by operator.
WITH arrivals AS (
    SELECT
        betreiber_id,
        NULLIF(TRIM(ankunftszeit), '') IS NOT NULL
            AND LOWER(TRIM(faellt_aus_tf)) = 'false'
            AND LOWER(TRIM(durchfahrt_tf)) = 'false'
            AS eligible,
        UPPER(TRIM(an_prognose_status)) = 'REAL'
            AND NULLIF(TRIM(an_prognose), '') IS NOT NULL
            AS measured
    FROM raw.railway
),

coverage AS (
    SELECT
        betreiber_id,
        COUNT(*) FILTER (
            WHERE eligible
        ) AS scheduled_arrivals,
        COUNT(*) FILTER (
            WHERE eligible AND measured
        ) AS measured_arrivals
    FROM arrivals
    GROUP BY betreiber_id
)

SELECT
    betreiber_id AS operator_id,
    scheduled_arrivals,
    measured_arrivals,
    ROUND(
        100.0 * measured_arrivals
        / NULLIF(scheduled_arrivals, 0),
        2
    ) AS coverage_pct
FROM coverage
ORDER BY scheduled_arrivals DESC, operator_id;


-- Count incomplete stop keys using scheduled departure as a fallback.
-- The 13 December export contained zero incomplete keys.
SELECT COUNT(*) AS incomplete_keys
FROM raw.railway
WHERE betriebstag IS NULL
   OR fahrt_bezeichner IS NULL
   OR bpuic IS NULL
   OR COALESCE(ankunftszeit, abfahrtszeit) IS NULL;

-- Return one row per repeated stop key.
-- No repeated combinations were found on 13 December 2026.
SELECT
    betriebstag,
    fahrt_bezeichner,
    bpuic,
    COALESCE(
        ankunftszeit,
        abfahrtszeit
    ) AS scheduled_event_time,
    COUNT(*) AS event_count
FROM raw.railway
GROUP BY
    betriebstag,
    fahrt_bezeichner,
    bpuic,
    COALESCE(ankunftszeit, abfahrtszeit)
HAVING COUNT(*) > 1
ORDER BY event_count DESC;



