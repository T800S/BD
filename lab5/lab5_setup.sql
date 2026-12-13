-- Однократная установка после создания схемы ЛР4.
BEGIN;

-- Одно требование может относиться к одному заказу этого предприятия.
-- Для старых документов без установленной связи оставляем NULL.
ALTER TABLE lab4.purchase_order
    ADD CONSTRAINT purchase_order_id_company_key UNIQUE (order_id, retail_company_id);

ALTER TABLE lab4.delivery
    ADD COLUMN order_id integer,
    ADD CONSTRAINT delivery_order_company_fk
        FOREIGN KEY (order_id, retail_company_id)
        REFERENCES lab4.purchase_order (order_id, retail_company_id);

COMMENT ON COLUMN lab4.delivery.order_id IS
    'Заказ, к которому относится требование на отпуск. NULL означает, что связь не задана.';

-- Единый журнал для расчёта остатков. Расходная накладная и передача
-- в данных ЛР4 описывают один отпуск, поэтому здесь используем накладную.
CREATE VIEW lab4.stock_movement AS
SELECT i.warehouse_id, ii.sku, i.operated_at AS moved_at,
       i.operation_type AS movement_type,
       CASE i.operation_type WHEN 'receipt' THEN ii.quantity ELSE -ii.quantity END AS delta
FROM lab4.invoice AS i
JOIN lab4.invoice_item AS ii USING (invoice_id)
UNION ALL
SELECT side.warehouse_id, ti.sku, t.created_at, side.movement_type, side.delta
FROM lab4.warehouse_transfer AS t
JOIN lab4.warehouse_transfer_item AS ti USING (transfer_id)
CROSS JOIN LATERAL (
    VALUES
        (t.source_warehouse_id, 'transfer_out', -ti.quantity),
        (t.target_warehouse_id, 'transfer_in', ti.quantity)
) AS side(warehouse_id, movement_type, delta);

COMMIT;
