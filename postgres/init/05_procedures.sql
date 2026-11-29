-- ============================================================================
-- 05_procedures.sql : ACID Transaction-Safe Stored Procedures (Component A)
-- ============================================================================

-- 1. Atomic Cart-to-Order Checkout Procedure (Tax-Free, Row-Level Locking)
CREATE OR REPLACE PROCEDURE sp_checkout_cart(
    IN  p_customer_id      INT,
    IN  p_shipping_address address_type,
    IN  p_payment_method   payment_method_enum,
    IN  p_card_last_four   CHAR(4),
    IN  p_transaction_ref  VARCHAR(64),
    IN  p_shipping_fee     NUMERIC(10,2),
    OUT p_created_order_id INT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_cart_id      INT;
    v_subtotal     NUMERIC(12,2) := 0.00;
    v_total        NUMERIC(12,2) := 0.00;
    v_item         RECORD;
    v_prod_price   NUMERIC(10,2);
    v_prod_stock   INT;
    v_prod_active  BOOLEAN;
    v_prod_name    VARCHAR(150);
BEGIN
    -- Step 1: Locate the customer's cart and ensure it is not empty
    SELECT cart_id INTO v_cart_id
    FROM carts
    WHERE customer_id = p_customer_id;

    IF v_cart_id IS NULL THEN
        RAISE EXCEPTION 'No active cart found for customer ID %.', p_customer_id;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM cart_items WHERE cart_id = v_cart_id) THEN
        RAISE EXCEPTION 'Cannot checkout an empty cart (cart ID %).', v_cart_id;
    END IF;

    -- Step 2: Lock product rows in deterministic order (FOR UPDATE) to prevent
    --         concurrent overselling and compute the exact subtotal
    FOR v_item IN
        SELECT ci.product_id, ci.quantity
        FROM cart_items ci
        WHERE ci.cart_id = v_cart_id
        ORDER BY ci.product_id
    LOOP
        SELECT unit_price, stock_qty, is_active, name
        INTO v_prod_price, v_prod_stock, v_prod_active, v_prod_name
        FROM products
        WHERE product_id = v_item.product_id
        FOR UPDATE;

        IF NOT v_prod_active THEN
            RAISE EXCEPTION 'Product "%" (ID %) is no longer active.', v_prod_name, v_item.product_id;
        END IF;

        IF v_prod_stock < v_item.quantity THEN
            RAISE EXCEPTION 'Insufficient stock for "%" (requested: %, available: %).',
                v_prod_name, v_item.quantity, v_prod_stock;
        END IF;

        v_subtotal := v_subtotal + (v_prod_price * v_item.quantity);
    END LOOP;

    -- Step 3: Compute tax-free grand total (Subtotal + Shipping Fee)
    v_total := v_subtotal + COALESCE(p_shipping_fee, 500.00);

    -- Step 4: Create the order header
    INSERT INTO orders (
        customer_id, status, shipping_address,
        subtotal_amount, shipping_fee, total_amount
    )
    VALUES (
        p_customer_id, 'pending', p_shipping_address,
        v_subtotal, COALESCE(p_shipping_fee, 500.00), v_total
    )
    RETURNING order_id INTO p_created_order_id;

    -- Step 5: Snapshot cart items into order_items (freezing unit_price) & deduct stock
    FOR v_item IN
        SELECT ci.product_id, ci.quantity, p.unit_price
        FROM cart_items ci
        JOIN products p ON ci.product_id = p.product_id
        WHERE ci.cart_id = v_cart_id
    LOOP
        INSERT INTO order_items (order_id, product_id, quantity, unit_price)
        VALUES (p_created_order_id, v_item.product_id, v_item.quantity, v_item.unit_price);

        UPDATE products
        SET stock_qty = stock_qty - v_item.quantity
        WHERE product_id = v_item.product_id;
    END LOOP;

    -- Step 6: Record payment receipt & transition order status to 'paid'
    --         (Automatically fires trg_audit_order_status)
    INSERT INTO payments (
        order_id, payment_method, card_last_four, transaction_ref, amount_paid, payment_status
    )
    VALUES (
        p_created_order_id, p_payment_method, p_card_last_four, p_transaction_ref, v_total, 'completed'
    );

    UPDATE orders
    SET status = 'paid'
    WHERE order_id = p_created_order_id;

    -- Step 7: Award loyalty points (1 point per 1,000 DA subtotal) & clear cart
    UPDATE customers
    SET loyalty_points = loyalty_points + FLOOR(v_subtotal / 1000)::INT
    WHERE user_id = p_customer_id;

    DELETE FROM cart_items WHERE cart_id = v_cart_id;
END;
$$;

-- 2. Staff Restock Procedure (Adds inventory and resolves open low-stock alerts)
CREATE OR REPLACE PROCEDURE sp_restock_product(
    IN p_product_id   INT,
    IN p_added_qty    INT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_new_stock INT;
BEGIN
    IF p_added_qty <= 0 THEN
        RAISE EXCEPTION 'Restock quantity must be positive (got %).', p_added_qty;
    END IF;

    UPDATE products
    SET stock_qty = stock_qty + p_added_qty
    WHERE product_id = p_product_id
    RETURNING stock_qty INTO v_new_stock;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Product ID % does not exist.', p_product_id;
    END IF;

    -- Automatically mark open low-stock alerts as resolved once stock reaches >= 5
    IF v_new_stock >= 5 THEN
        UPDATE low_stock_alerts
        SET is_resolved = TRUE
        WHERE product_id = p_product_id
          AND is_resolved = FALSE;
    END IF;
END;
$$;