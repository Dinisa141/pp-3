-- =====================================================
-- Анализ производительности и оптимизация
-- СУБД: PostgreSQL 14+
-- =====================================================

-- 1) Тестовые данные (минимальный набор)
INSERT INTO categories(category_name) VALUES
('Ноутбуки'), ('Смартфоны'), ('Периферия')
ON CONFLICT (category_name) DO NOTHING;

INSERT INTO suppliers(supplier_name, contact_email, phone) VALUES
('TechSupply LLC', 'sales@techsupply.com', '+7-900-100-10-10'),
('Global Devices', 'info@globaldevices.com', '+7-900-200-20-20')
ON CONFLICT (supplier_name) DO NOTHING;

INSERT INTO products(product_name, category_id, supplier_id, sku, unit_price, stock_qty)
SELECT
    'Lenovo ThinkBook 14',
    c.category_id,
    s.supplier_id,
    'NB-LEN-THBK-14',
    65000,
    10
FROM categories c, suppliers s
WHERE c.category_name = 'Ноутбуки'
  AND s.supplier_name = 'TechSupply LLC'
ON CONFLICT (sku) DO NOTHING;

-- 2) Анализ запроса ДО оптимизации (пример)
EXPLAIN ANALYZE
SELECT p.product_id, p.product_name, p.unit_price
FROM products p
WHERE p.category_id = (
    SELECT category_id FROM categories WHERE category_name = 'Ноутбуки'
)
AND p.unit_price > 50000
ORDER BY p.unit_price DESC;

-- 3) Дополнительный индекс для ускорения фильтра + сортировки
CREATE INDEX IF NOT EXISTS idx_products_category_price
    ON products(category_id, unit_price DESC);

-- 4) Анализ того же запроса ПОСЛЕ оптимизации
EXPLAIN ANALYZE
SELECT p.product_id, p.product_name, p.unit_price
FROM products p
WHERE p.category_id = (
    SELECT category_id FROM categories WHERE category_name = 'Ноутбуки'
)
AND p.unit_price > 50000
ORDER BY p.unit_price DESC;

-- 5) Рекомендации администратора:
--    - Регулярно обновлять статистику: ANALYZE;
--    - Периодически выполнять VACUUM (или использовать autovacuum);
--    - Переписывать запросы с избыточными подзапросами на JOIN при необходимости.

ANALYZE categories;
ANALYZE suppliers;
ANALYZE products;
ANALYZE deliveries;
