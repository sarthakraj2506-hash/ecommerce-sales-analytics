-- =====================================================================
-- E-COMMERCE SALES & PROFITABILITY ANALYTICS
-- Database: MySQL 8.0+
-- Schema for a D2C apparel brand (orders, customers, products, marketing)
-- =====================================================================

CREATE DATABASE IF NOT EXISTS d2c_analytics;
USE d2c_analytics;

CREATE TABLE customers (
    customer_id     INT PRIMARY KEY,
    first_order_dt  DATE NOT NULL,
    city            VARCHAR(60),
    state           VARCHAR(60),
    acq_channel     VARCHAR(30)            -- Meta Ads / Google / Organic / Referral
);

CREATE TABLE products (
    product_id      INT PRIMARY KEY,
    product_name    VARCHAR(120),
    category        VARCHAR(40),           -- Jeans / Jackets / Shirts / Accessories
    unit_cost       DECIMAL(10,2),
    list_price      DECIMAL(10,2)
);

CREATE TABLE orders (
    order_id        INT PRIMARY KEY,
    customer_id     INT NOT NULL,
    order_dt        DATETIME NOT NULL,
    order_status    VARCHAR(20),           -- delivered / returned / cancelled
    payment_method  VARCHAR(20),           -- prepaid / COD
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

CREATE TABLE order_items (
    order_id        INT,
    product_id      INT,
    qty             INT,
    unit_price      DECIMAL(10,2),         -- actual selling price after discount
    PRIMARY KEY (order_id, product_id),
    FOREIGN KEY (order_id)   REFERENCES orders(order_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

CREATE TABLE marketing_spend (
    spend_dt        DATE,
    channel         VARCHAR(30),
    spend_inr       DECIMAL(12,2),
    PRIMARY KEY (spend_dt, channel)
);

-- Helpful indexes for the analysis queries
CREATE INDEX idx_orders_dt        ON orders(order_dt);
CREATE INDEX idx_orders_customer  ON orders(customer_id);
CREATE INDEX idx_items_product    ON order_items(product_id);
