-- ============================================================================
-- 07_seed_data.sql : Initial Seed Data & Automated Docker Verification
-- ============================================================================

-- 1. Staff Members (user_id 1 & 2 via inherited sequence)
INSERT INTO staff_members (email, password_hash, full_name, employee_code, department)
VALUES
    ('amine.admin@store.dz', 'hash_admin_001', 'Amine Bensalem', 'EMP-001', 'Management'),
    ('nadia.stock@store.dz', 'hash_staff_002', 'Nadia Khelifi',  'EMP-002', 'Catalog');

-- 2. Customers (user_id 3, 4, 5 via inherited sequence — synced with Neo4j bridge)
INSERT INTO customers (email, password_hash, full_name, loyalty_points, phone)
VALUES
    ('yacine.b@gmail.com',  'hash_cust_101', 'Yacine Bouzid',   10, '0770123456'),
    ('meriem.m@yahoo.fr',   'hash_cust_102', 'Meriem Mansouri', 25, '0555987654'),
    ('karim.h@outlook.com', 'hash_cust_103', 'Karim Hadjadj',    0, '0662334455');

-- 3. Categories (Self-referencing hierarchy with slug)
INSERT INTO categories (parent_category_id, name, slug)
VALUES
    (NULL, 'Electronics', 'electronics'),
    (1,    'Laptops',     'laptops'),
    (1,    'Peripherals', 'peripherals'),
    (1,    'Audio',       'audio');

-- 4. Products (All 8 SKUs synced across PostgreSQL, MongoDB, and Neo4j)
INSERT INTO products (managed_by_staff_id, category_id, sku, name, description, unit_price, stock_qty, tags)
VALUES
    (2, 2, 'SKU-LAP-001', 'ThinkPad X1 Carbon Gen 12', '14-inch business ultrabook, 32GB RAM, 1TB NVMe', 245000.00, 6,
     ARRAY['laptop', 'ultrabook', 'business', 'lenovo']),
    (2, 3, 'SKU-KEY-002', 'Keychron Q1 Pro Mechanical Keyboard', 'Wireless QMK/VIA custom aluminum mechanical keyboard', 28500.00, 15,
     ARRAY['keyboard', 'mechanical', 'wireless', 'rgb']),
    (2, 3, 'SKU-MOU-003', 'Logitech MX Master 3S', 'Ergonomic wireless productivity mouse', 16500.00, 20,
     ARRAY['mouse', 'wireless', 'ergonomic']),
    (2, 4, 'SKU-AUD-004', 'Sony WH-1000XM5 Headphones', 'Industry-leading active noise cancelling headphones', 54000.00, 12,
     ARRAY['headphones', 'anc', 'bluetooth', 'sony']),
    (2, 2, 'SKU-LAP-005', 'MacBook Pro 14 M3 Pro', '14.2-inch Liquid Retina XDR laptop, 18GB Unified RAM, 512GB SSD', 310000.00, 8,
     ARRAY['laptop', 'macos', 'apple', 'creator']),
    (2, 2, 'SKU-LAP-006', 'ASUS ROG Zephyrus G14', '14-inch OLED gaming & creator laptop, Ryzen 9, RTX 4070', 295000.00, 7,
     ARRAY['laptop', 'gaming', 'oled', 'asus']),
    (2, 3, 'SKU-KEY-007', 'Logitech MX Mechanical Mini', 'Compact low-profile wireless tactile mechanical keyboard', 22000.00, 18,
     ARRAY['keyboard', 'mechanical', 'wireless', 'compact']),
    (2, 4, 'SKU-AUD-008', 'Bose QuietComfort Ultra', 'Spatial audio wireless noise-cancelling headphones', 58000.00, 10,
     ARRAY['headphones', 'anc', 'bluetooth', 'bose']);

-- 5. Active Carts for Customers (user_id 3, 4, 5)
INSERT INTO carts (customer_id) VALUES (3), (4), (5);

INSERT INTO cart_items (cart_id, product_id, quantity)
VALUES
    (1, 1, 2),
    (1, 3, 1),
    (2, 2, 1),
    (2, 4, 1);

-- 6. Execute ACID Checkout Procedure for Yacine & Meriem
DO $$
DECLARE
    v_order_1 INT;
    v_order_2 INT;
BEGIN
    CALL sp_checkout_cart(
        3,
        ROW('14 Rue Didouche Mourad', 'Constantine', 'Constantine', '25000', 'Algeria')::address_type,
        'EDAHABIA',
        '4821',
        'TXN-EDH-2026-0001',
        500.00,
        v_order_1
    );

    CALL sp_checkout_cart(
        4,
        ROW('08 Cité Ali Mendjeli UV 07', 'El Khroub', 'Constantine', '25100', 'Algeria')::address_type,
        'VISA',
        '9014',
        'TXN-VIS-2026-0002',
        400.00,
        v_order_2
    );

    UPDATE orders SET status = 'shipped'   WHERE order_id = v_order_1;
    UPDATE orders SET status = 'delivered' WHERE order_id = v_order_1;
END $$;

-- 7. Insert Verified Reviews
INSERT INTO reviews (product_id, customer_id, rating, comment)
VALUES
    (1, 3, 5, 'Super light and fast delivery to Constantine.'),
    (3, 3, 4, 'Very comfortable for long coding sessions.');
