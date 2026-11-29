---- ============================================================================
-- 04_triggers.sql : Automated Integrity, Audit & Alert Triggers (Component A)
-- ============================================================================

-- 1. Order Status Audit Trail Trigger
CREATE OR REPLACE FUNCTION fn_trg_audit_order_status()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.status IS DISTINCT FROM NEW.status THEN
        INSERT INTO order_audit_logs (order_id, old_status, new_status, changed_by)
        VALUES (NEW.order_id, OLD.status, NEW.status, CURRENT_USER);
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_audit_order_status
AFTER UPDATE OF status ON orders
FOR EACH ROW
EXECUTE FUNCTION fn_trg_audit_order_status();

-- 2. Low-Stock Alert Trigger (Fires when stock_qty drops below 5 units)
CREATE OR REPLACE FUNCTION fn_trg_low_stock_alert()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.stock_qty < 5 AND OLD.stock_qty >= 5 THEN
        IF NOT EXISTS (
            SELECT 1 FROM low_stock_alerts
            WHERE product_id = NEW.product_id AND is_resolved = FALSE
        ) THEN
            INSERT INTO low_stock_alerts (
                product_id, managed_by_staff_id, current_stock
            )
            VALUES (
                NEW.product_id, NEW.managed_by_staff_id, NEW.stock_qty
            );
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_low_stock_alert
AFTER UPDATE OF stock_qty ON products
FOR EACH ROW
EXECUTE FUNCTION fn_trg_low_stock_alert();

-- 3A. Verified-Purchase Guard Before Inserting a Review
CREATE OR REPLACE FUNCTION fn_trg_verify_review_purchase()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT fn_has_purchased_product(NEW.customer_id, NEW.product_id) THEN
        RAISE EXCEPTION 'Verified purchase required: customer % has not purchased product %.',
            NEW.customer_id, NEW.product_id;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_verify_review_purchase
BEFORE INSERT ON reviews
FOR EACH ROW
EXECUTE FUNCTION fn_trg_verify_review_purchase();

-- 3B. Recalculate Product Rating & Review Count After Review Changes
CREATE OR REPLACE FUNCTION fn_trg_sync_product_rating()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_target_product_id INT;
BEGIN
    v_target_product_id := COALESCE(NEW.product_id, OLD.product_id);

    UPDATE products
    SET avg_rating   = COALESCE((SELECT ROUND(AVG(rating)::NUMERIC, 2) FROM reviews WHERE product_id = v_target_product_id), 0.00),
        review_count = (SELECT COUNT(*) FROM reviews WHERE product_id = v_target_product_id)
    WHERE product_id = v_target_product_id;

    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_sync_product_rating
AFTER INSERT OR UPDATE OF rating OR DELETE ON reviews
FOR EACH ROW
EXECUTE FUNCTION fn_trg_sync_product_rating();

-- 4. Update Cart Timestamp on Item Modification
CREATE OR REPLACE FUNCTION fn_trg_touch_cart_timestamp()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_cart_id INT;
BEGIN
    v_cart_id := COALESCE(NEW.cart_id, OLD.cart_id);
    UPDATE carts SET updated_at = CURRENT_TIMESTAMP WHERE cart_id = v_cart_id;
    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_touch_cart_timestamp
AFTER INSERT OR UPDATE OR DELETE ON cart_items
FOR EACH ROW
EXECUTE FUNCTION fn_trg_touch_cart_timestamp();