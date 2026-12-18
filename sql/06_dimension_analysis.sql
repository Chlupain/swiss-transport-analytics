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
