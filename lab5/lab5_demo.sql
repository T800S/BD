
BEGIN;
SET LOCAL search_path TO lab4, pg_catalog;

DO $demo$
DECLARE
    selected_ids integer[];
    company_id integer;
    demo_supplier_id integer;
    demo_employee_id integer;
    order_time timestamp;
    full_order_id integer;
    partial_order_id integer;
BEGIN
    SELECT rc.retail_company_id INTO STRICT company_id
    FROM retail_company AS rc
    WHERE rc.name = 'Ангара Центр';

    SELECT ARRAY(
        SELECT d.delivery_id
        FROM delivery AS d
        WHERE d.retail_company_id = company_id
          AND d.order_id IS NULL
          AND EXISTS (SELECT 1 FROM delivery_item AS i WHERE i.delivery_id = d.delivery_id)
        ORDER BY d.created_at DESC, d.delivery_id DESC
        LIMIT 3
    ) INTO selected_ids;

    IF cardinality(selected_ids) < 3 THEN
        RAISE EXCEPTION 'Для примера нужны три передачи со строками из генератора ЛР4';
    END IF;

    SELECT o.supplier_id, o.employee_id
    INTO STRICT demo_supplier_id, demo_employee_id
    FROM purchase_order AS o
    WHERE o.retail_company_id = company_id
    ORDER BY o.order_id
    LIMIT 1;

    SELECT MIN(d.created_at) - INTERVAL '1 day' INTO order_time
    FROM delivery AS d
    WHERE d.delivery_id = ANY(selected_ids);

    INSERT INTO purchase_order (retail_company_id, supplier_id, employee_id, created_at)
    VALUES (company_id, demo_supplier_id, demo_employee_id, order_time)
    RETURNING order_id INTO full_order_id;

    INSERT INTO purchase_order_item (order_id, sku, quantity, due_date)
    SELECT full_order_id, i.sku, SUM(i.quantity), order_time::date + 7
    FROM delivery_item AS i
    WHERE i.delivery_id = ANY(selected_ids[1:2])
    GROUP BY i.sku;

    UPDATE delivery AS d SET order_id = full_order_id
    WHERE d.delivery_id = ANY(selected_ids[1:2]);

    INSERT INTO purchase_order (retail_company_id, supplier_id, employee_id, created_at)
    VALUES (company_id, demo_supplier_id, demo_employee_id, order_time)
    RETURNING order_id INTO partial_order_id;

    INSERT INTO purchase_order_item (order_id, sku, quantity, due_date)
    SELECT partial_order_id, i.sku, i.quantity + 1, order_time::date + 7
    FROM delivery_item AS i
    WHERE i.delivery_id = selected_ids[3];

    UPDATE delivery AS d SET order_id = partial_order_id
    WHERE d.delivery_id = selected_ids[3];
END;
$demo$;

COMMIT;
