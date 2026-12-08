-- ============================================================================
-- component_c_benchmarks.sql : Volume Generation & Performance Tuning (Part C)
-- ============================================================================
\timing on

-- ----------------------------------------------------------------------------
-- 1. SYNTHETIC HIGH-VOLUME DATA GENERATION (Idempotent via ON CONFLICT)
-- ----------------------------------------------------------------------------
DO $$
BEGIN
    RAISE NOTICE '=== [1/4] Seeding synthetic scale-up dataset (5k customers, 50k products, 100k orders, 200k order_items) ===';
END $$;

-- 1A. 5,000 Synthetic Customers
INSERT INTO customers (email, password_hash, full_name, loyalty_points, phone)
SELECT
    'bench_cust_' || g || '@bench.dz',
    'hash_bench_' || g,
    'Benchmark Customer ' || g,
    (g % 500),
    '0550' || LPAD((g % 1000000)::TEXT, 6, '0')
FROM generate_series(1, 5000) AS g
ON CONFLICT (email) DO NOTHING;

-- 1B. 50,000 Synthetic Products (for GIN tag containment benchmark)
INSERT INTO products (managed_by_staff_id, category_id, sku, name, description, unit_price, stock_qty, tags)
SELECT
    2,
    (g % 4) + 1,
    'BENCH-SKU-' || LPAD(g::TEXT, 5, '0'),
    'Benchmark Hardware Item #' || g,
    'Synthetic catalog item generated for Component C index benchmarking',
    (1500 + (g % 250000))::NUMERIC(10,2),
    25,
    CASE (g % 5)
        WHEN 0 THEN ARRAY['laptop', 'ultrabook', 'workstation']
        WHEN 1 THEN ARRAY['keyboard', 'mechanical', 'wireless']
        WHEN 2 THEN ARRAY['mouse', 'ergonomic', 'bluetooth']
        WHEN 3 THEN ARRAY['headphones', 'anc', 'studio']
        ELSE        ARRAY['laptop', 'gaming', 'oled']
    END
FROM generate_series(1, 50000) AS g
ON CONFLICT (sku) DO NOTHING;

-- 1C. 100,000 Orders & 200,000 Order Items (only if not already scaled up)
DO $$
DECLARE
    v_order_count INT;
    v_min_cust_id INT;
    v_max_cust_id INT;
    v_min_prod_id INT;
BEGIN
    SELECT COUNT(*) INTO v_order_count FROM orders;
    IF v_order_count < 10000 THEN
        SELECT MIN(user_id), MAX(user_id) INTO v_min_cust_id, v_max_cust_id FROM customers;
        SELECT MIN(product_id) INTO v_min_prod_id FROM products;

        WITH inserted_orders AS (
            INSERT INTO orders (customer_id, order_date, status, shipping_address, subtotal_amount, shipping_fee, total_amount)
            SELECT
                v_min_cust_id + (g % (v_max_cust_id - v_min_cust_id + 1)),
                TIMESTAMP '2025-01-01 00:00:00' + ((g % 730) || ' days')::INTERVAL + ((g % 86400) || ' seconds')::INTERVAL,
                (ARRAY['delivered', 'shipped', 'paid', 'pending', 'cancelled'])[1 + (g % 5)]::order_status_enum,
                ROW('Street ' || (g % 200), 'Constantine', 'Constantine', '25000', 'Algeria')::address_type,
                50000.00,
                500.00,
                50500.00
            FROM generate_series(1, 100000) AS g
            RETURNING order_id
        )
        INSERT INTO order_items (order_id, product_id, quantity, unit_price)
        SELECT
            io.order_id,
            v_min_prod_id + ((io.order_id + item_offset) % 50000),
            1 + (io.order_id % 3),
            25000.00
        FROM inserted_orders io
        CROSS JOIN (VALUES (0), (1)) AS offsets(item_offset);
    END IF;
END $$;

-- Drop benchmark indexes first if script is re-run so BEFORE timings are genuine
DROP INDEX IF EXISTS idx_orders_status_date;
DROP INDEX IF EXISTS idx_order_items_product_covering;
DROP INDEX IF EXISTS idx_products_tags_gin;

ANALYZE customers;
ANALYZE products;
ANALYZE orders;
ANALYZE order_items;

-- ----------------------------------------------------------------------------
-- 2. BEFORE TUNING: BASELINE EXECUTION PLANS (EXPLAIN ANALYZE, BUFFERS)
-- ----------------------------------------------------------------------------
DO $$ BEGIN RAISE NOTICE '=== [2/4] BEFORE TUNING: Baseline Query Plans (Unindexed) ==='; END $$;

-- Q1 (BEFORE): Recent Q4 2026 Delivered Orders Revenue Summary
EXPLAIN (ANALYZE, BUFFERS)
SELECT COUNT(*) AS delivered_orders, SUM(total_amount) AS gross_revenue
FROM orders
WHERE status = 'delivered'
  AND order_date >= '2026-10-01 00:00:00';

-- Q2 (BEFORE): Product Sales Aggregation on Leading-Miss Composite PK (order_items)
EXPLAIN (ANALYZE, BUFFERS)
SELECT product_id, SUM(quantity) AS total_units, SUM(quantity * unit_price) AS total_sales
FROM order_items
WHERE product_id = 1
GROUP BY product_id;

-- Q3 (BEFORE): Multi-Tag Array Containment Filter on 50k Products
EXPLAIN (ANALYZE, BUFFERS)
SELECT product_id, sku, name, unit_price
FROM products
WHERE tags @> ARRAY['gaming', 'oled'];

-- ----------------------------------------------------------------------------
-- 3. INDEX TUNING (Composite Covering B-Tree + FK Covering B-Tree + GIN)
-- ----------------------------------------------------------------------------
DO $$ BEGIN RAISE NOTICE '=== [3/4] Creating B-Tree, Covering (INCLUDE), and GIN Indexes ==='; END $$;

CREATE INDEX idx_orders_status_date
    ON orders (status, order_date DESC)
    INCLUDE (total_amount);

CREATE INDEX idx_order_items_product_covering
    ON order_items (product_id)
    INCLUDE (quantity, unit_price);

CREATE INDEX idx_products_tags_gin
    ON products USING GIN (tags);

ANALYZE orders;
ANALYZE order_items;
ANALYZE products;

-- ----------------------------------------------------------------------------
-- 4. AFTER TUNING: OPTIMIZED EXECUTION PLANS & MATERIALIZED VIEW REFRESH
-- ----------------------------------------------------------------------------
DO $$ BEGIN RAISE NOTICE '=== [4/4] AFTER TUNING: Optimized Query Plans & MV Benchmark ==='; END $$;

-- Q1 (AFTER): Uses Index Only Scan on idx_orders_status_date
EXPLAIN (ANALYZE, BUFFERS)
SELECT COUNT(*) AS delivered_orders, SUM(total_amount) AS gross_revenue
FROM orders
WHERE status = 'delivered'
  AND order_date >= '2026-10-01 00:00:00';

-- Q2 (AFTER): Uses Index Only Scan on idx_order_items_product_covering
EXPLAIN (ANALYZE, BUFFERS)
SELECT product_id, SUM(quantity) AS total_units, SUM(quantity * unit_price) AS total_sales
FROM order_items
WHERE product_id = 1
GROUP BY product_id;

-- Q3 (AFTER): Uses Bitmap Index Scan on idx_products_tags_gin
EXPLAIN (ANALYZE, BUFFERS)
SELECT product_id, sku, name, unit_price
FROM products
WHERE tags @> ARRAY['gaming', 'oled'];

-- Q4: Materialized View Concurrent Refresh & O(1) Lookup
REFRESH MATERIALIZED VIEW CONCURRENTLY mv_product_sales_summary;

EXPLAIN (ANALYZE, BUFFERS)
SELECT product_id, product_name, category_name, units_sold, revenue
FROM mv_product_sales_summary
ORDER BY revenue DESC
LIMIT 10;
