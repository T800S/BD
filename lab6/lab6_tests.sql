-- Запуск после установки lab6.sql. Все тестовые строки откатываются.
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path TO lab4, pg_catalog;

DO $tests$
DECLARE
    sku_test constant text := 'LAB6-DEMO';
    a integer;
    b integer;
    c integer;
    company integer;
    supplier integer;
    procurement integer;
    coordinator integer;
    dispatcher integer;
    manager integer;
    test_brand integer;
    order_no integer;
    transfer_one integer;
    transfer_two integer;
    delivery_one integer;
    delivery_two integer;
    used_parent integer;
    used_child integer;
    empty_parent integer;
    empty_child integer;
    empty_leaf integer;
    category_count bigint;
    rejected_by text;
    orders_before bigint;
    transfers_before bigint;
BEGIN
    SELECT MIN(supplier_id) INTO supplier FROM lab4.supplier;
    SELECT MIN(brand_id) INTO test_brand FROM lab4.brand;
    SELECT MIN(e.employee_id) FILTER (WHERE p.name = 'Менеджер по закупкам'),
           MIN(e.employee_id) FILTER (WHERE p.name = 'Координатор склада'),
           MIN(e.employee_id) FILTER (WHERE p.name = 'Диспетчер'),
           MIN(e.employee_id) FILTER (WHERE p.name = 'Заведующий складом')
    INTO procurement, coordinator, dispatcher, manager
    FROM lab4.employee AS e
    JOIN lab4.position AS p USING (position_id);

    INSERT INTO warehouse (manager_id, address, capacity, occupied_places)
    VALUES (manager, 'ЛР6: склад А', 100, 0) RETURNING warehouse_id INTO a;
    INSERT INTO warehouse (manager_id, address, capacity, occupied_places)
    VALUES (manager, 'ЛР6: склад Б', 100, 0) RETURNING warehouse_id INTO b;
    INSERT INTO warehouse (manager_id, address, capacity, occupied_places)
    VALUES (manager, 'ЛР6: склад В', 100, 0) RETURNING warehouse_id INTO c;

    INSERT INTO retail_company (name, address, specialization)
    VALUES ('ЛР6: тестовое предприятие', 'Тестовый адрес', 'Тест')
    RETURNING retail_company_id INTO company;

    INSERT INTO product (sku, brand_id, warehouse_id, name)
    VALUES (sku_test, test_brand, a, 'ЛР6: чайник для проверки');

    WITH receipts AS (
        INSERT INTO invoice (warehouse_id, supplier_id, employee_id, supplier_doc_no, operation_type, operated_at)
        VALUES (a, supplier, coordinator, 'LAB6-DEMO-A', 'receipt', LOCALTIMESTAMP),
               (b, supplier, coordinator, 'LAB6-DEMO-B', 'receipt', LOCALTIMESTAMP)
        RETURNING invoice_id
    )
    INSERT INTO invoice_item (invoice_id, sku, quantity)
    SELECT invoice_id, sku_test, 10 FROM receipts;

    INSERT INTO purchase_order (retail_company_id, supplier_id, employee_id, created_at)
    VALUES (company, supplier, procurement, LOCALTIMESTAMP) RETURNING order_id INTO order_no;
    INSERT INTO purchase_order_item (order_id, sku, quantity, due_date)
    VALUES (order_no, sku_test, 12, CURRENT_DATE);

    -- Триггер 1. Успех, отказ для пачки и ровно весь остаток.
    INSERT INTO warehouse_transfer (source_warehouse_id, target_warehouse_id, employee_id, created_at)
    VALUES (a, c, coordinator, LOCALTIMESTAMP) RETURNING transfer_id INTO transfer_one;
    INSERT INTO warehouse_transfer_item VALUES (transfer_one, sku_test, 4);
    ASSERT (SELECT available FROM lab6_stock WHERE warehouse_id = a AND sku = sku_test) = 6;
    RAISE NOTICE 'Т1 +: 4 ед. перемещены из 10.';

    INSERT INTO warehouse_transfer (source_warehouse_id, target_warehouse_id, employee_id, created_at)
    VALUES (a, b, coordinator, LOCALTIMESTAMP) RETURNING transfer_id INTO transfer_one;
    INSERT INTO warehouse_transfer (source_warehouse_id, target_warehouse_id, employee_id, created_at)
    VALUES (a, c, coordinator, LOCALTIMESTAMP) RETURNING transfer_id INTO transfer_two;
    rejected_by := NULL;
    BEGIN
        INSERT INTO warehouse_transfer_item VALUES (transfer_one, sku_test, 4), (transfer_two, sku_test, 3);
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS rejected_by = CONSTRAINT_NAME;
    END;
    ASSERT rejected_by IS NOT DISTINCT FROM 'lab6_transfer_stock';
    ASSERT NOT EXISTS (SELECT 1 FROM warehouse_transfer_item WHERE transfer_id IN (transfer_one, transfer_two));
    RAISE NOTICE 'Т1 −: пачка 4 + 3 отклонена при остатке 6.';

    INSERT INTO warehouse_transfer_item VALUES (transfer_two, sku_test, 6);
    ASSERT (SELECT available FROM lab6_stock WHERE warehouse_id = a AND sku = sku_test) = 0;
    RAISE NOTICE 'Т1 граница: можно переместить ровно весь остаток.';

    -- Триггер 2. Положительная передача, две причины отказа, граница заказа.
    INSERT INTO delivery (warehouse_id, retail_company_id, employee_id, created_at)
    VALUES (c, company, dispatcher, LOCALTIMESTAMP) RETURNING delivery_id INTO delivery_one;
    INSERT INTO delivery_item VALUES (delivery_one, sku_test, 5, 0);
    ASSERT (SELECT available FROM lab6_stock WHERE warehouse_id = c AND sku = sku_test) = 5;
    RAISE NOTICE 'Т2 +: передано 5 ед. из 12 заказанных.';

    INSERT INTO delivery (warehouse_id, retail_company_id, employee_id, created_at)
    VALUES (c, company, dispatcher, LOCALTIMESTAMP) RETURNING delivery_id INTO delivery_one;
    rejected_by := NULL;
    BEGIN
        INSERT INTO delivery_item VALUES (delivery_one, sku_test, 6, 0);
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS rejected_by = CONSTRAINT_NAME;
    END;
    ASSERT rejected_by IS NOT DISTINCT FROM 'lab6_delivery_stock';
    RAISE NOTICE 'Т2 −: 6 ед. отклонены при остатке 5.';

    INSERT INTO delivery (warehouse_id, retail_company_id, employee_id, created_at)
    VALUES (b, company, dispatcher, LOCALTIMESTAMP) RETURNING delivery_id INTO delivery_one;
    INSERT INTO delivery (warehouse_id, retail_company_id, employee_id, created_at)
    VALUES (b, company, dispatcher, LOCALTIMESTAMP) RETURNING delivery_id INTO delivery_two;
    rejected_by := NULL;
    BEGIN
        INSERT INTO delivery_item VALUES (delivery_one, sku_test, 4, 0), (delivery_two, sku_test, 4, 0);
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS rejected_by = CONSTRAINT_NAME;
    END;
    ASSERT rejected_by IS NOT DISTINCT FROM 'lab6_delivery_order_limit';
    ASSERT NOT EXISTS (SELECT 1 FROM delivery_item WHERE delivery_id IN (delivery_one, delivery_two));
    RAISE NOTICE 'Т2 −: пачка 4 + 4 отклонена, поскольку со второго склада уже передано 5 из 12.';

    INSERT INTO delivery_item VALUES (delivery_one, sku_test, 3, 0), (delivery_two, sku_test, 4, 0);
    ASSERT (SELECT SUM(di.quantity) FROM delivery_item AS di JOIN delivery AS d USING (delivery_id)
            WHERE d.retail_company_id = company AND di.sku = sku_test) = 12;
    RAISE NOTICE 'Т2 граница: 5 + 3 + 4 с разных складов равны 12 заказанным.';

    -- Процедура 1. Проверяем создание обоих документов и остаток.
    SELECT COUNT(*) INTO orders_before FROM purchase_order WHERE retail_company_id = company;
    SELECT COUNT(*) INTO transfers_before FROM warehouse_transfer WHERE source_warehouse_id = c AND target_warehouse_id = b;

    CALL lab4.create_order_and_transfer('ЧАЙНИК для проверки', 1, company);
    ASSERT (SELECT COUNT(*) FROM purchase_order WHERE retail_company_id = company) = orders_before + 1;
    ASSERT (SELECT COUNT(*) FROM warehouse_transfer WHERE source_warehouse_id = c AND target_warehouse_id = b) = transfers_before + 1;
    ASSERT (SELECT available FROM lab6_stock WHERE warehouse_id = c AND sku = sku_test) = 4;
    RAISE NOTICE 'П1 +: новый заказ и перемещение созданы.';

    BEGIN
        CALL lab4.create_order_and_transfer('ЧАЙНИК для проверки', 5, company);
        RAISE EXCEPTION 'П1: ожидался отказ из-за нехватки товара';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;
    ASSERT (SELECT COUNT(*) FROM purchase_order WHERE retail_company_id = company) = orders_before + 1;
    ASSERT (SELECT COUNT(*) FROM warehouse_transfer WHERE source_warehouse_id = c AND target_warehouse_id = b) = transfers_before + 1;
    RAISE NOTICE 'П1 −: заказ на 5 ед. не создан при остатке 4.';

    CALL lab4.create_order_and_transfer('чайник для проверки', 4, company);
    ASSERT (SELECT available FROM lab6_stock WHERE warehouse_id = c AND sku = sku_test) = 0;
    RAISE NOTICE 'П1 граница: заказано ровно 4 оставшихся единицы.';

    -- Процедура 2. Пустая ветка удаляется, используемая сохраняется.
    INSERT INTO category (name) VALUES ('ЛР6: отдельно пустая') RETURNING category_id INTO empty_leaf;
    INSERT INTO category (name) VALUES ('ЛР6: пустой родитель') RETURNING category_id INTO empty_parent;
    INSERT INTO category (name, parent_category_id)
    VALUES ('ЛР6: пустой потомок', empty_parent) RETURNING category_id INTO empty_child;
    INSERT INTO category (name) VALUES ('ЛР6: используемый родитель') RETURNING category_id INTO used_parent;
    INSERT INTO category (name, parent_category_id)
    VALUES ('ЛР6: категория товара', used_parent) RETURNING category_id INTO used_child;
    INSERT INTO product_in_category VALUES (used_child, sku_test);

    CALL lab4.delete_unused_categories();
    ASSERT NOT EXISTS (SELECT 1 FROM category WHERE category_id = empty_leaf);
    RAISE NOTICE 'П2 +: пустая категория удалена.';
    ASSERT (SELECT COUNT(*) FROM category WHERE category_id IN (used_parent, used_child)) = 2;
    RAISE NOTICE 'П2 −: категория с товаром и её родитель сохранены.';
    ASSERT NOT EXISTS (SELECT 1 FROM category WHERE category_id IN (empty_parent, empty_child));
    SELECT COUNT(*) INTO category_count FROM category;
    CALL lab4.delete_unused_categories();
    ASSERT (SELECT COUNT(*) FROM category) = category_count;
    RAISE NOTICE 'П2 граница: пустая ветка удалена целиком, повторный вызов удалил 0 категорий.';

    RAISE NOTICE 'Все проверки пройдены.';
END;
$tests$;

ROLLBACK;
