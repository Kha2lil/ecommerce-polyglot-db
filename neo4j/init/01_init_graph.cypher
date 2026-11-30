// ============================================================================
// 01_init_graph.cypher : Native Property Graph for Recommendations (Part B)
// Polyglot Bridge: `sku` and `email`
// ============================================================================

CREATE CONSTRAINT customer_email IF NOT EXISTS FOR (c:Customer) REQUIRE c.email IS UNIQUE;
CREATE CONSTRAINT product_sku    IF NOT EXISTS FOR (p:Product)  REQUIRE p.sku IS UNIQUE;
CREATE CONSTRAINT category_slug  IF NOT EXISTS FOR (cat:Category) REQUIRE cat.slug IS UNIQUE;

// Seed Categories, Hierarchy, Products, Compatibility, Customers, and Purchases
MERGE (cat_root:Category {slug: 'electronics'})
MERGE (cat_lap:Category  {slug: 'laptops'})
MERGE (cat_per:Category  {slug: 'peripherals'})
MERGE (cat_aud:Category  {slug: 'audio'})

MERGE (cat_lap)-[:SUBCATEGORY_OF]->(cat_root)
MERGE (cat_per)-[:SUBCATEGORY_OF]->(cat_root)
MERGE (cat_aud)-[:SUBCATEGORY_OF]->(cat_root)

MERGE (p1:Product {sku: 'SKU-LAP-001'})
MERGE (p2:Product {sku: 'SKU-KEY-002'})
MERGE (p3:Product {sku: 'SKU-MOU-003'})
MERGE (p4:Product {sku: 'SKU-AUD-004'})
MERGE (p5:Product {sku: 'SKU-LAP-005'})
MERGE (p6:Product {sku: 'SKU-LAP-006'})
MERGE (p7:Product {sku: 'SKU-KEY-007'})
MERGE (p8:Product {sku: 'SKU-AUD-008'})

MERGE (p1)-[:BELONGS_TO]->(cat_lap)
MERGE (p5)-[:BELONGS_TO]->(cat_lap)
MERGE (p6)-[:BELONGS_TO]->(cat_lap)
MERGE (p2)-[:BELONGS_TO]->(cat_per)
MERGE (p3)-[:BELONGS_TO]->(cat_per)
MERGE (p7)-[:BELONGS_TO]->(cat_per)
MERGE (p4)-[:BELONGS_TO]->(cat_aud)
MERGE (p8)-[:BELONGS_TO]->(cat_aud)

MERGE (p1)-[:COMPATIBLE_WITH {reason: 'Thunderbolt / Bluetooth Workstation'}]->(p2)
MERGE (p1)-[:COMPATIBLE_WITH {reason: 'Bluetooth / Logi Bolt'}]->(p3)
MERGE (p5)-[:COMPATIBLE_WITH {reason: 'macOS Native Layout'}]->(p2)
MERGE (p5)-[:COMPATIBLE_WITH {reason: 'macOS Bluetooth'}]->(p7)

MERGE (u3:Customer {email: 'yacine.b@gmail.com'})
MERGE (u4:Customer {email: 'meriem.m@yahoo.fr'})
MERGE (u5:Customer {email: 'karim.h@outlook.com'})
MERGE (u6:Customer {email: 'sara.t@gmail.com'})
MERGE (u7:Customer {email: 'amine.z@gmail.com'})

MERGE (u3)-[:PURCHASED {times: 1, last_bought: date('2026-11-29')}]->(p1)
MERGE (u3)-[:PURCHASED {times: 1, last_bought: date('2026-11-29')}]->(p3)
MERGE (u3)-[:VIEWED    {count: 5}]->(p4)

MERGE (u4)-[:PURCHASED {times: 1, last_bought: date('2026-11-29')}]->(p2)
MERGE (u4)-[:PURCHASED {times: 1, last_bought: date('2026-11-29')}]->(p4)
MERGE (u4)-[:VIEWED    {count: 4}]->(p1)

MERGE (u5)-[:PURCHASED {times: 1, last_bought: date('2026-11-30')}]->(p1)
MERGE (u5)-[:PURCHASED {times: 1, last_bought: date('2026-11-30')}]->(p2)
MERGE (u5)-[:PURCHASED {times: 1, last_bought: date('2026-11-30')}]->(p3)

MERGE (u6)-[:PURCHASED {times: 1, last_bought: date('2026-11-30')}]->(p1)
MERGE (u6)-[:PURCHASED {times: 1, last_bought: date('2026-11-30')}]->(p4)
MERGE (u6)-[:PURCHASED {times: 1, last_bought: date('2026-11-30')}]->(p2)

MERGE (u7)-[:PURCHASED {times: 1, last_bought: date('2026-11-30')}]->(p5)
MERGE (u7)-[:PURCHASED {times: 1, last_bought: date('2026-11-30')}]->(p7)
MERGE (u7)-[:PURCHASED {times: 1, last_bought: date('2026-11-30')}]->(p8)

SET cat_root.name = 'Electronics',
    cat_lap.name  = 'Laptops',
    cat_per.name  = 'Peripherals',
    cat_aud.name  = 'Audio',
    p1.title = 'ThinkPad X1 Carbon Gen 12',
    p2.title = 'Keychron Q1 Pro Mechanical Keyboard',
    p3.title = 'Logitech MX Master 3S',
    p4.title = 'Sony WH-1000XM5 Headphones',
    p5.title = 'MacBook Pro 14 M3 Pro',
    p6.title = 'ASUS ROG Zephyrus G14',
    p7.title = 'Logitech MX Mechanical Mini',
    p8.title = 'Bose QuietComfort Ultra',
    u3.name = 'Yacine Bouzid',   u3.wilaya = 'Constantine',
    u4.name = 'Meriem Mansouri', u4.wilaya = 'Constantine',
    u5.name = 'Karim Hadjadj',   u5.wilaya = 'Constantine',
    u6.name = 'Sara Touati',     u6.wilaya = 'Alger',
    u7.name = 'Amine Zerrouki',  u7.wilaya = 'Oran';