-- Запуск: psql -X -d lab5_variant13 -f lab5_queries.sql
\set ON_ERROR_STOP on
\pset pager off

BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL search_path TO lab4, pg_catalog;

\echo 1. Работа складов с начала текущего года
WITH bounds AS (
    SELECT LOCALTIMESTAMP AS as_of
),
warehouse_totals AS (
    SELECT m.warehouse_id,
           SUM(m.delta) AS stock_now,
           SUM(m.delta) FILTER (
               WHERE m.movement_type = 'receipt' AND m.moved_at >= date_trunc('year', b.as_of)
           ) AS received_ytd,
           SUM(-m.delta) FILTER (
               WHERE m.movement_type = 'issue' AND m.moved_at >= date_trunc('year', b.as_of)
           ) AS issued_ytd
    FROM stock_movement AS m
    CROSS JOIN bounds AS b
    WHERE m.moved_at <= b.as_of
    GROUP BY m.warehouse_id
),
last_requirement AS (
    SELECT d.warehouse_id, MAX(d.created_at) AS last_created_at
    FROM delivery AS d
    CROSS JOIN bounds AS b
    WHERE d.created_at <= b.as_of
    GROUP BY d.warehouse_id
)
SELECT w.warehouse_id, w.address, e.full_name AS manager,
       w.capacity, w.occupied_places,
       COALESCE(t.stock_now, 0) AS stock_now,
       COALESCE(t.received_ytd, 0) AS received_ytd,
       COALESCE(t.issued_ytd, 0) AS issued_ytd,
       l.last_created_at AS last_requirement_at
FROM warehouse AS w
JOIN employee AS e ON e.employee_id = w.manager_id
LEFT JOIN warehouse_totals AS t USING (warehouse_id)
LEFT JOIN last_requirement AS l USING (warehouse_id)
ORDER BY w.warehouse_id;

\echo 2. Работа торговых предприятий
WITH order_totals AS (
    SELECT o.retail_company_id, COUNT(DISTINCT o.order_id) AS order_count,
           COALESCE(SUM(i.quantity), 0) AS ordered_units
    FROM purchase_order AS o
    LEFT JOIN purchase_order_item AS i USING (order_id)
    GROUP BY o.retail_company_id
),
requirement_totals AS (
    SELECT d.retail_company_id, COUNT(DISTINCT d.delivery_id) AS requirement_count,
           COALESCE(SUM(i.quantity), 0) AS requested_units
    FROM delivery AS d
    LEFT JOIN delivery_item AS i USING (delivery_id)
    GROUP BY d.retail_company_id
),
orders_with_requirements AS (
    SELECT DISTINCT order_id
    FROM delivery
    WHERE order_id IS NOT NULL
),
requested_by_item AS (
    SELECT d.order_id, i.sku, SUM(i.quantity) AS requested_units
    FROM delivery AS d
    JOIN delivery_item AS i USING (delivery_id)
    WHERE d.order_id IS NOT NULL
    GROUP BY d.order_id, i.sku
),
complete_orders AS (
    SELECT o.order_id
    FROM purchase_order AS o
    JOIN purchase_order_item AS i USING (order_id)
    JOIN orders_with_requirements AS l USING (order_id)
    LEFT JOIN requested_by_item AS r ON r.order_id = o.order_id AND r.sku = i.sku
    GROUP BY o.order_id
    HAVING BOOL_AND(COALESCE(r.requested_units, 0) >= i.quantity)
),
order_status_totals AS (
    SELECT o.retail_company_id,
           COUNT(c.order_id) AS complete_order_count,
           COUNT(*) FILTER (WHERE l.order_id IS NULL) AS no_requirement_order_count
    FROM purchase_order AS o
    LEFT JOIN orders_with_requirements AS l USING (order_id)
    LEFT JOIN complete_orders AS c USING (order_id)
    GROUP BY o.retail_company_id
)
SELECT rc.retail_company_id, rc.name, rc.address, rc.specialization,
       COALESCE(o.order_count, 0) AS order_count,
       COALESCE(o.ordered_units, 0) AS ordered_units,
       COALESCE(r.requirement_count, 0) AS requirement_count,
       COALESCE(r.requested_units, 0) AS requested_units,
       COALESCE(s.complete_order_count, 0) AS complete_order_count,
       COALESCE(s.no_requirement_order_count, 0) AS no_requirement_order_count
FROM retail_company AS rc
LEFT JOIN order_totals AS o USING (retail_company_id)
LEFT JOIN requirement_totals AS r USING (retail_company_id)
LEFT JOIN order_status_totals AS s USING (retail_company_id)
ORDER BY rc.retail_company_id;

\echo 3. Товары с максимальным остатком на всех складах
WITH bounds AS (
    SELECT LOCALTIMESTAMP AS as_of
),
stock_rank AS (
    SELECT m.sku, SUM(m.delta) AS stock_now,
           DENSE_RANK() OVER (ORDER BY SUM(m.delta) DESC) AS stock_position
    FROM stock_movement AS m
    CROSS JOIN bounds AS b
    WHERE m.moved_at <= b.as_of
    GROUP BY m.sku
    HAVING SUM(m.delta) > 0
),
categories AS (
    SELECT pc.sku, STRING_AGG(DISTINCT c.name, ', ' ORDER BY c.name) AS category_names
    FROM product_in_category AS pc
    JOIN category AS c USING (category_id)
    GROUP BY pc.sku
),
ordered AS (
    SELECT i.sku, COUNT(DISTINCT o.retail_company_id) AS ordering_companies,
           SUM(i.quantity) AS ordered_units
    FROM purchase_order_item AS i
    JOIN purchase_order AS o USING (order_id)
    CROSS JOIN bounds AS b
    WHERE o.created_at <= b.as_of
    GROUP BY i.sku
),
transferred AS (
    SELECT i.sku, SUM(i.quantity) AS transferred_units
    FROM warehouse_transfer_item AS i
    JOIN warehouse_transfer AS t USING (transfer_id)
    CROSS JOIN bounds AS b
    WHERE t.created_at <= b.as_of
    GROUP BY i.sku
),
delivered AS (
    SELECT i.sku, SUM(i.quantity) AS delivered_units
    FROM delivery_item AS i
    JOIN delivery AS d USING (delivery_id)
    CROSS JOIN bounds AS b
    WHERE d.created_at <= b.as_of
    GROUP BY i.sku
)
SELECT p.name AS product_name, c.category_names, s.stock_now,
       COALESCE(o.ordering_companies, 0) AS ordering_companies,
       COALESCE(o.ordered_units, 0) AS ordered_units,
       COALESCE(t.transferred_units, 0) AS transferred_units,
       COALESCE(d.delivered_units, 0) AS delivered_units
FROM stock_rank AS s
JOIN product AS p USING (sku)
LEFT JOIN categories AS c USING (sku)
LEFT JOIN ordered AS o USING (sku)
LEFT JOIN transferred AS t USING (sku)
LEFT JOIN delivered AS d USING (sku)
WHERE s.stock_position = 1
ORDER BY p.name, p.sku;

\echo 4. Изменение количества товаров по месяцам 2024 года
WITH events AS (
    -- Для этого отчёта расход берём из документов передачи, как в условии.
    SELECT sku, moved_at, delta
    FROM stock_movement
    WHERE movement_type IN ('receipt', 'transfer_in', 'transfer_out')
      AND moved_at >= DATE '2024-01-01' AND moved_at < DATE '2025-01-01'
    UNION ALL
    SELECT i.sku, d.created_at, -i.quantity
    FROM delivery AS d
    JOIN delivery_item AS i USING (delivery_id)
    WHERE d.created_at >= DATE '2024-01-01' AND d.created_at < DATE '2025-01-01'
),
months AS (
    SELECT generate_series(1, 12) AS month_no
),
monthly AS (
    SELECT sku, EXTRACT(MONTH FROM moved_at)::integer AS month_no, SUM(delta) AS change
    FROM events
    GROUP BY sku, EXTRACT(MONTH FROM moved_at)::integer
),
cumulative AS (
    SELECT p.sku, m.month_no,
           SUM(COALESCE(a.change, 0)) OVER (
               PARTITION BY p.sku ORDER BY m.month_no
               ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
           ) AS cumulative_change
    FROM product AS p
    CROSS JOIN months AS m
    LEFT JOIN monthly AS a ON a.sku = p.sku AND a.month_no = m.month_no
),
monthly_changes AS (
    SELECT sku, month_no,
           cumulative_change - LAG(cumulative_change, 1, 0::numeric) OVER (
               PARTITION BY sku ORDER BY month_no
           ) AS change
    FROM cumulative
)
SELECT p.name AS product_name,
       MAX(m.change) FILTER (WHERE m.month_no = 1) AS "Январь",
       MAX(m.change) FILTER (WHERE m.month_no = 2) AS "Февраль",
       MAX(m.change) FILTER (WHERE m.month_no = 3) AS "Март",
       MAX(m.change) FILTER (WHERE m.month_no = 4) AS "Апрель",
       MAX(m.change) FILTER (WHERE m.month_no = 5) AS "Май",
       MAX(m.change) FILTER (WHERE m.month_no = 6) AS "Июнь",
       MAX(m.change) FILTER (WHERE m.month_no = 7) AS "Июль",
       MAX(m.change) FILTER (WHERE m.month_no = 8) AS "Август",
       MAX(m.change) FILTER (WHERE m.month_no = 9) AS "Сентябрь",
       MAX(m.change) FILTER (WHERE m.month_no = 10) AS "Октябрь",
       MAX(m.change) FILTER (WHERE m.month_no = 11) AS "Ноябрь",
       MAX(m.change) FILTER (WHERE m.month_no = 12) AS "Декабрь",
       SUM(m.change) AS "Итого"
FROM product AS p
JOIN monthly_changes AS m USING (sku)
GROUP BY p.sku, p.name
ORDER BY p.name, p.sku;

\echo 5. Потоки между складами в 2024 году
WITH flows AS (
    SELECT t.source_warehouse_id,
           t.target_warehouse_id,
           SUM(i.quantity) AS units
    FROM lab4.warehouse_transfer AS t
    JOIN lab4.warehouse_transfer_item AS i USING (transfer_id)
    WHERE t.created_at >= DATE '2024-01-01'
      AND t.created_at < DATE '2025-01-01'
    GROUP BY t.source_warehouse_id, t.target_warehouse_id
)
SELECT concat('[', s.warehouse_id, '] ', s.address) AS "Склад-источник",
       concat('[', d.warehouse_id, '] ', d.address) AS destination_warehouse,
       COALESCE(f.units, 0) AS units,
       d.warehouse_id AS destination_id
FROM lab4.warehouse AS s
CROSS JOIN lab4.warehouse AS d
LEFT JOIN flows AS f
    ON f.source_warehouse_id = s.warehouse_id
   AND f.target_warehouse_id = d.warehouse_id
ORDER BY s.warehouse_id, d.warehouse_id
\crosstabview 1 2 3 4

COMMIT;
