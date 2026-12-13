-- Начальные данные для справочников и таблиц связей.
SET search_path TO lab4, pg_catalog;

INSERT INTO position (name) VALUES
    ('Заведующий складом'),
    ('Менеджер по закупкам'),
    ('Координатор склада'),
    ('Диспетчер');

INSERT INTO employee (position_id, full_name) VALUES
    ((SELECT position_id FROM position WHERE name = 'Заведующий складом'), 'Анна Волкова'),
    ((SELECT position_id FROM position WHERE name = 'Заведующий складом'), 'Илья Смирнов'),
    ((SELECT position_id FROM position WHERE name = 'Заведующий складом'), 'Мария Орлова'),
    ((SELECT position_id FROM position WHERE name = 'Заведующий складом'), 'Павел Котов'),
    ((SELECT position_id FROM position WHERE name = 'Менеджер по закупкам'), 'Елена Белова'),
    ((SELECT position_id FROM position WHERE name = 'Менеджер по закупкам'), 'Артём Соколов'),
    ((SELECT position_id FROM position WHERE name = 'Координатор склада'), 'Ольга Морозова'),
    ((SELECT position_id FROM position WHERE name = 'Координатор склада'), 'Максим Лебедев'),
    ((SELECT position_id FROM position WHERE name = 'Диспетчер'), 'Софья Фомина'),
    ((SELECT position_id FROM position WHERE name = 'Диспетчер'), 'Денис Серов');

INSERT INTO retail_company (name, address, specialization) VALUES
    ('Ангара Центр', 'ул. Полевая, 11', 'Смешанный ассортимент'),
    ('Ангара Север', 'ул. Северная, 8', 'Инструменты и освещение'),
    ('Ангара Юг', 'ул. Южная, 23', 'Товары для дома'),
    ('Ангара Запад', 'ул. Лесная, 15', 'Смешанный ассортимент');

INSERT INTO brand (name) VALUES
    ('СеверТех'),
    ('ДомЛайн'),
    ('МастерПлюс'),
    ('ЭкоСвет');
INSERT INTO category (parent_category_id, name) VALUES
    (NULL, 'Товары для дома');
INSERT INTO category (parent_category_id, name) VALUES
    ((SELECT category_id FROM category WHERE name = 'Товары для дома'), 'Кухонные принадлежности'),
    ((SELECT category_id FROM category WHERE name = 'Товары для дома'), 'Хранение'),
    ((SELECT category_id FROM category WHERE name = 'Товары для дома'), 'Инструменты'),
    ((SELECT category_id FROM category WHERE name = 'Товары для дома'), 'Освещение'),
    ((SELECT category_id FROM category WHERE name = 'Товары для дома'), 'Техника');
INSERT INTO product_line (brand_id, name) VALUES
    ((SELECT brand_id FROM brand WHERE name = 'СеверТех'), 'Бытовая техника'),
    ((SELECT brand_id FROM brand WHERE name = 'ДомЛайн'), 'Дом'),
    ((SELECT brand_id FROM brand WHERE name = 'МастерПлюс'), 'Ремонт'),
    ((SELECT brand_id FROM brand WHERE name = 'ЭкоСвет'), 'Свет');

INSERT INTO warehouse (manager_id, address, capacity, occupied_places) VALUES
    ((SELECT employee_id FROM employee WHERE full_name = 'Анна Волкова'), 'ул. Складская, 10', 900, 180),
    ((SELECT employee_id FROM employee WHERE full_name = 'Илья Смирнов'), 'ул. Транспортная, 5', 650, 190),
    ((SELECT employee_id FROM employee WHERE full_name = 'Мария Орлова'), 'ул. Промышленная, 22', 780, 250),
    ((SELECT employee_id FROM employee WHERE full_name = 'Павел Котов'), 'ул. Кольцевая, 4', 610, 210);

INSERT INTO product (sku, brand_id, warehouse_id, name) VALUES
    ('ST-01', (SELECT brand_id FROM brand WHERE name = 'СеверТех'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Складская, 10'), 'Чайник'),
    ('ST-02', (SELECT brand_id FROM brand WHERE name = 'СеверТех'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Складская, 10'), 'Тостер'),
    ('ST-03', (SELECT brand_id FROM brand WHERE name = 'СеверТех'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Транспортная, 5'), 'Блендер'),
    ('ST-04', (SELECT brand_id FROM brand WHERE name = 'СеверТех'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Транспортная, 5'), 'Весы кухонные'),
    ('ST-05', (SELECT brand_id FROM brand WHERE name = 'СеверТех'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Промышленная, 22'), 'Миксер'),
    ('ST-06', (SELECT brand_id FROM brand WHERE name = 'СеверТех'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Кольцевая, 4'), 'Термопот'),
    ('DL-01', (SELECT brand_id FROM brand WHERE name = 'ДомЛайн'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Складская, 10'), 'Контейнер 1 л'),
    ('DL-02', (SELECT brand_id FROM brand WHERE name = 'ДомЛайн'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Транспортная, 5'), 'Органайзер'),
    ('DL-03', (SELECT brand_id FROM brand WHERE name = 'ДомЛайн'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Промышленная, 22'), 'Набор контейнеров'),
    ('DL-04', (SELECT brand_id FROM brand WHERE name = 'ДомЛайн'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Промышленная, 22'), 'Сушилка для посуды'),
    ('DL-05', (SELECT brand_id FROM brand WHERE name = 'ДомЛайн'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Кольцевая, 4'), 'Разделочная доска'),
    ('DL-06', (SELECT brand_id FROM brand WHERE name = 'ДомЛайн'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Кольцевая, 4'), 'Корзина для хранения'),
    ('MP-01', (SELECT brand_id FROM brand WHERE name = 'МастерПлюс'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Складская, 10'), 'Рулетка'),
    ('MP-02', (SELECT brand_id FROM brand WHERE name = 'МастерПлюс'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Транспортная, 5'), 'Отвёртка'),
    ('MP-03', (SELECT brand_id FROM brand WHERE name = 'МастерПлюс'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Транспортная, 5'), 'Набор ключей'),
    ('MP-04', (SELECT brand_id FROM brand WHERE name = 'МастерПлюс'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Промышленная, 22'), 'Молоток'),
    ('MP-05', (SELECT brand_id FROM brand WHERE name = 'МастерПлюс'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Кольцевая, 4'), 'Уровень'),
    ('MP-06', (SELECT brand_id FROM brand WHERE name = 'МастерПлюс'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Кольцевая, 4'), 'Плоскогубцы'),
    ('ES-01', (SELECT brand_id FROM brand WHERE name = 'ЭкоСвет'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Складская, 10'), 'Лампа настольная'),
    ('ES-02', (SELECT brand_id FROM brand WHERE name = 'ЭкоСвет'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Складская, 10'), 'Светодиодная лента'),
    ('ES-03', (SELECT brand_id FROM brand WHERE name = 'ЭкоСвет'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Транспортная, 5'), 'Лампа для чтения'),
    ('ES-04', (SELECT brand_id FROM brand WHERE name = 'ЭкоСвет'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Промышленная, 22'), 'Ночник'),
    ('ES-05', (SELECT brand_id FROM brand WHERE name = 'ЭкоСвет'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Промышленная, 22'), 'Светильник'),
    ('ES-06', (SELECT brand_id FROM brand WHERE name = 'ЭкоСвет'), (SELECT warehouse_id FROM warehouse WHERE address = 'ул. Кольцевая, 4'), 'Лампа светодиодная');

INSERT INTO supplier (name, details) VALUES
    ('СеверТех Снабжение', 'Учебный контрагент 1'),
    ('ДомЛайн Опт', 'Учебный контрагент 2'),
    ('МастерПлюс Поставка', 'Учебный контрагент 3'),
    ('ЭкоСвет Трейд', 'Учебный контрагент 4');

INSERT INTO retail_curator (employee_id, retail_company_id) VALUES
    ((SELECT employee_id FROM employee WHERE full_name = 'Елена Белова'), (SELECT retail_company_id FROM retail_company WHERE name = 'Ангара Центр')),
    ((SELECT employee_id FROM employee WHERE full_name = 'Елена Белова'), (SELECT retail_company_id FROM retail_company WHERE name = 'Ангара Север')),
    ((SELECT employee_id FROM employee WHERE full_name = 'Артём Соколов'), (SELECT retail_company_id FROM retail_company WHERE name = 'Ангара Юг')),
    ((SELECT employee_id FROM employee WHERE full_name = 'Артём Соколов'), (SELECT retail_company_id FROM retail_company WHERE name = 'Ангара Запад'));
INSERT INTO procurement_staff (employee_id, supplier_id) VALUES
    ((SELECT employee_id FROM employee WHERE full_name = 'Елена Белова'), (SELECT supplier_id FROM supplier WHERE name = 'СеверТех Снабжение')),
    ((SELECT employee_id FROM employee WHERE full_name = 'Елена Белова'), (SELECT supplier_id FROM supplier WHERE name = 'ДомЛайн Опт')),
    ((SELECT employee_id FROM employee WHERE full_name = 'Артём Соколов'), (SELECT supplier_id FROM supplier WHERE name = 'МастерПлюс Поставка')),
    ((SELECT employee_id FROM employee WHERE full_name = 'Артём Соколов'), (SELECT supplier_id FROM supplier WHERE name = 'ЭкоСвет Трейд'));
INSERT INTO supplier_brand (brand_id, supplier_id) VALUES
    ((SELECT brand_id FROM brand WHERE name = 'СеверТех'), (SELECT supplier_id FROM supplier WHERE name = 'СеверТех Снабжение')),
    ((SELECT brand_id FROM brand WHERE name = 'ДомЛайн'), (SELECT supplier_id FROM supplier WHERE name = 'ДомЛайн Опт')),
    ((SELECT brand_id FROM brand WHERE name = 'МастерПлюс'), (SELECT supplier_id FROM supplier WHERE name = 'МастерПлюс Поставка')),
    ((SELECT brand_id FROM brand WHERE name = 'ЭкоСвет'), (SELECT supplier_id FROM supplier WHERE name = 'ЭкоСвет Трейд'));
INSERT INTO supplier_category (category_id, supplier_id) VALUES
    ((SELECT category_id FROM category WHERE name = 'Техника'), (SELECT supplier_id FROM supplier WHERE name = 'СеверТех Снабжение')),
    ((SELECT category_id FROM category WHERE name = 'Кухонные принадлежности'), (SELECT supplier_id FROM supplier WHERE name = 'ДомЛайн Опт')),
    ((SELECT category_id FROM category WHERE name = 'Хранение'), (SELECT supplier_id FROM supplier WHERE name = 'ДомЛайн Опт')),
    ((SELECT category_id FROM category WHERE name = 'Инструменты'), (SELECT supplier_id FROM supplier WHERE name = 'МастерПлюс Поставка')),
    ((SELECT category_id FROM category WHERE name = 'Освещение'), (SELECT supplier_id FROM supplier WHERE name = 'ЭкоСвет Трейд'));
INSERT INTO brand_category (category_id, brand_id) VALUES
    ((SELECT category_id FROM category WHERE name = 'Техника'), (SELECT brand_id FROM brand WHERE name = 'СеверТех')),
    ((SELECT category_id FROM category WHERE name = 'Кухонные принадлежности'), (SELECT brand_id FROM brand WHERE name = 'ДомЛайн')),
    ((SELECT category_id FROM category WHERE name = 'Хранение'), (SELECT brand_id FROM brand WHERE name = 'ДомЛайн')),
    ((SELECT category_id FROM category WHERE name = 'Инструменты'), (SELECT brand_id FROM brand WHERE name = 'МастерПлюс')),
    ((SELECT category_id FROM category WHERE name = 'Освещение'), (SELECT brand_id FROM brand WHERE name = 'ЭкоСвет'));
INSERT INTO line_category (product_line_id, category_id) VALUES
    ((SELECT product_line_id FROM product_line WHERE name = 'Бытовая техника'), (SELECT category_id FROM category WHERE name = 'Техника')),
    ((SELECT product_line_id FROM product_line WHERE name = 'Дом'), (SELECT category_id FROM category WHERE name = 'Кухонные принадлежности')),
    ((SELECT product_line_id FROM product_line WHERE name = 'Дом'), (SELECT category_id FROM category WHERE name = 'Хранение')),
    ((SELECT product_line_id FROM product_line WHERE name = 'Ремонт'), (SELECT category_id FROM category WHERE name = 'Инструменты')),
    ((SELECT product_line_id FROM product_line WHERE name = 'Свет'), (SELECT category_id FROM category WHERE name = 'Освещение'));

-- В начальном наборе у каждого бренда по одной товарной линии.
INSERT INTO product_in_line (product_line_id, sku)
SELECT l.product_line_id, p.sku
FROM product AS p
JOIN product_line AS l ON l.brand_id = p.brand_id;

INSERT INTO product_in_category (category_id, sku)
SELECT c.category_id, p.sku
FROM product AS p
JOIN brand AS b ON b.brand_id = p.brand_id
JOIN category AS c ON c.name = CASE
    WHEN b.name = 'СеверТех' THEN 'Техника'
    WHEN p.sku IN ('DL-04', 'DL-05') THEN 'Кухонные принадлежности'
    WHEN b.name = 'ДомЛайн' THEN 'Хранение'
    WHEN b.name = 'МастерПлюс' THEN 'Инструменты'
    ELSE 'Освещение'
END;
