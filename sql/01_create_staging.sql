-- ============================================================
-- STAGING LAYER: dữ liệu thô, gần như copy nguyên từ nguồn
-- (POS -> sales, ERP -> employee/inventory, CRM -> customer, GSheet -> store)
-- ============================================================
CREATE SCHEMA IF NOT EXISTS staging;

DROP TABLE IF EXISTS staging.stg_store;
CREATE TABLE staging.stg_store (
    store_id     TEXT,
    store_name   TEXT,
    province     TEXT,
    open_date    DATE
);

DROP TABLE IF EXISTS staging.stg_product;
CREATE TABLE staging.stg_product (
    product_id   TEXT,
    product_name TEXT,
    category     TEXT,
    brand        TEXT,
    cost         NUMERIC,
    price        NUMERIC
);

DROP TABLE IF EXISTS staging.stg_customer;
CREATE TABLE staging.stg_customer (
    customer_id   TEXT,
    customer_name TEXT,
    gender        TEXT,
    birthday      DATE,
    province      TEXT,
    member_level  TEXT,
    signup_date   DATE
);

DROP TABLE IF EXISTS staging.stg_employee;
CREATE TABLE staging.stg_employee (
    employee_id   TEXT,
    employee_name TEXT,
    store_id      TEXT,
    position      TEXT,
    hire_date     DATE
);

DROP TABLE IF EXISTS staging.stg_sales;
CREATE TABLE staging.stg_sales (
    invoice_id       TEXT,
    store_id         TEXT,
    customer_id      TEXT,
    product_id       TEXT,
    product_name_raw TEXT,
    quantity         INT,
    unit_price       NUMERIC,
    discount_pct     NUMERIC,
    sale_datetime    TIMESTAMP
);

DROP TABLE IF EXISTS staging.stg_inventory;
CREATE TABLE staging.stg_inventory (
    store_id      TEXT,
    product_id    TEXT,
    stock_date    DATE,
    received_qty  INT,
    sold_qty      INT,
    remaining_qty INT
);
