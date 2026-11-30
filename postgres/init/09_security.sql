-- ============================================================================
-- security.sql : Roles, Privileges & Row-Level Security (Component A)
-- ============================================================================

-- 1. الأدوار حسب المستخدمين الفعليين
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'db_customer') THEN
        CREATE ROLE db_customer NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'db_staff') THEN
        CREATE ROLE db_staff NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'db_admin') THEN
        CREATE ROLE db_admin NOLOGIN;
    END IF;
END $$;

GRANT USAGE ON SCHEMA public TO db_customer, db_staff, db_admin;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO db_customer, db_staff, db_admin;

-- ============================================================================
-- 2. صلاحيات الزبون (db_customer)
-- ============================================================================
GRANT SELECT ON categories, products TO db_customer;
GRANT SELECT, INSERT, UPDATE, DELETE ON carts, cart_items TO db_customer;
GRANT SELECT, INSERT, UPDATE, DELETE ON reviews TO db_customer;
GRANT SELECT ON orders, order_items, payments TO db_customer;

-- الزبون يرى بياناته الشخصية بدون password_hash
GRANT SELECT (user_id, full_name, email, loyalty_points, phone) ON customers TO db_customer;
GRANT UPDATE (phone) ON customers TO db_customer;

GRANT SELECT ON vw_storefront_catalog, vw_customer_order_history TO db_customer;

-- ============================================================================
-- 3. صلاحيات العامل (db_staff)
-- ============================================================================
GRANT SELECT ON categories, products, orders, order_items, payments,
               carts, cart_items, reviews, order_audit_logs, low_stock_alerts TO db_staff;

GRANT INSERT, UPDATE ON products, categories TO db_staff;
GRANT UPDATE (status) ON orders TO db_staff;
GRANT UPDATE (is_resolved) ON low_stock_alerts TO db_staff;
GRANT UPDATE (is_moderated) ON reviews TO db_staff;

GRANT SELECT (user_id, full_name, email, phone, loyalty_points) ON customers TO db_staff;
GRANT SELECT (user_id, full_name, employee_code, department) ON staff_members TO db_staff;

GRANT SELECT ON vw_storefront_catalog, vw_customer_order_history,
               vw_staff_inventory_alerts, mv_product_sales_summary TO db_staff;

-- ============================================================================
-- 4. صلاحيات الأدمين (db_admin)
-- ============================================================================
GRANT ALL ON ALL TABLES IN SCHEMA public TO db_admin;
GRANT SELECT ON mv_product_sales_summary TO db_admin;

-- سجل التدقيق للقراءة فقط
REVOKE UPDATE, DELETE ON order_audit_logs FROM db_admin;
REVOKE UPDATE, DELETE ON order_audit_logs FROM db_staff;

-- ============================================================================
-- 5. Row-Level Security
-- ============================================================================

CREATE OR REPLACE FUNCTION fn_current_user_id()
RETURNS INT
LANGUAGE sql
STABLE
AS $$
    SELECT NULLIF(current_setting('app.current_user_id', true), '')::INT
$$;

-- customers: الزبون يرى سجله فقط
ALTER TABLE customers ENABLE ROW LEVEL SECURITY;

CREATE POLICY customers_self ON customers
    FOR ALL TO db_customer
    USING (user_id = fn_current_user_id())
    WITH CHECK (user_id = fn_current_user_id());

CREATE POLICY customers_staff_read ON customers
    FOR SELECT TO db_staff USING (true);

CREATE POLICY customers_admin_all ON customers
    FOR ALL TO db_admin USING (true) WITH CHECK (true);

-- orders: الزبون يرى طلبياته القديمة فقط، ولا يعدّلها مباشرة
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;

CREATE POLICY orders_customer_own_history ON orders
    FOR SELECT TO db_customer
    USING (customer_id = fn_current_user_id()
           AND order_date <= CURRENT_TIMESTAMP);

CREATE POLICY orders_staff_select ON orders
    FOR SELECT TO db_staff USING (true);

CREATE POLICY orders_staff_update ON orders
    FOR UPDATE TO db_staff USING (true) WITH CHECK (true);

CREATE POLICY orders_admin_all ON orders
    FOR ALL TO db_admin USING (true) WITH CHECK (true);

-- order_items: تابعة للطلب
ALTER TABLE order_items ENABLE ROW LEVEL SECURITY;

CREATE POLICY order_items_customer_select ON order_items
    FOR SELECT TO db_customer
    USING (EXISTS (
        SELECT 1 FROM orders o
        WHERE o.order_id = order_items.order_id
          AND o.customer_id = fn_current_user_id()
    ));

CREATE POLICY order_items_staff_select ON order_items
    FOR SELECT TO db_staff USING (true);

CREATE POLICY order_items_admin_all ON order_items
    FOR ALL TO db_admin USING (true) WITH CHECK (true);

-- payments: تابعة للطلب
ALTER TABLE payments ENABLE ROW LEVEL SECURITY;

CREATE POLICY payments_customer_select ON payments
    FOR SELECT TO db_customer
    USING (EXISTS (
        SELECT 1 FROM orders o
        WHERE o.order_id = payments.order_id
          AND o.customer_id = fn_current_user_id()
    ));

CREATE POLICY payments_staff_select ON payments
    FOR SELECT TO db_staff USING (true);

CREATE POLICY payments_admin_all ON payments
    FOR ALL TO db_admin USING (true) WITH CHECK (true);

-- carts: كل زبون يرى سلته فقط
ALTER TABLE carts ENABLE ROW LEVEL SECURITY;

CREATE POLICY carts_customer_all ON carts
    FOR ALL TO db_customer
    USING (customer_id = fn_current_user_id())
    WITH CHECK (customer_id = fn_current_user_id());

CREATE POLICY carts_staff_select ON carts
    FOR SELECT TO db_staff USING (true);

CREATE POLICY carts_admin_all ON carts
    FOR ALL TO db_admin USING (true) WITH CHECK (true);

-- cart_items: تابعة للسلة
ALTER TABLE cart_items ENABLE ROW LEVEL SECURITY;

CREATE POLICY cart_items_customer_all ON cart_items
    FOR ALL TO db_customer
    USING (cart_id IN (SELECT cart_id FROM carts WHERE customer_id = fn_current_user_id()))
    WITH CHECK (cart_id IN (SELECT cart_id FROM carts WHERE customer_id = fn_current_user_id()));

CREATE POLICY cart_items_staff_select ON cart_items
    FOR SELECT TO db_staff USING (true);

CREATE POLICY cart_items_admin_all ON cart_items
    FOR ALL TO db_admin USING (true) WITH CHECK (true);

-- reviews: الكل يقرأ، والزبون يكتب مراجعته فقط، والعامل يشرف
ALTER TABLE reviews ENABLE ROW LEVEL SECURITY;

CREATE POLICY reviews_customer_select ON reviews
    FOR SELECT TO db_customer USING (true);

CREATE POLICY reviews_customer_insert ON reviews
    FOR INSERT TO db_customer
    WITH CHECK (customer_id = fn_current_user_id());

CREATE POLICY reviews_customer_update ON reviews
    FOR UPDATE TO db_customer
    USING (customer_id = fn_current_user_id())
    WITH CHECK (customer_id = fn_current_user_id());

CREATE POLICY reviews_customer_delete ON reviews
    FOR DELETE TO db_customer
    USING (customer_id = fn_current_user_id());

CREATE POLICY reviews_staff_select ON reviews
    FOR SELECT TO db_staff USING (true);

CREATE POLICY reviews_staff_moderate ON reviews
    FOR UPDATE TO db_staff USING (true) WITH CHECK (true);

CREATE POLICY reviews_admin_all ON reviews
    FOR ALL TO db_admin USING (true) WITH CHECK (true);

-- ============================================================================
-- 6. الدوال والإجراءات تعمل بصلاحيات المالك
-- ============================================================================
ALTER PROCEDURE sp_checkout_cart(INT, address_type, payment_method_enum, CHAR, VARCHAR, NUMERIC, INT)
    SECURITY DEFINER SET search_path = public;

ALTER FUNCTION fn_trg_audit_order_status()     SECURITY DEFINER SET search_path = public;
ALTER FUNCTION fn_trg_low_stock_alert()        SECURITY DEFINER SET search_path = public;
ALTER FUNCTION fn_trg_verify_review_purchase() SECURITY DEFINER SET search_path = public;
ALTER FUNCTION fn_trg_sync_product_rating()    SECURITY DEFINER SET search_path = public;
ALTER FUNCTION fn_trg_touch_cart_timestamp()   SECURITY DEFINER SET search_path = public;
ALTER FUNCTION fn_has_purchased_product(INT, INT) SECURITY DEFINER SET search_path = public;

REVOKE EXECUTE ON PROCEDURE sp_checkout_cart(INT, address_type, payment_method_enum, CHAR, VARCHAR, NUMERIC, INT) FROM PUBLIC;
GRANT  EXECUTE ON PROCEDURE sp_checkout_cart(INT, address_type, payment_method_enum, CHAR, VARCHAR, NUMERIC, INT) TO db_customer, db_admin;

CREATE OR REPLACE FUNCTION fn_refresh_sales_summary()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    REFRESH MATERIALIZED VIEW CONCURRENTLY mv_product_sales_summary;
END;
$$;

REVOKE EXECUTE ON FUNCTION fn_refresh_sales_summary() FROM PUBLIC;
GRANT  EXECUTE ON FUNCTION fn_refresh_sales_summary() TO db_admin;

-- ============================================================================
-- 7. الـ Views تحترم صلاحيات المستخدم الذي يستعملها
-- ============================================================================
ALTER VIEW vw_storefront_catalog     SET (security_invoker = true);
ALTER VIEW vw_customer_order_history SET (security_invoker = true);
ALTER VIEW vw_staff_inventory_alerts SET (security_invoker = true);
ALTER VIEW vw_admin_category_sales   SET (security_invoker = true);