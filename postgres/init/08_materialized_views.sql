-- ============================================================================
-- 08_materialized_views.sql : Materialized View for Sales Analytics (Component A)
-- ============================================================================

CREATE MATERIALIZED VIEW mv_product_sales_summary AS
SELECT
    p.product_id,
    p.name                                           AS product_name,
    c.name                                           AS category_name,
    COALESCE(SUM(oi.quantity), 0)                    AS units_sold,
    COALESCE(SUM(oi.quantity * oi.unit_price), 0.00) AS revenue
FROM products p
JOIN categories c ON p.category_id = c.category_id
LEFT JOIN order_items oi ON oi.product_id = p.product_id
GROUP BY p.product_id, p.name, c.name
WITH DATA;

-- فهرس فريد يسمح بالتحديث بدون قفل القراءة (REFRESH ... CONCURRENTLY)
CREATE UNIQUE INDEX ux_mv_product_sales ON mv_product_sales_summary (product_id);