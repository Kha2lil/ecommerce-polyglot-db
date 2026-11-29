-- ============================================================================
-- 02_tables.sql : 3NF Relational & Object-Relational Schema (E-Commerce)
-- ============================================================================

-- 1. USERS (Parent Base Table for Object-Relational Inheritance — no address)
CREATE TABLE users (
    user_id       SERIAL PRIMARY KEY,
    email         VARCHAR(120) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    full_name     VARCHAR(100) NOT NULL,
    is_active     BOOLEAN NOT NULL DEFAULT TRUE,
    created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_users_email_format CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')
);

-- 2. CUSTOMERS (Child Table inheriting from USERS)
CREATE TABLE customers (
    loyalty_points INT NOT NULL DEFAULT 0,
    phone          VARCHAR(25),
    PRIMARY KEY (user_id),
    UNIQUE (email),
    CONSTRAINT chk_customers_loyalty_non_neg CHECK (loyalty_points >= 0)
) INHERITS (users);

-- 3. STAFF_MEMBERS (Child Table inheriting from USERS - Store Managers / Staff)
CREATE TABLE staff_members (
    employee_code VARCHAR(30) NOT NULL UNIQUE,
    department    VARCHAR(50) NOT NULL,
    hire_date     DATE        NOT NULL DEFAULT CURRENT_DATE,
    PRIMARY KEY (user_id),
    UNIQUE (email),
    CONSTRAINT chk_staff_department_valid CHECK (department IN ('Catalog', 'Fulfillment', 'Support', 'Management'))
) INHERITS (users);

-- 4. CATEGORIES (Hierarchical Lookup Table - Self-Referencing 3NF)
CREATE TABLE categories (
    category_id        SERIAL PRIMARY KEY,
    parent_category_id INT REFERENCES categories(category_id) ON DELETE SET NULL,
    name               VARCHAR(80)  NOT NULL,
    slug               VARCHAR(100) NOT NULL UNIQUE,
    CONSTRAINT chk_categories_no_self_parent CHECK (parent_category_id <> category_id)
);

-- 5. PRODUCTS (Core Catalog Table with Array Collection — no threshold column)
CREATE TABLE products (
    product_id          SERIAL PRIMARY KEY,
    managed_by_staff_id INT NOT NULL REFERENCES staff_members(user_id) ON DELETE RESTRICT,
    category_id         INT NOT NULL REFERENCES categories(category_id) ON DELETE RESTRICT,
    sku                 VARCHAR(40)    NOT NULL UNIQUE,
    name                VARCHAR(150)   NOT NULL,
    description         TEXT,
    unit_price          NUMERIC(10,2)  NOT NULL,
    stock_qty           INT            NOT NULL DEFAULT 0,
    tags                TEXT[]         NOT NULL DEFAULT '{}',
    avg_rating          NUMERIC(3,2)   NOT NULL DEFAULT 0.00,
    review_count        INT            NOT NULL DEFAULT 0,
    is_active           BOOLEAN        NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMP      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_products_price_positive       CHECK (unit_price > 0),
    CONSTRAINT chk_products_stock_non_neg        CHECK (stock_qty >= 0),
    CONSTRAINT chk_products_rating_range         CHECK (avg_rating >= 0.00 AND avg_rating <= 5.00),
    CONSTRAINT chk_products_review_count_non_neg CHECK (review_count >= 0)
);

-- 6. CARTS (One Active Persistent Cart per Customer)
CREATE TABLE carts (
    cart_id     SERIAL PRIMARY KEY,
    customer_id INT NOT NULL UNIQUE REFERENCES customers(user_id) ON DELETE CASCADE,
    updated_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 7. CART_ITEMS (Composite PK Junction Table - 2NF/3NF)
CREATE TABLE cart_items (
    cart_id    INT NOT NULL REFERENCES carts(cart_id) ON DELETE CASCADE,
    product_id INT NOT NULL REFERENCES products(product_id) ON DELETE CASCADE,
    quantity   INT NOT NULL,
    added_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (cart_id, product_id),
    CONSTRAINT chk_cart_items_qty_positive CHECK (quantity > 0)
);

-- 8. ORDERS (Main High-Volume Event Table — Tax-Free)
CREATE TABLE orders (
    order_id         SERIAL PRIMARY KEY,
    customer_id      INT NOT NULL REFERENCES customers(user_id) ON DELETE RESTRICT,
    order_date       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status           order_status_enum NOT NULL DEFAULT 'pending',
    shipping_address address_type NOT NULL,
    subtotal_amount  NUMERIC(12,2) NOT NULL,
    shipping_fee     NUMERIC(10,2) NOT NULL DEFAULT 0.00,
    total_amount     NUMERIC(12,2) NOT NULL,
    CONSTRAINT chk_orders_subtotal_non_neg CHECK (subtotal_amount >= 0),
    CONSTRAINT chk_orders_shipping_non_neg CHECK (shipping_fee >= 0),
    CONSTRAINT chk_orders_total_consistent CHECK (total_amount = subtotal_amount + shipping_fee)
);

-- 9. ORDER_ITEMS (Order Line Items with Historical Price Snapshot)
CREATE TABLE order_items (
    order_id   INT NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    product_id INT NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT,
    quantity   INT NOT NULL,
    unit_price NUMERIC(10,2) NOT NULL,
    PRIMARY KEY (order_id, product_id),
    CONSTRAINT chk_order_items_qty_positive   CHECK (quantity > 0),
    CONSTRAINT chk_order_items_price_positive CHECK (unit_price > 0)
);

-- 10. PAYMENTS (Edahabia / Visa Payment Metadata per Order)
CREATE TABLE payments (
    payment_id      SERIAL PRIMARY KEY,
    order_id        INT NOT NULL UNIQUE REFERENCES orders(order_id) ON DELETE RESTRICT,
    payment_method  payment_method_enum NOT NULL,
    card_last_four  CHAR(4) NOT NULL,
    transaction_ref VARCHAR(64) NOT NULL UNIQUE,
    amount_paid     NUMERIC(12,2) NOT NULL,
    payment_status  VARCHAR(20) NOT NULL DEFAULT 'completed',
    paid_at         TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_payments_last_four_digits CHECK (card_last_four ~ '^[0-9]{4}$'),
    CONSTRAINT chk_payments_amount_positive  CHECK (amount_paid > 0),
    CONSTRAINT chk_payments_status_valid     CHECK (payment_status IN ('completed', 'failed', 'refunded'))
);

-- 11. REVIEWS (Verified-Purchase Reviews, 1 per Customer per Product)
CREATE TABLE reviews (
    review_id    SERIAL PRIMARY KEY,
    product_id   INT NOT NULL REFERENCES products(product_id) ON DELETE CASCADE,
    customer_id  INT NOT NULL REFERENCES customers(user_id) ON DELETE CASCADE,
    rating       INT NOT NULL,
    comment      TEXT,
    is_moderated BOOLEAN NOT NULL DEFAULT TRUE,
    created_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_reviews_one_per_customer_product UNIQUE (product_id, customer_id),
    CONSTRAINT chk_reviews_rating_range CHECK (rating BETWEEN 1 AND 5)
);

-- 12. ORDER_AUDIT_LOGS (Populated Automatically by Trigger on Status Change)
CREATE TABLE order_audit_logs (
    log_id     SERIAL PRIMARY KEY,
    order_id   INT NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    old_status order_status_enum,
    new_status order_status_enum NOT NULL,
    changed_by VARCHAR(60) NOT NULL DEFAULT CURRENT_USER,
    changed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 13. LOW_STOCK_ALERTS (Populated Automatically by Trigger when Stock Drops Below 5)
CREATE TABLE low_stock_alerts (
    alert_id            SERIAL PRIMARY KEY,
    product_id          INT NOT NULL REFERENCES products(product_id) ON DELETE CASCADE,
    managed_by_staff_id INT NOT NULL REFERENCES staff_members(user_id) ON DELETE CASCADE,
    current_stock       INT NOT NULL,
    is_resolved         BOOLEAN NOT NULL DEFAULT FALSE,
    created_at          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_alerts_stock_non_neg CHECK (current_stock >= 0)
);