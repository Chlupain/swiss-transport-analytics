-- Scope: all operating days loaded into staging.railway.

-- Q1. Which operator IDs have multiple names?
SELECT operator_id, COUNT(DISTINCT operator_name) AS name_count
FROM staging.railway
WHERE operator_id IS NOT NULL
GROUP BY operator_id
HAVING COUNT(DISTINCT operator_name) > 1;

-- Q2. Which stop codes have multiple names?
SELECT stop_id, COUNT(DISTINCT stop_name) AS name_count
FROM staging.railway
WHERE stop_id IS NOT NULL
GROUP BY stop_id
HAVING COUNT(DISTINCT stop_name) > 1;

-- Q3. Which stop codes map to multiple Swiss Location IDs?
SELECT stop_id, COUNT(DISTINCT swiss_location_id) AS sloid_count
FROM staging.railway
WHERE stop_id IS NOT NULL
GROUP BY stop_id
HAVING COUNT(DISTINCT swiss_location_id) > 1;

-- Q4. Which technical line IDs appear under multiple public labels?
SELECT line_id, COUNT(DISTINCT line_name) AS label_count
FROM staging.railway
WHERE line_id IS NOT NULL
GROUP BY line_id
HAVING COUNT(DISTINCT line_name) > 1
ORDER BY label_count DESC, line_id;

-- Q5. Which technical line IDs are shared across operators?
SELECT line_id, COUNT(DISTINCT operator_id) AS operator_count
FROM staging.railway
WHERE line_id IS NOT NULL
GROUP BY line_id
HAVING COUNT(DISTINCT operator_id) > 1
ORDER BY operator_count DESC, line_id;

-- Q6. Which technical line IDs occur with multiple train types?
SELECT line_id, COUNT(DISTINCT train_type) AS train_type_count
FROM staging.railway
WHERE line_id IS NOT NULL
GROUP BY line_id
HAVING COUNT(DISTINCT train_type) > 1
ORDER BY train_type_count DESC, line_id;

-- Q7. Which trips have more than one operator on the same operating day?
SELECT operational_date, trip_id, COUNT(DISTINCT operator_id) AS operator_count
FROM staging.railway
WHERE operational_date IS NOT NULL AND trip_id IS NOT NULL
GROUP BY operational_date, trip_id
HAVING COUNT(DISTINCT operator_id) > 1;

-- Q8. Count missing values separately because COUNT(DISTINCT ...) ignores NULLs.
SELECT COUNT(*) AS events,
       COUNT(*) - COUNT(operational_date) AS missing_days,
       COUNT(*) - COUNT(trip_id) AS missing_trip_ids,
       COUNT(*) - COUNT(operator_id) AS missing_operator_ids,
       COUNT(*) - COUNT(operator_name) AS missing_operator_names,
       COUNT(*) - COUNT(stop_id) AS missing_stop_ids,
       COUNT(*) - COUNT(stop_name) AS missing_stop_names,
       COUNT(*) - COUNT(swiss_location_id) AS missing_sloids,
       COUNT(*) - COUNT(line_id) AS missing_line_ids,
       COUNT(*) - COUNT(line_name) AS missing_line_labels,
       COUNT(*) - COUNT(train_type) AS missing_train_types
FROM staging.railway;

-- Q9. Does including the operator resolve label and train type conflicts?
SELECT operator_id, line_id,
       COUNT(DISTINCT line_name) AS label_count,
       COUNT(DISTINCT train_type) AS train_type_count
FROM staging.railway
WHERE operator_id IS NOT NULL AND line_id IS NOT NULL
GROUP BY operator_id, line_id
HAVING COUNT(DISTINCT line_name) > 1 OR COUNT(DISTINCT train_type) > 1
ORDER BY label_count DESC, train_type_count DESC, operator_id, line_id;

-- Q10. Inspect actual combinations for five ambiguous IDs.
WITH examples AS (
    SELECT line_id
    FROM staging.railway
    WHERE line_id IS NOT NULL
    GROUP BY line_id
    HAVING COUNT(DISTINCT line_name) > 1 OR COUNT(DISTINCT train_type) > 1
    ORDER BY line_id
    LIMIT 5
)
SELECT r.line_id, r.operator_id, r.line_name, r.train_type, COUNT(*) AS events
FROM staging.railway AS r
JOIN examples AS e ON e.line_id = r.line_id
GROUP BY r.line_id, r.operator_id, r.line_name, r.train_type
ORDER BY r.line_id, r.operator_id, r.line_name, r.train_type;

-- Q11. Analyse Swiss Location ID coverage by stop identifier prefix.

SELECT
    LEFT(stop_id, 2) AS country_prefix,

    COUNT(*) AS total_stops,

    COUNT(swiss_location_id) AS stops_with_sloid,

    COUNT(*) FILTER (
        WHERE swiss_location_id IS NULL
    ) AS stops_without_sloid,

    ROUND(
        100.0 * COUNT(swiss_location_id) / COUNT(*),
        2
    ) AS coverage_pct

FROM analytics.dim_stop

WHERE stop_id ~ '^[0-9]{7}([0-9]{2})?$'

GROUP BY LEFT(stop_id, 2)

ORDER BY total_stops DESC;

-- Q12. Inspect conflicting line attributes across operating days.

WITH conflicting_lines AS (
    SELECT
        operator_id,
        line_id
    FROM staging.railway
    GROUP BY operator_id, line_id
    HAVING COUNT(DISTINCT line_name) > 1
        OR COUNT(DISTINCT train_type) > 1
)

SELECT
    r.operational_date,
    r.operator_id,
    r.line_id,
    r.line_name,
    r.train_type,
    COUNT(*) AS event_count

FROM staging.railway r

JOIN conflicting_lines c
    ON r.operator_id = c.operator_id
    AND r.line_id = c.line_id

GROUP BY
    r.operational_date,
    r.operator_id,
    r.line_id,
    r.line_name,
    r.train_type

ORDER BY
    r.operator_id,
    r.line_id,
    r.operational_date;

-- Q13 Check whether line attributes also conflict within the same operating day.

SELECT
    operational_date,
    operator_id,
    line_id,
    COUNT(DISTINCT line_name) AS label_count,
    COUNT(DISTINCT train_type) AS train_type_count

FROM staging.railway

GROUP BY
    operational_date,
    operator_id,
    line_id

HAVING COUNT(DISTINCT line_name) > 1
    OR COUNT(DISTINCT train_type) > 1

ORDER BY
    operational_date,
    operator_id,
    line_id;
