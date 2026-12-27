-- Zippto Night Owl: The 12 Business Questions (PostgreSQL / DuckDB SQL)
-- Definitions:
--   Night = 00:00 to 03:59 IST (EXTRACT(HOUR FROM ts_ist) BETWEEN 0 AND 3)
--   Since Launch = ts_ist >= '2026-09-28 00:00:00+05:30'
--   Cleaned = deduplicated by order_id (app > legacy_pos), is_test = FALSE, city standardized, IST timestamps

-- Q1: Delivered orders after cleaning (all 16 weeks)
SELECT COUNT(*) AS delivered_orders
FROM orders_clean
WHERE status = 'DELIVERED';

-- Q2: Net GMV (GMV minus refunds) by city since launch, ranked
SELECT city_clean,
       ROUND(SUM(CASE WHEN status = 'DELIVERED' THEN gmv ELSE 0 END)
           + SUM(CASE WHEN status = 'REFUNDED' THEN gmv ELSE 0 END), 2) AS net_gmv
FROM orders_clean
WHERE ts_ist >= '2026-09-28 00:00:00+05:30'
GROUP BY city_clean
ORDER BY net_gmv DESC;

-- Q3: Share of orders since launch that are night orders (%)
SELECT ROUND(100.0 * SUM(CASE WHEN is_night THEN 1 ELSE 0 END) / COUNT(*), 2) AS night_share_pct
FROM orders_clean
WHERE status = 'DELIVERED'
  AND ts_ist >= '2026-09-28 00:00:00+05:30';

-- Q4: AOV (GMV) of night and day orders since launch
SELECT CASE WHEN is_night THEN 'Night' ELSE 'Day' END AS band,
       ROUND(AVG(gmv), 2) AS aov
FROM orders_clean
WHERE status = 'DELIVERED'
  AND ts_ist >= '2026-09-28 00:00:00+05:30'
GROUP BY band;

-- Q5: On-time % for night and day orders since launch
SELECT CASE WHEN is_night THEN 'Night' ELSE 'Day' END AS band,
       ROUND(100.0 * AVG(CASE WHEN delivered_minutes <= promised_minutes THEN 1 ELSE 0 END), 2) AS on_time_pct
FROM orders_clean
WHERE status = 'DELIVERED'
  AND ts_ist >= '2026-09-28 00:00:00+05:30'
GROUP BY band;

-- Q6: Contribution margin per order (Night vs Day, incl. zero-order store-nights)
WITH base AS (
    SELECT o.is_night,
           (0.22 * (o.gmv - o.discount) + o.delivery_fee - r.rider_cost_per_order - 7.0) AS cm_pre_store
    FROM orders_clean o
    JOIN cost_rider_by_hour r ON o.hour_ist = r.hour
    WHERE o.status = 'DELIVERED'
      AND o.ts_ist >= '2026-09-28 00:00:00+05:30'
),
store_cost AS (
    SELECT COUNT(*) * 56 * 2300.0 AS total_night_store_cost
    FROM stores
    WHERE night_enabled = TRUE
)
SELECT CASE WHEN is_night THEN 'Night' ELSE 'Day' END AS band,
       ROUND((SUM(cm_pre_store) - CASE WHEN is_night THEN (SELECT total_night_store_cost FROM store_cost) ELSE 0 END) / COUNT(*), 2) AS cm_per_order
FROM base
GROUP BY is_night;

-- Q7: City with most negative contribution margin per night order
WITH city_mbs AS (
    SELECT o.city_clean,
           COUNT(*) AS night_orders,
           SUM(0.22 * (o.gmv - o.discount) + o.delivery_fee - r.rider_cost_per_order - 7.0) AS mbs
    FROM orders_clean o
    JOIN cost_rider_by_hour r ON o.hour_ist = r.hour
    WHERE o.status = 'DELIVERED'
      AND o.is_night
      AND o.ts_ist >= '2026-09-28 00:00:00+05:30'
    GROUP BY o.city_clean
),
city_sc AS (
    SELECT city, COUNT(*) * 56 * 2300.0 AS sc
    FROM stores
    WHERE night_enabled = TRUE
    GROUP BY city
)
SELECT m.city_clean,
       ROUND((m.mbs - s.sc) / m.night_orders, 2) AS cm_per_night_order
FROM city_mbs m
JOIN city_sc s ON m.city_clean = s.city
ORDER BY cm_per_night_order ASC;

-- Q8: Night repeat rate (% with >= 2 night orders since launch)
WITH c AS (
    SELECT customer_id, COUNT(*) AS cnt
    FROM orders_clean
    WHERE status = 'DELIVERED'
      AND is_night
      AND ts_ist >= '2026-09-28 00:00:00+05:30'
    GROUP BY customer_id
)
SELECT ROUND(100.0 * AVG(CASE WHEN cnt >= 2 THEN 1 ELSE 0 END), 2) AS night_repeat_rate_pct
FROM c;

-- Q9: Refund rate (refunded GMV as % of GMV) for night and day since launch
SELECT CASE WHEN is_night THEN 'Night' ELSE 'Day' END AS band,
       ROUND(100.0 * (-SUM(CASE WHEN status = 'REFUNDED' THEN gmv ELSE 0 END))
                   / SUM(CASE WHEN status = 'DELIVERED' THEN gmv ELSE 0 END), 2) AS refund_rate_pct
FROM orders_clean
WHERE ts_ist >= '2026-09-28 00:00:00+05:30'
GROUP BY band;

-- Q10: Duplicate order rows removed
SELECT COUNT(*) - COUNT(DISTINCT order_id) AS duplicates_removed
FROM orders_raw;

-- Q11: Raw rows with timestamps stamped in UTC
SELECT COUNT(*) AS raw_utc_rows
FROM orders_raw
WHERE source_system = 'legacy_pos' OR created_at LIKE '%Z';

-- Q12: Experiment — night orders per assigned user (free_delivery vs control)
WITH u AS (
    SELECT e.experiment_group, e.customer_id, COUNT(o.order_id) AS night_orders
    FROM experiment_assignment e
    LEFT JOIN orders_clean o
      ON e.customer_id = o.customer_id
     AND o.status = 'DELIVERED'
     AND o.is_night
     AND o.ts_ist >= '2026-09-28 00:00:00+05:30'
    GROUP BY e.experiment_group, e.customer_id
)
SELECT experiment_group,
       COUNT(*) AS assigned_users,
       ROUND(AVG(night_orders), 4) AS orders_per_user
FROM u
GROUP BY experiment_group;
