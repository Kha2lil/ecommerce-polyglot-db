// ============================================================================
// 02_recommendation_queries.cypher : 5 Meaningful Graph Traversals (Part B)
// ============================================================================

// Q1. 3-Hop Collaborative Filtering ("Customers who bought what Yacine bought also bought...")
MATCH (target:Customer {email: 'yacine.b@gmail.com'})-[:PURCHASED]->(shared:Product)
      <-[:PURCHASED]-(peer:Customer)-[:PURCHASED]->(rec:Product)
WHERE target <> peer AND NOT (target)-[:PURCHASED]->(rec)
RETURN rec.sku AS recommended_sku,
       rec.title AS product_title,
       COUNT(DISTINCT peer) AS peer_buyers,
       COLLECT(DISTINCT peer.name) AS bought_by_peers
ORDER BY peer_buyers DESC;

// Q2. Variable-Length Category Hierarchy Traversal (*1..2)
MATCH (p:Product)-[:BELONGS_TO]->(sub:Category)-[:SUBCATEGORY_OF*1..2]->(root:Category {slug: 'electronics'})
RETURN sub.name AS subcategory,
       COUNT(p) AS total_products,
       COLLECT(p.sku) AS skus
ORDER BY total_products DESC;

// Q3. Shortest Path Affinity Discovery between two Customers across the Purchase Graph
MATCH path = shortestPath(
  (c1:Customer {email: 'yacine.b@gmail.com'})-[:PURCHASED*..6]-(c2:Customer {email: 'meriem.m@yahoo.fr'})
)
RETURN [n IN nodes(path) | COALESCE(n.name, n.title)] AS connection_chain,
       length(path) AS hops;

// Q4. Frequent Co-Purchase Product Bundles (Pairwise Affinity Matrix)
MATCH (p1:Product)<-[:PURCHASED]-(c:Customer)-[:PURCHASED]->(p2:Product)
WHERE p1.sku < p2.sku
RETURN p1.sku AS product_a,
       p1.title AS title_a,
       p2.sku AS product_b,
       p2.title AS title_b,
       COUNT(DISTINCT c) AS co_purchase_frequency
ORDER BY co_purchase_frequency DESC, product_a ASC;

// Q5. High-Intent Retargeting + Compatible Accessory Upsell
MATCH (c:Customer)-[v:VIEWED]->(viewed:Product)
WHERE v.count >= 3 AND NOT (c)-[:PURCHASED]->(viewed)
OPTIONAL MATCH (c)-[:PURCHASED]->(owned:Product)-[:COMPATIBLE_WITH]->(viewed)
RETURN c.name AS customer_name,
       c.wilaya AS wilaya,
       viewed.sku AS viewed_sku,
       viewed.title AS viewed_product,
       v.count AS view_count,
       COLLECT(DISTINCT owned.title) AS compatible_owned_items
ORDER BY view_count DESC;