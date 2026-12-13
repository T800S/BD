\set ON_ERROR_STOP on
BEGIN;
CREATE OR REPLACE VIEW lab4.lab6_stock AS
WITH movements AS (
    SELECT i.warehouse_id, ii.sku, ii.quantity AS delta
    FROM lab4.invoice AS i
    JOIN lab4.invoice_item AS ii USING (invoice_id)
    WHERE i.operation_type = 'receipt'

    UNION ALL

    SELECT d.warehouse_id, di.sku, -di.quantity
    FROM lab4.delivery AS d
    JOIN lab4.delivery_item AS di USING (delivery_id)

    UNION ALL

    SELECT side.warehouse_id, ti.sku, side.delta
    FROM lab4.warehouse_transfer AS t
    JOIN lab4.warehouse_transfer_item AS ti USING (transfer_id)
    CROSS JOIN LATERAL (
        VALUES (t.source_warehouse_id, -ti.quantity),
               (t.target_warehouse_id, ti.quantity)
    ) AS side(warehouse_id, delta)
)
SELECT warehouse_id, sku, SUM(delta) AS available
FROM movements
GROUP BY warehouse_id, sku;

-- Триггер 1. Вставка нескольких строк не должна исчерпывать остаток.
CREATE OR REPLACE FUNCTION lab4.check_transfer_stock()
RETURNS trigger LANGUAGE plpgsql
AS $function$
DECLARE
    problem record;
BEGIN
    PERFORM pg_advisory_xact_lock(60413, 1);

    WITH affected AS (
        SELECT t.source_warehouse_id AS warehouse_id, n.sku
        FROM new_items AS n
        JOIN lab4.warehouse_transfer AS t USING (transfer_id)
        GROUP BY t.source_warehouse_id, n.sku
    ),
    incoming_in_batch AS (
        SELECT t.target_warehouse_id AS warehouse_id, n.sku, SUM(n.quantity) AS quantity
        FROM new_items AS n
        JOIN lab4.warehouse_transfer AS t USING (transfer_id)
        GROUP BY t.target_warehouse_id, n.sku
    )
    SELECT a.warehouse_id, a.sku,
           COALESCE(s.available, 0) - COALESCE(b.quantity, 0) AS balance
    INTO problem
    FROM affected AS a
    LEFT JOIN lab4.lab6_stock AS s USING (warehouse_id, sku)
    LEFT JOIN incoming_in_batch AS b USING (warehouse_id, sku)
    -- Приход из той же пачки не может служить источником товара для неё.
    WHERE COALESCE(s.available, 0) < COALESCE(b.quantity, 0)
    ORDER BY a.warehouse_id, a.sku
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION USING
            ERRCODE = '23514',
            CONSTRAINT = 'lab6_transfer_stock',
            MESSAGE = format('Перемещение невозможно: склад %s, товар %s, не хватает %s ед.',
                             problem.warehouse_id, problem.sku, -problem.balance);
    END IF;
    RETURN NULL;
END;
$function$;

DROP TRIGGER IF EXISTS lab6_check_transfer ON lab4.warehouse_transfer_item;
CREATE TRIGGER lab6_check_transfer
AFTER INSERT ON lab4.warehouse_transfer_item
REFERENCING NEW TABLE AS new_items
FOR EACH STATEMENT
EXECUTE FUNCTION lab4.check_transfer_stock();

-- Триггер 2. Проверяем остаток склада и лимит предприятия по артикулу.
CREATE OR REPLACE FUNCTION lab4.check_delivery_limits()
RETURNS trigger LANGUAGE plpgsql
AS $function$
DECLARE
    problem record;
BEGIN
    PERFORM pg_advisory_xact_lock(60413, 1);

    SELECT d.warehouse_id, n.sku, COALESCE(s.available, 0) AS balance
    INTO problem
    FROM new_items AS n
    JOIN lab4.delivery AS d USING (delivery_id)
    LEFT JOIN lab4.lab6_stock AS s ON s.warehouse_id = d.warehouse_id AND s.sku = n.sku
    WHERE COALESCE(s.available, 0) < 0
    ORDER BY d.warehouse_id, n.sku
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION USING
            ERRCODE = '23514',
            CONSTRAINT = 'lab6_delivery_stock',
            MESSAGE = format('Передача невозможна: склад %s, товар %s, не хватает %s ед.',
                             problem.warehouse_id, problem.sku, -problem.balance);
    END IF;

    WITH affected AS (
        SELECT DISTINCT d.retail_company_id, n.sku
        FROM new_items AS n
        JOIN lab4.delivery AS d USING (delivery_id)
    ),
    ordered AS (
        SELECT o.retail_company_id, oi.sku, SUM(oi.quantity) AS quantity
        FROM affected AS a
        JOIN lab4.purchase_order AS o USING (retail_company_id)
        JOIN lab4.purchase_order_item AS oi ON oi.order_id = o.order_id AND oi.sku = a.sku
        GROUP BY o.retail_company_id, oi.sku
    ),
    transferred AS (
        SELECT d.retail_company_id, di.sku, SUM(di.quantity) AS quantity
        FROM affected AS a
        JOIN lab4.delivery AS d USING (retail_company_id)
        JOIN lab4.delivery_item AS di ON di.delivery_id = d.delivery_id AND di.sku = a.sku
        GROUP BY d.retail_company_id, di.sku
    )
    SELECT t.retail_company_id, t.sku, t.quantity AS transferred,
           COALESCE(o.quantity, 0) AS ordered
    INTO problem
    FROM transferred AS t
    LEFT JOIN ordered AS o USING (retail_company_id, sku)
    WHERE t.quantity > COALESCE(o.quantity, 0)
    ORDER BY t.retail_company_id, t.sku
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION USING
            ERRCODE = '23514',
            CONSTRAINT = 'lab6_delivery_order_limit',
            MESSAGE = format('Превышен объём заказа: предприятие %s, товар %s, передано %s, заказано %s.',
                             problem.retail_company_id, problem.sku, problem.transferred, problem.ordered);
    END IF;
    RETURN NULL;
END;
$function$;

DROP TRIGGER IF EXISTS lab6_check_delivery ON lab4.delivery_item;
CREATE TRIGGER lab6_check_delivery
AFTER INSERT ON lab4.delivery_item
REFERENCING NEW TABLE AS new_items
FOR EACH STATEMENT
EXECUTE FUNCTION lab4.check_delivery_limits();

-- Процедура 1. Склад назначения берём из последнего документа передачи предприятию. В качестве источника выбираем другой склад с остатком.
CREATE OR REPLACE PROCEDURE lab4.create_order_and_transfer(
    p_name_part text,
    p_quantity integer,
    p_company_id integer
)
LANGUAGE plpgsql
AS $procedure$
DECLARE
    destination_id integer;
    source_id integer;
    selected_sku text;
    selected_supplier_id integer;
    procurement_employee_id integer;
    transfer_employee_id integer;
    new_order_id integer;
    new_transfer_id integer;
BEGIN
    IF p_name_part IS NULL OR btrim(p_name_part) = '' OR p_quantity IS NULL OR p_quantity <= 0 THEN
        RAISE EXCEPTION 'Укажите непустую часть названия и положительное количество'
            USING ERRCODE = '22023';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM lab4.retail_company WHERE retail_company_id = p_company_id) THEN
        RAISE EXCEPTION 'Предприятие % не найдено', p_company_id USING ERRCODE = '22023';
    END IF;

    PERFORM pg_advisory_xact_lock(60413, 1);

    SELECT d.warehouse_id INTO destination_id
    FROM lab4.delivery AS d
    WHERE d.retail_company_id = p_company_id
      AND EXISTS (SELECT 1 FROM lab4.delivery_item AS i WHERE i.delivery_id = d.delivery_id)
    ORDER BY d.created_at DESC, d.delivery_id DESC
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'У предприятия % нет предыдущей передачи для выбора склада назначения', p_company_id
            USING ERRCODE = '22023';
    END IF;

    SELECT s.warehouse_id, s.sku INTO source_id, selected_sku
    FROM lab4.lab6_stock AS s
    JOIN lab4.product AS p USING (sku)
    WHERE s.warehouse_id <> destination_id
      AND s.available >= p_quantity
      AND strpos(lower(p.name), lower(btrim(p_name_part))) > 0
    ORDER BY s.available DESC, s.warehouse_id, s.sku
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'На другом складе не найден товар с названием «%» в количестве %',
                        p_name_part, p_quantity USING ERRCODE = '23514';
    END IF;

    SELECT i.supplier_id INTO selected_supplier_id
    FROM lab4.invoice AS i
    JOIN lab4.invoice_item AS ii USING (invoice_id)
    WHERE i.operation_type = 'receipt' AND ii.sku = selected_sku
    ORDER BY i.operated_at DESC, i.invoice_id DESC
    LIMIT 1;

    SELECT MIN(e.employee_id) FILTER (WHERE p.name = 'Менеджер по закупкам'),
           MIN(e.employee_id) FILTER (WHERE p.name = 'Координатор склада')
    INTO procurement_employee_id, transfer_employee_id
    FROM lab4.employee AS e
    JOIN lab4.position AS p USING (position_id);

    IF selected_supplier_id IS NULL OR procurement_employee_id IS NULL OR transfer_employee_id IS NULL THEN
        RAISE EXCEPTION 'Для оформления нужны поставщик товара, менеджер по закупкам и координатор склада'
            USING ERRCODE = '22023';
    END IF;

    INSERT INTO lab4.purchase_order (retail_company_id, supplier_id, employee_id, created_at)
    VALUES (p_company_id, selected_supplier_id, procurement_employee_id, LOCALTIMESTAMP)
    RETURNING order_id INTO new_order_id;

    INSERT INTO lab4.purchase_order_item (order_id, sku, quantity, due_date)
    VALUES (new_order_id, selected_sku, p_quantity, CURRENT_DATE);

    INSERT INTO lab4.warehouse_transfer (source_warehouse_id, target_warehouse_id, employee_id, created_at)
    VALUES (source_id, destination_id, transfer_employee_id, LOCALTIMESTAMP)
    RETURNING transfer_id INTO new_transfer_id;

    INSERT INTO lab4.warehouse_transfer_item (transfer_id, sku, quantity)
    VALUES (new_transfer_id, selected_sku, p_quantity);

    RAISE NOTICE 'Заказ № %, перемещение № %: % ед. товара % со склада % на склад %.',
                 new_order_id, new_transfer_id, p_quantity, selected_sku, source_id, destination_id;
END;
$procedure$;

-- Процедура 2. Сохраняем категории с товарами и всех их предков.
CREATE OR REPLACE PROCEDURE lab4.delete_unused_categories()
LANGUAGE plpgsql
AS $procedure$
DECLARE
    deleted_category record;
    deleted_count integer := 0;
BEGIN
    FOR deleted_category IN
        WITH RECURSIVE used_categories(category_id) AS (
            SELECT pc.category_id FROM lab4.product_in_category AS pc
            UNION
            SELECT c.parent_category_id
            FROM lab4.category AS c
            JOIN used_categories AS u USING (category_id)
            WHERE c.parent_category_id IS NOT NULL
        ),
        deleted AS (
            DELETE FROM lab4.category AS c
            WHERE NOT EXISTS (SELECT 1 FROM used_categories AS u WHERE u.category_id = c.category_id)
            RETURNING c.category_id, c.name
        )
        SELECT name FROM deleted ORDER BY name, category_id
    LOOP
        RAISE NOTICE 'Удалена категория: %', deleted_category.name;
        deleted_count := deleted_count + 1;
    END LOOP;
    RAISE NOTICE 'Всего удалено категорий: %', deleted_count;
END;
$procedure$;

COMMIT;
