-- =====================================================
-- Проект: Администрирование и оптимизация БД учета товаров
-- СУБД: PostgreSQL 14+
-- =====================================================

-- 1) Создание БД (выполняется администратором отдельно):
-- CREATE DATABASE goods_accounting_db;

-- Подключение к БД:
-- \c goods_accounting_db;

-- 2) Таблицы
DROP TABLE IF EXISTS deliveries CASCADE;
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS suppliers CASCADE;
DROP TABLE IF EXISTS categories CASCADE;

CREATE TABLE categories (
    category_id      BIGSERIAL PRIMARY KEY,
    category_name    VARCHAR(120) NOT NULL UNIQUE,
    created_at       TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE suppliers (
    supplier_id      BIGSERIAL PRIMARY KEY,
    supplier_name    VARCHAR(180) NOT NULL,
    contact_email    VARCHAR(180),
    phone            VARCHAR(30),
    is_active        BOOLEAN NOT NULL DEFAULT TRUE,
    created_at       TIMESTAMP NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_suppliers_name UNIQUE (supplier_name)
);

CREATE TABLE products (
    product_id       BIGSERIAL PRIMARY KEY,
    product_name     VARCHAR(200) NOT NULL,
    category_id      BIGINT NOT NULL REFERENCES categories(category_id),
    supplier_id      BIGINT NOT NULL REFERENCES suppliers(supplier_id),
    sku              VARCHAR(80) NOT NULL UNIQUE,
    unit_price       NUMERIC(12,2) NOT NULL CHECK (unit_price >= 0),
    stock_qty        INTEGER NOT NULL DEFAULT 0 CHECK (stock_qty >= 0),
    created_at       TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE deliveries (
    delivery_id      BIGSERIAL PRIMARY KEY,
    product_id       BIGINT NOT NULL REFERENCES products(product_id),
    supplier_id      BIGINT NOT NULL REFERENCES suppliers(supplier_id),
    delivery_date    DATE NOT NULL DEFAULT CURRENT_DATE,
    quantity         INTEGER NOT NULL CHECK (quantity > 0),
    purchase_price   NUMERIC(12,2) NOT NULL CHECK (purchase_price >= 0),
    created_at       TIMESTAMP NOT NULL DEFAULT NOW()
);

-- 3) Индексация ключевых полей
CREATE INDEX idx_products_category_id ON products(category_id);
CREATE INDEX idx_products_supplier_id ON products(supplier_id);
CREATE INDEX idx_products_name ON products(product_name);
CREATE INDEX idx_deliveries_product_id ON deliveries(product_id);
CREATE INDEX idx_deliveries_supplier_id ON deliveries(supplier_id);
CREATE INDEX idx_deliveries_date ON deliveries(delivery_date);

-- 4) Представления (VIEW)
CREATE OR REPLACE VIEW vw_products_full AS
SELECT
    p.product_id,
    p.product_name,
    p.sku,
    c.category_name,
    s.supplier_name,
    p.unit_price,
    p.stock_qty,
    p.updated_at
FROM products p
JOIN categories c ON c.category_id = p.category_id
JOIN suppliers s ON s.supplier_id = p.supplier_id;

CREATE OR REPLACE VIEW vw_supplier_delivery_stats AS
SELECT
    s.supplier_id,
    s.supplier_name,
    COUNT(d.delivery_id) AS deliveries_count,
    COALESCE(SUM(d.quantity), 0) AS total_units_delivered,
    COALESCE(SUM(d.quantity * d.purchase_price), 0)::NUMERIC(14,2) AS total_purchase_amount
FROM suppliers s
LEFT JOIN deliveries d ON d.supplier_id = s.supplier_id
GROUP BY s.supplier_id, s.supplier_name;

-- 5) Триггер для автоматического обновления поля updated_at
CREATE OR REPLACE FUNCTION trg_set_products_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at := NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS before_products_update_set_updated_at ON products;
CREATE TRIGGER before_products_update_set_updated_at
BEFORE UPDATE ON products
FOR EACH ROW
EXECUTE FUNCTION trg_set_products_updated_at();

-- 6) Хранимая процедура (функция) для регистрации поставки
CREATE OR REPLACE FUNCTION add_delivery(
    p_product_id BIGINT,
    p_supplier_id BIGINT,
    p_quantity INTEGER,
    p_purchase_price NUMERIC(12,2),
    p_delivery_date DATE DEFAULT CURRENT_DATE
)
RETURNS BIGINT AS $$
DECLARE
    v_delivery_id BIGINT;
BEGIN
    IF p_quantity <= 0 THEN
        RAISE EXCEPTION 'Quantity must be > 0';
    END IF;

    INSERT INTO deliveries (product_id, supplier_id, quantity, purchase_price, delivery_date)
    VALUES (p_product_id, p_supplier_id, p_quantity, p_purchase_price, p_delivery_date)
    RETURNING delivery_id INTO v_delivery_id;

    UPDATE products
    SET stock_qty = stock_qty + p_quantity
    WHERE product_id = p_product_id;

    RETURN v_delivery_id;
END;
$$ LANGUAGE plpgsql;

-- 7) Роли и разграничение прав
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'db_admin_role') THEN
        CREATE ROLE db_admin_role;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'db_operator_role') THEN
        CREATE ROLE db_operator_role;
    END IF;
END $$;

GRANT CONNECT ON DATABASE goods_accounting_db TO db_admin_role, db_operator_role;
GRANT USAGE ON SCHEMA public TO db_admin_role, db_operator_role;

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO db_admin_role;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO db_admin_role;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO db_admin_role;

GRANT SELECT ON categories, suppliers, products, deliveries TO db_operator_role;
GRANT INSERT, UPDATE ON products, deliveries TO db_operator_role;
GRANT EXECUTE ON FUNCTION add_delivery(BIGINT, BIGINT, INTEGER, NUMERIC, DATE) TO db_operator_role;

REVOKE DELETE ON categories, suppliers, products, deliveries FROM db_operator_role;

-- Пример назначения ролей пользователям:
-- CREATE USER ivan_admin WITH PASSWORD 'StrongPass1!';
-- CREATE USER olga_operator WITH PASSWORD 'StrongPass2!';
-- GRANT db_admin_role TO ivan_admin;
-- GRANT db_operator_role TO olga_operator;
