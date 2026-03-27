-- 1. CREATE TABLES

CREATE TABLE orders(
  order_id TEXT,
  customer_id TEXT,
  order_status TEXT,
  order_purchase_timestamp TIMESTAMP
);

CREATE TABLE customers(
  customer_id TEXT,
  customer_unique_id TEXT,
  customer_zip_code_prefix INT,
  customer_city TEXT,
  customer_state TEXT
);

CREATE TABLE order_items(
   order_id TEXT,
   order_item_id INT,
   product_id TEXT,
   seller_id TEXT,
   shipping_limit_date TIMESTAMP,
   price NUMERIC,
   freight_value NUMERIC
);

CREATE TABLE sellers(
    seller_id TEXT,
    seller_zip_code_prefix INT,
    seller_city TEXT,
    seller_state TEXT
);

-- 2. DATA VALIDATION

SELECT COUNT(*) AS total_orders FROM orders;

SELECT *
FROM orders
WHERE order_delivered_customer_date IS NULL;

SELECT order_id, COUNT(*)
FROM orders
GROUP BY order_id
HAVING COUNT(*) > 1;

-- 3. DATA CLEANING

CREATE TABLE orders_clean AS
SELECT *
FROM orders
WHERE order_status = 'delivered';

-- Validate timestamps
SELECT *
FROM orders_clean
WHERE order_delivered_customer_date < order_purchase_timestamp;

-- 4. DATA JOINING

CREATE TABLE supply_chain_data AS
SELECT 
   o.order_id,
   o.customer_id,
   c.customer_state,

   oi.seller_id,
   oi.product_id,
   s.seller_state,
   
   oi.price,
   oi.freight_value,

   o.order_purchase_timestamp,
   o.order_delivered_customer_date,
   o.order_estimated_delivery_date

FROM orders_clean o
JOIN customers c 
ON o.customer_id = c.customer_id
JOIN order_items oi 
ON o.order_id = oi.order_id
JOIN sellers s 
ON oi.seller_id = s.seller_id;

-- 5. FEATURE ENGINEERING

CREATE TABLE supply_chain_final AS
SELECT 
  *,
  
  EXTRACT(DAY FROM (order_delivered_customer_date - order_purchase_timestamp)) AS delivery_days,

  EXTRACT(DAY FROM (order_delivered_customer_date - order_estimated_delivery_date)) AS delay_days,

  CASE 
    WHEN EXTRACT(DAY FROM (order_delivered_customer_date - order_estimated_delivery_date)) < 0 THEN 'Early'
    WHEN EXTRACT(DAY FROM (order_delivered_customer_date - order_estimated_delivery_date)) = 0 THEN 'On-time'
    ELSE 'Delayed'
  END AS delivery_status  

FROM supply_chain_data;

-- 6. KPI ANALYSIS

-- Total Orders
SELECT COUNT(DISTINCT order_id) AS total_orders
FROM supply_chain_final;

-- Delivery Distribution
SELECT 
   delivery_status,
   COUNT(*) AS total_orders
FROM supply_chain_final
GROUP BY delivery_status;

-- On-Time Delivery %
SELECT
   COUNT(CASE WHEN delivery_status IN ('Early', 'On-time') THEN 1 END) * 100.0
   / COUNT(*) AS delivery_percentage
FROM supply_chain_final;

-- Avg Delivery Time
SELECT ROUND(AVG(delivery_days), 2) AS avg_delivery_days
FROM supply_chain_final;

-- Avg Delay
SELECT ROUND(AVG(delay_days),2) AS avg_delay_days
FROM supply_chain_final;

-- 7. Query Analysis

-- State-level delays
SELECT
   customer_state,
   ROUND(AVG(delay_days),2) AS avg_delay
FROM supply_chain_final
GROUP BY customer_state
ORDER BY avg_delay DESC;

-- Seller performance
SELECT
  seller_id,
  COUNT(*) AS total_orders,
  ROUND(AVG(delay_days), 2) AS avg_delay
FROM supply_chain_final
GROUP BY seller_id
ORDER BY avg_delay DESC;

-- Seller state analysis
SELECT 
  seller_state,
  ROUND(AVG(delay_days), 2) AS avg_delay
FROM supply_chain_final
GROUP BY seller_state
ORDER BY avg_delay DESC;

-- Monthly trends
SELECT 
  DATE_TRUNC('month', order_purchase_timestamp) AS month,
  COUNT(*) AS total_orders
FROM supply_chain_final
GROUP BY month
ORDER BY month;

-- Delivery distribution %
SELECT 
   delivery_status,
   COUNT(*) AS total_orders,
   ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) AS percentage
FROM supply_chain_final
GROUP BY delivery_status;
