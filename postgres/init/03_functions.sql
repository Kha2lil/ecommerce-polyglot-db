-- ============================================================================
-- 03_functions.sql : Reusable Business Logic Functions (Component A)
-- ============================================================================

-- 1. Calculate the current subtotal of a customer's shopping cart
CREATE OR REPLACE FUNCTION fn_calculate_cart_total(p_customer_id INT)
RETURNS NUMERIC(12,2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_subtotal NUMERIC(12,2);
BEGIN
    SELECT COALESCE(SUM(ci.quantity * p.unit_price), 0.00)
    INTO v_subtotal
    FROM carts c
    JOIN cart_items ci ON c.cart_id = ci.cart_id
    JOIN products p    ON ci.product_id = p.product_id
    WHERE c.customer_id = p_customer_id
      AND p.is_active = TRUE;

    RETURN v_subtotal;
END;
$$;

-- 2. Check whether a customer has actually bought and received a product
CREATE OR REPLACE FUNCTION fn_has_purchased_product(
    p_customer_id INT,
    p_product_id  INT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
AS $$
DECLARE
    v_purchased BOOLEAN;
BEGIN
    SELECT EXISTS (
        SELECT 1
        FROM orders o
        JOIN order_items oi ON o.order_id = oi.order_id
        WHERE o.customer_id = p_customer_id
          AND oi.product_id = p_product_id
          AND o.status = ('delivered')
    ) INTO v_purchased;

    RETURN v_purchased;
END;
$$;

-- 3. Retrieve total completed spend for a customer (used for loyalty & profile stats)
CREATE OR REPLACE FUNCTION fn_get_customer_spending(p_customer_id INT)
RETURNS NUMERIC(12,2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_total_spent NUMERIC(12,2);
BEGIN
    SELECT COALESCE(SUM(total_amount), 0.00)
    INTO v_total_spent
    FROM orders
    WHERE customer_id = p_customer_id
      AND status = ('delivered');

    RETURN v_total_spent;
END;
$$;