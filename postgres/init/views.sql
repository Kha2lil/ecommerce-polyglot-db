-- ============================================================================
-- 06_views.sql : Role-Based Views for Storefront, Staff & Admin (Component A)
-- ============================================================================

-- 1. Customer Storefront Catalog View
CREATE OR REPLACE VIEW vw_storefront_catalog AS
SELECT
    p.product_id,
    p.sku,
    p.name AS product_name,
    c.name AS category_name,
    c.slug AS category_slug,
    p.description,
    p.unit_price,
    CASE WHEN p.stock_qty > 0 THEN TRUE ELSE FALSE END AS in_stock,
    p.tags,
    p.avg_rating,
    p.review_count
FROM products p
JOIN categories c ON p.category_id = c.category_id
WHERE p.is_active = TRUE;

-- 2. Customer Order History Summary View
CREATE OR REPLACE VIEW vw_customer_order_history AS
SELECT
    o.order_id,
    o.customer_id,
    u.full_name AS customer_name,
    o.order_date,
    o.status,
    (o.shipping_address).city AS delivery_city,
    (o.shipping_address).wilaya AS delivery_wilaya,
    o.subtotal_amount,
    o.shipping_fee,
    o.total_amount,
    pay.payment_method,
    pay.card_last_four,
    pay.payment_status
FROM orders o
JOIN customers u ON o.customer_id = u.user_id
LEFT JOIN payments pay ON o.order_id = pay.order_id;

-- 3. Staff Low-Stock Alerts View
CREATE OR REPLACE VIEW vw_staff_inventory_alerts AS
SELECT
    a.alert_id,
    p.product_id,
    p.sku,
    p.name AS product_name,
    p.stock_qty AS live_stock,
    s.employee_code,
    s.full_name AS assigned_staff,
    s.email AS staff_email,
    a.is_resolved,
    a.created_at AS alerted_at
FROM low_stock_alerts a
JOIN products p ON a.product_id = p.product_id
JOIN staff_members s ON a.managed_by_staff_id = s.user_id
WHERE a.is_resolved = FALSE;

-- 4. Admin Revenue & Category Sales Analytics View
CREATE OR REPLACE VIEW vw_admin_category_sales AS
SELECT
    c.category_id,
    c.name AS category_name,
    c.slug AS category_slug,
    COUNT(DISTINCT o.order_id) AS total_orders,
    COALESCE(SUM(oi.quantity), 0) AS units_sold,
    COALESCE(SUM(oi.quantity * oi.unit_price), 0.00) AS gross_revenue
FROM categories c
LEFT JOIN products p ON c.category_id = p.category_id
LEFT JOIN order_items oi ON p.product_id = oi.product_id
LEFT JOIN orders o ON oi.order_id = o.order_id
    AND o.status IN ('paid', 'shipped', 'delivered')
GROUP BY c.category_id, c.name, c.slug
ORDER BY gross_revenue DESC;