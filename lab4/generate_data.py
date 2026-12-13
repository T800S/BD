import argparse
from collections import defaultdict
from datetime import date, datetime, time, timedelta
from decimal import Decimal
from random import Random

PRODUCTS = {
    (1, 1): ("ST-01", "ST-02"), (1, 2): ("ST-03", "ST-04"),
    (1, 3): ("ST-05",), (1, 4): ("ST-06",),
    (2, 1): ("DL-01",), (2, 2): ("DL-02",),
    (2, 3): ("DL-03", "DL-04"), (2, 4): ("DL-05", "DL-06"),
    (3, 1): ("MP-01",), (3, 2): ("MP-02", "MP-03"),
    (3, 3): ("MP-04",), (3, 4): ("MP-05", "MP-06"),
    (4, 1): ("ES-01", "ES-02"), (4, 2): ("ES-03",),
    (4, 3): ("ES-04", "ES-05"), (4, 4): ("ES-06",),
}



FIXTURES = {
    "retail_company": ("name", {
        1: "Ангара Центр", 2: "Ангара Север", 3: "Ангара Юг", 4: "Ангара Запад",
    }),
    "supplier": ("name", {
        1: "СеверТех Снабжение", 2: "ДомЛайн Опт", 3: "МастерПлюс Поставка", 4: "ЭкоСвет Трейд",
    }),
    "warehouse": ("address", {
        1: "ул. Складская, 10", 2: "ул. Транспортная, 5",
        3: "ул. Промышленная, 22", 4: "ул. Кольцевая, 4",
    }),
    "employee": ("full_name", {
        5: "Елена Белова", 6: "Артём Соколов", 7: "Ольга Морозова",
        8: "Максим Лебедев", 9: "Софья Фомина", 10: "Денис Серов",
    }),
}


DOCUMENTS = (
    ("purchase_order", "order_id",
     ("retail_company_id", "supplier_id", "employee_id", "created_at"),
     ("retail_company", "supplier", "employee", None),
     ("sku", "quantity", "due_date")),
    ("invoice", "invoice_id",
     ("warehouse_id", "supplier_id", "employee_id", "supplier_doc_no", "operation_type", "operated_at"),
     ("warehouse", "supplier", "employee", None, None, None),
     ("sku", "quantity")),
    ("delivery", "delivery_id",
     ("warehouse_id", "retail_company_id", "employee_id", "created_at"),
     ("warehouse", "retail_company", "employee", None),
     ("sku", "quantity", "unit_price")),
    ("warehouse_transfer", "transfer_id",
     ("source_warehouse_id", "target_warehouse_id", "employee_id", "created_at"),
     ("warehouse", "warehouse", "employee", None),
     ("sku", "quantity")),
)


def generate(seed, end_date):
    rng = Random(seed)
    rows = defaultdict(list)
    stock = defaultdict(int)
    groups = list(PRODUCTS)
    for i in range(1, 145):
        baseline = i <= len(groups)
        supplier, warehouse = groups[i - 1] if baseline else rng.choice(groups)
        age = 89 if baseline else rng.randint(4, 81)
        ordered_at = end_date - timedelta(days=age)
        received_at = ordered_at + timedelta(days=rng.randint(1, 3))
        company = (i - 1) % 4 + 1
        rows["purchase_order"].append((i, company, supplier, rng.choice((5, 6)),
                                       datetime.combine(ordered_at, time(9))))
        rows["invoice"].append((i, warehouse, supplier, rng.choice((7, 8)),
                                f"SUP-{supplier}-{i:04d}", "receipt",
                                datetime.combine(received_at, time(10))))
        for sku in PRODUCTS[supplier, warehouse]:
            qty = rng.randint(160, 220) if baseline else rng.randint(35, 95)
            if baseline:
                stock[warehouse, sku] += qty
            due_date = ordered_at + timedelta(days=rng.choice((2, 4, 6)))
            rows["purchase_order_item"].append((i, sku, qty, due_date))
            rows["invoice_item"].append((i, sku, qty))

    goods = sorted({sku for group in PRODUCTS.values() for sku in group})

    def choose(warehouse):
        available = [sku for sku in goods if stock[warehouse, sku] >= 5]
        return rng.sample(available, min(2, len(available)))

    for i in range(1, 97):
        day = end_date - timedelta(days=(96 - i) // 2)
        source = (i - 1) % 4 + 1
        company = (i // 4) % 4 + 1
        if i <= 64:
            target = source % 4 + 1
            products = choose(source)
            rows["warehouse_transfer"].append((i, source, target, rng.choice((7, 8)),
                                               datetime.combine(day, time(11))))
            for sku in products:
                qty = rng.randint(2, min(9, stock[source, sku]))
                rows["warehouse_transfer_item"].append((i, sku, qty))
                stock[source, sku] -= qty
                stock[target, sku] += qty

        issued_at = datetime.combine(day, time(15))
        invoice_group = 144 + i
        dispatcher = rng.choice((9, 10))
        rows["delivery"].append((i, source, company, dispatcher, issued_at))
        rows["invoice"].append((invoice_group, source, None, dispatcher, None, "issue", issued_at))
        for sku in choose(source):
            qty = rng.randint(1, min(8, stock[source, sku]))
            price = Decimal(f"{rng.randint(100, 2400)}.{rng.choice(('00', '50', '90'))}")
            rows["delivery_item"].append((i, sku, qty, price))
            rows["invoice_item"].append((invoice_group, sku, qty))
            stock[source, sku] -= qty
    return rows


def literal(value):
    if value is None:
        return "NULL"
    if isinstance(value, (int, Decimal)):
        return str(value)
    if isinstance(value, datetime):
        return f"TIMESTAMP '{value.isoformat(sep=' ')}'"
    if isinstance(value, date):
        return f"DATE '{value.isoformat()}'"
    return "'" + value.replace("'", "''") + "'"


def reference(table, number):
    if table is None or number is None:
        return literal(number)
    column, names = FIXTURES[table]
    return f"(SELECT {table}_id FROM {table} WHERE {column} = {literal(names[number])})"


def print_documents(rows):
    for table, key, columns, references, item_columns in DOCUMENTS:
        item_table = table + "_item"
        items = defaultdict(list)
        for group, *values in rows[item_table]:
            items[group].append(values)
        print(f"\n-- {table}: PostgreSQL выдаёт номер, RETURNING передаёт его строкам документа.")
        for group, *values in rows[table]:
            header = ", ".join(reference(ref, value) for ref, value in zip(references, values))
            item_values = [f"    ({', '.join(map(literal, item))})" for item in items[group]]
            print("WITH new_document AS (")
            print(f"    INSERT INTO {table} ({', '.join(columns)})")
            print(f"    VALUES ({header})")
            print(f"    RETURNING {key}")
            print(")")
            print(f"INSERT INTO {item_table} ({key}, {', '.join(item_columns)})")
            print(f"SELECT d.{key}, {', '.join('v.' + column for column in item_columns)}")
            print("FROM new_document AS d CROSS JOIN (VALUES")
            print(",\n".join(item_values))
            print(f") AS v ({', '.join(item_columns)});\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seed", type=int, default=13)
    parser.add_argument("--base-date", type=date.fromisoformat, default=date.today(),
                        help="Конечная дата выборки в формате ГГГГ-ММ-ДД")
    args = parser.parse_args()
    rows = generate(args.seed, args.base_date)
    print("SET search_path TO lab4, pg_catalog;")
    print_documents(rows)


if __name__ == "__main__":
    main()
