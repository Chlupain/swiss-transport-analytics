-- ============================================================
-- 1. Investigate extreme arrival deviations.
-- ============================================================

SELECT
    COUNT(*) AS measured_arrivals,

    COUNT(*) FILTER (
        WHERE arrival_delay_seconds <= -3600
    ) AS early_over_one_hour,

    COUNT(*) FILTER (
        WHERE arrival_delay_seconds >= 3600
    ) AS late_over_one_hour,

    COUNT(*) FILTER (
        WHERE arrival_delay_seconds <= -82800
          AND arrival_delay_seconds >= -90000
          AND reported_arrival::DATE
              = scheduled_arrival::DATE - 1
    ) AS suspected_date_mismatches,

    COUNT(*) FILTER (
        WHERE arrival_delay_seconds < -600
    ) AS early_over_ten_minutes,

    COUNT(*) FILTER (
        WHERE arrival_delay_seconds >= 1800
    ) AS late_over_thirty_minutes
FROM analytics.fact_stop_events
WHERE is_measured_arrival;

SELECT
    betriebstag,
    fahrt_bezeichner,
    haltestellen_name,
    ankunftszeit,
    an_prognose,
    an_prognose_status
FROM raw.railway
WHERE fahrt_bezeichner = 'ch:1:sjyid:100001:31895-607'
    AND betriebstag = '13.12.2026'
ORDER BY TO_TIMESTAMP(
    NULLIF(ankunftszeit, ''),
    'DD.MM.YYYY HH24:MI'
);