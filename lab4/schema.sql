CREATE SCHEMA lab4;
SET search_path TO lab4, pg_catalog;

CREATE TABLE position (
    position_id integer GENERATED ALWAYS AS IDENTITY,
    name text NOT NULL,
    PRIMARY KEY (position_id)
);

CREATE TABLE employee (
    employee_id integer GENERATED ALWAYS AS IDENTITY,
    position_id integer NOT NULL REFERENCES position ON UPDATE CASCADE ON DELETE RESTRICT,
    full_name text NOT NULL,
    PRIMARY KEY (employee_id)
);

CREATE TABLE retail_company (
    retail_company_id integer GENERATED ALWAYS AS IDENTITY,
    name text NOT NULL,
    address text NOT NULL,
    specialization text NOT NULL,
    PRIMARY KEY (retail_company_id)
);

CREATE TABLE brand (
    brand_id integer GENERATED ALWAYS AS IDENTITY,
    name text NOT NULL,
    PRIMARY KEY (brand_id)
);

CREATE TABLE category (
    category_id integer GENERATED ALWAYS AS IDENTITY,
    parent_category_id integer REFERENCES category ON UPDATE CASCADE ON DELETE SET NULL,
    name text NOT NULL,
    PRIMARY KEY (category_id),
    CHECK (parent_category_id <> category_id)
);

CREATE TABLE product_line (
    product_line_id integer GENERATED ALWAYS AS IDENTITY,
    brand_id integer NOT NULL REFERENCES brand ON UPDATE CASCADE ON DELETE RESTRICT,
    name text NOT NULL,
    PRIMARY KEY (product_line_id)
);

CREATE TABLE warehouse (
    warehouse_id integer GENERATED ALWAYS AS IDENTITY,
    manager_id integer NOT NULL REFERENCES employee ON UPDATE CASCADE ON DELETE RESTRICT,
    address text NOT NULL,
    capacity integer NOT NULL,
    occupied_places integer NOT NULL,
    PRIMARY KEY (warehouse_id),
    CHECK (capacity > 0),
    CHECK (occupied_places BETWEEN 0 AND capacity)
);

CREATE TABLE product (
    sku text,
    brand_id integer NOT NULL REFERENCES brand ON UPDATE CASCADE ON DELETE RESTRICT,
    warehouse_id integer NOT NULL REFERENCES warehouse ON UPDATE CASCADE ON DELETE RESTRICT,
    name text NOT NULL,
    PRIMARY KEY (sku)
);

CREATE TABLE supplier (
    supplier_id integer GENERATED ALWAYS AS IDENTITY,
    name text NOT NULL,
    details text NOT NULL,
    PRIMARY KEY (supplier_id)
);

CREATE TABLE purchase_order (
    order_id integer GENERATED ALWAYS AS IDENTITY,
    retail_company_id integer NOT NULL REFERENCES retail_company ON UPDATE CASCADE ON DELETE RESTRICT,
    supplier_id integer NOT NULL REFERENCES supplier ON UPDATE CASCADE ON DELETE RESTRICT,
    employee_id integer NOT NULL REFERENCES employee ON UPDATE CASCADE ON DELETE RESTRICT,
    created_at timestamp NOT NULL,
    PRIMARY KEY (order_id)
);

CREATE TABLE invoice (
    invoice_id integer GENERATED ALWAYS AS IDENTITY,
    warehouse_id integer NOT NULL REFERENCES warehouse ON UPDATE CASCADE ON DELETE RESTRICT,
    supplier_id integer REFERENCES supplier ON UPDATE CASCADE ON DELETE RESTRICT,
    employee_id integer NOT NULL REFERENCES employee ON UPDATE CASCADE ON DELETE RESTRICT,
    supplier_doc_no text,
    operation_type text NOT NULL,
    operated_at timestamp NOT NULL,
    PRIMARY KEY (invoice_id),
    CHECK (operation_type IN ('receipt', 'issue')),
    CHECK ((operation_type = 'receipt' AND supplier_id IS NOT NULL AND supplier_doc_no IS NOT NULL) OR
        (operation_type = 'issue' AND supplier_id IS NULL AND supplier_doc_no IS NULL))
);

CREATE TABLE delivery (
    delivery_id integer GENERATED ALWAYS AS IDENTITY,
    warehouse_id integer NOT NULL REFERENCES warehouse ON UPDATE CASCADE ON DELETE RESTRICT,
    retail_company_id integer NOT NULL REFERENCES retail_company ON UPDATE CASCADE ON DELETE RESTRICT,
    employee_id integer NOT NULL REFERENCES employee ON UPDATE CASCADE ON DELETE RESTRICT,
    created_at timestamp NOT NULL,
    PRIMARY KEY (delivery_id)
);

CREATE TABLE warehouse_transfer (
    transfer_id integer GENERATED ALWAYS AS IDENTITY,
    source_warehouse_id integer NOT NULL REFERENCES warehouse ON UPDATE CASCADE ON DELETE RESTRICT,
    target_warehouse_id integer NOT NULL REFERENCES warehouse ON UPDATE CASCADE ON DELETE RESTRICT,
    employee_id integer NOT NULL REFERENCES employee ON UPDATE CASCADE ON DELETE RESTRICT,
    created_at timestamp NOT NULL,
    PRIMARY KEY (transfer_id),
    CHECK (source_warehouse_id <> target_warehouse_id)
);

CREATE TABLE purchase_order_item (
    order_id integer REFERENCES purchase_order ON UPDATE CASCADE ON DELETE CASCADE,
    sku text REFERENCES product ON UPDATE CASCADE ON DELETE RESTRICT,
    quantity integer NOT NULL CHECK (quantity > 0),
    due_date date NOT NULL,
    PRIMARY KEY (order_id, sku)
);

CREATE TABLE warehouse_transfer_item (
    transfer_id integer REFERENCES warehouse_transfer ON UPDATE CASCADE ON DELETE CASCADE,
    sku text REFERENCES product ON UPDATE CASCADE ON DELETE RESTRICT,
    quantity integer NOT NULL CHECK (quantity > 0),
    PRIMARY KEY (transfer_id, sku)
);

CREATE TABLE delivery_item (
    delivery_id integer REFERENCES delivery ON UPDATE CASCADE ON DELETE CASCADE,
    sku text REFERENCES product ON UPDATE CASCADE ON DELETE RESTRICT,
    quantity integer NOT NULL CHECK (quantity > 0),
    unit_price numeric(12,2) NOT NULL,
    PRIMARY KEY (delivery_id, sku),
    CHECK (unit_price >= 0)
);

CREATE TABLE invoice_item (
    invoice_id integer REFERENCES invoice ON UPDATE CASCADE ON DELETE CASCADE,
    sku text REFERENCES product ON UPDATE CASCADE ON DELETE RESTRICT,
    quantity integer NOT NULL CHECK (quantity > 0),
    PRIMARY KEY (invoice_id, sku)
);

CREATE TABLE retail_curator (
    employee_id integer REFERENCES employee ON UPDATE CASCADE ON DELETE CASCADE,
    retail_company_id integer REFERENCES retail_company ON UPDATE CASCADE ON DELETE CASCADE,
    PRIMARY KEY (employee_id, retail_company_id)
);

CREATE TABLE product_in_line (
    product_line_id integer REFERENCES product_line ON UPDATE CASCADE ON DELETE CASCADE,
    sku text REFERENCES product ON UPDATE CASCADE ON DELETE CASCADE,
    PRIMARY KEY (product_line_id, sku)
);

CREATE TABLE product_in_category (
    category_id integer REFERENCES category ON UPDATE CASCADE ON DELETE CASCADE,
    sku text REFERENCES product ON UPDATE CASCADE ON DELETE CASCADE,
    PRIMARY KEY (category_id, sku)
);

CREATE TABLE procurement_staff (
    employee_id integer REFERENCES employee ON UPDATE CASCADE ON DELETE CASCADE,
    supplier_id integer REFERENCES supplier ON UPDATE CASCADE ON DELETE CASCADE,
    PRIMARY KEY (employee_id, supplier_id)
);

CREATE TABLE supplier_category (
    category_id integer REFERENCES category ON UPDATE CASCADE ON DELETE CASCADE,
    supplier_id integer REFERENCES supplier ON UPDATE CASCADE ON DELETE CASCADE,
    PRIMARY KEY (category_id, supplier_id)
);

CREATE TABLE supplier_brand (
    brand_id integer REFERENCES brand ON UPDATE CASCADE ON DELETE CASCADE,
    supplier_id integer REFERENCES supplier ON UPDATE CASCADE ON DELETE CASCADE,
    PRIMARY KEY (brand_id, supplier_id)
);

CREATE TABLE brand_category (
    category_id integer REFERENCES category ON UPDATE CASCADE ON DELETE CASCADE,
    brand_id integer REFERENCES brand ON UPDATE CASCADE ON DELETE CASCADE,
    PRIMARY KEY (category_id, brand_id)
);

CREATE TABLE line_category (
    product_line_id integer REFERENCES product_line ON UPDATE CASCADE ON DELETE CASCADE,
    category_id integer REFERENCES category ON UPDATE CASCADE ON DELETE CASCADE,
    PRIMARY KEY (product_line_id, category_id)
);

