-- Reference values for the 13 December 2026 export only.
WITH rail AS (
    SELECT * FROM raw.railway WHERE betriebstag = '13.12.2026'
)
SELECT count(*) AS train_rows,                           -- 168230
       count(DISTINCT fahrt_bezeichner) AS trips,        -- 14449
       count(DISTINCT betreiber_id) AS operators,        -- 52
       count(DISTINCT bpuic) AS stop_codes,              -- 2230
       count(*) FILTER (WHERE an_prognose_status = 'REAL') AS real_status, -- 133433
       count(*) FILTER (WHERE lower(trim(faellt_aus_tf)) = 'true') AS flagged_rows, -- 1704
       count(DISTINCT fahrt_bezeichner) FILTER (
           WHERE lower(trim(faellt_aus_tf)) = 'true'
       ) AS affected_trips                               -- 378
FROM rail;

-- Expect 38 groups containing 76 records. These can be legitimate repeat visits.
WITH repeated AS (
    SELECT betriebstag, fahrt_bezeichner, bpuic, count(*) AS n
    FROM raw.railway
    WHERE betriebstag = '13.12.2026'
    GROUP BY betriebstag, fahrt_bezeichner, bpuic
    HAVING count(*) > 1
)
SELECT count(*) AS repeated_groups, sum(n) AS repeated_rows FROM repeated;
