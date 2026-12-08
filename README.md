# E-Commerce & Marketplace Polyglot Persistence Capstone (UEF11)

**Université Constantine 2 — Abdelhamid Mehri | Master — Advanced Databases (2026/2027)**

---

## 1. Architecture Overview & Polyglot Design

This capstone implements a unified **E-Commerce & Marketplace** backend using a **polyglot persistence architecture** orchestrated with Docker Compose across three specialized database engines:

| Engine & Profile | Role in System | Data Model & Core Responsibilities | Cross-DB Bridge Keys |
| :--- | :--- | :--- | :--- |
| **PostgreSQL 18** (`--profile sql`) | **Transactional System of Record (Component A & C)** | 3NF relational + object-relational schema (13 tables), table inheritance, custom `ENUM`s & `address_type`, ACID checkout (`FOR UPDATE`), triggers, views, materialized views, RBAC/RLS, and B-tree/GIN indexing. | `products.sku` (Natural Key), `customers.email` |
| **MongoDB 8** (`--profile doc`) | **Polymorphic Product Catalog (Component B — Primary)** | Document store (`ecommerce_catalog.product_specs`) handling heterogeneous nested hardware specs (laptops, mechanical keyboards, mice, ANC headphones) without sparse NULL columns. | `sku` (`SKU-LAP-001` .. `SKU-AUD-008`) |
| **Neo4j 5** (`--profile graph`) | **Recommendation & Affinity Engine (Component B — Extension)** | Property graph (`:Customer`, `:Product`, `:Category`) powering collaborative filtering, recursive category traversal, shortest-path customer affinity, and accessory compatibility upsells. | `Customer.email`, `Product.sku` |

### Why Polyglot Persistence?
- **Strong ACID & Financial Integrity (`PostgreSQL`):** Cart-to-order checkout (`sp_checkout_cart`), inventory decrementing, payment verification (`EDAHABIA` / `VISA`), and audit logging require strict transactional isolation and relational constraints.
- **Schema Flexibility (`MongoDB`):** Laptops (`cpu`, `gpu`, `display`, `ports[]`), mechanical keyboards (`switch_model`, `actuation`, `hot_swappable`), and headphones (`driver_mm`, `anc_db`, `codecs[]`) have completely different technical attributes best modeled as self-contained JSON/BSON documents.
- **Multi-Hop Graph Traversal (`Neo4j`):** Finding peer buyers, co-purchase bundles, and compatibility paths across variable hops avoids expensive recursive self-joins in SQL.

---

## 2. Repository Structure

```text
ecommerce-polyglot-db/
├── docker-compose.yml                         # Standard UEF11 lab stack (sql, doc, graph profiles)
├── README.md                                  # Project architecture, setup, and benchmark documentation
├── postgres/
│   └── init/
│       ├── 01_types.sql                       # Custom ENUMs & address_type composite type
│       ├── 02_tables.sql                      # 13 3NF tables + users -> customers/staff_members inheritance
│       ├── 03_functions.sql                   # Stored functions (verified purchase check, loyalty calc)
│       ├── 04_triggers.sql                    # Audit logging, rating rollup, low-stock alert triggers
│       ├── 05_procedures.sql                  # ACID sp_checkout_cart with row-level locking
│       ├── 06_views.sql                       # Role-tailored catalog, order, and operations views
│       ├── 07_seed_data.sql                   # Synced seed data (staff, 3 customers, 8 SKUs, sample orders)
│       ├── 08_materialized_views.sql          # mv_product_sales_summary + unique index for CONCURRENTLY
│       └── 09_security.sql                   # RBAC roles, least-privilege grants, and Row-Level Security
├── mongodb/
│   ├── init/
│   │   └── 01_init_catalog.js                 # Seeds 8 polymorphic product_specs docs + indexes
│   └── queries/
│       └── 02_catalog_queries.js              # Nested filters, array queries, $unwind & $group pipelines
├── neo4j/
│   ├── init/
│   │   └── 01_init_graph.cypher               # Constraints, nodes, and PURCHASED/VIEWED/COMPATIBLE_WITH edges
│   └── queries/
│       └── 02_recommendation_queries.cypher   # Collaborative filtering, variable-length paths, shortestPath
└── benchmarks/
    └── component_c_benchmarks.sql             # generate_series scale-up + EXPLAIN (ANALYZE, BUFFERS) suite
```

---

## 3. Component Summaries

### Component A — Object-Relational Core (`PostgreSQL 18`)
- **Object-Relational Features:** Custom composite type `address_type` (`street`, `city`, `wilaya`, `postal_code`, `country`), `TEXT[]` product tags array, custom `ENUM` types (`order_status_enum`, `payment_method_enum`, `payment_status_enum`, `staff_role_enum`), and table inheritance (`users` parent $\rightarrow$ `customers` and `staff_members` children).
- **Automated Business Logic:**
  - `sp_checkout_cart`: Locks active cart and target `products` rows (`FOR UPDATE`), validates stock, calculates totals, creates `orders`, `order_items`, and `payments` records, awards loyalty points, and clears the cart atomically.
  - **Triggers:** Automatic `order_audit_logs` tracking on status transitions, automatic `avg_rating` / `review_count` updates on verified reviews (`fn_has_purchased_product`), and automatic `low_stock_alerts` when inventory drops below 5 units.
- **Analytics & Security:** `mv_product_sales_summary` refreshed via `REFRESH MATERIALIZED VIEW CONCURRENTLY`, least-privilege database roles (`09_security.sql`), and Row-Level Security (RLS) isolating customer data.

### Component B — Polymorphic Catalog & Graph Recommendations (`MongoDB 8` & `Neo4j 5`)
- **MongoDB (`ecommerce_catalog.product_specs`):** Stores rich nested hardware specs indexed on `sku` (unique), `brand`, and `connectivity`, queried via dot-notation filters (`hardware.display.refresh_hz`), array matching (`connectivity`), and multi-stage aggregation pipelines (`$unwind` on `ports`, `$group` brand warranty/domain summaries).
- **Neo4j (`neo4j` graph):** Models `:Customer`, `:Product`, and `:Category` connected via `:BELONGS_TO`, `:SUBCATEGORY_OF`, `:PURCHASED`, `:VIEWED`, and `:COMPATIBLE_WITH` relationships for peer recommendations and shortest-path affinity discovery.

---

## 4. Clean Rebuild & Startup Guide

> **Lab Credentials Note:** In the standard UEF11 `docker-compose.yml`, the PostgreSQL superuser is `dbadmin` (database `advdb`), MongoDB uses `student` / `student` (`authSource=admin`), and Neo4j uses `neo4j` / `studentpw`. Keep `docker-compose.yml` unmodified for seamless grading.

### Step 1 — Wipe Profiled Volumes & Boot All Containers
Works identically on Windows PowerShell and Linux/macOS Bash:
```bash
docker compose --profile sql --profile doc --profile graph down -v
docker compose --profile sql --profile doc --profile graph up -d
docker compose ps
```
*PostgreSQL automatically executes `postgres/init/01_types.sql` through `09_security.sql` on container startup.*

### Step 2 — Initialize & Query MongoDB (`mongosh`)
**Windows PowerShell:**
```powershell
Get-Content -Raw -Encoding UTF8 mongodb/init/01_init_catalog.js | docker exec -i advdb-mongo mongosh -u student -p student --authenticationDatabase admin
Get-Content -Raw -Encoding UTF8 mongodb/queries/02_catalog_queries.js | docker exec -i advdb-mongo mongosh -u student -p student --authenticationDatabase admin
```
**Linux / macOS (Bash):**
```bash
docker exec -i advdb-mongo mongosh -u student -p student --authenticationDatabase admin < mongodb/init/01_init_catalog.js
docker exec -i advdb-mongo mongosh -u student -p student --authenticationDatabase admin < mongodb/queries/02_catalog_queries.js
```

### Step 3 — Initialize & Query Neo4j (`cypher-shell`)
**Windows PowerShell:**
```powershell
Get-Content -Raw -Encoding UTF8 neo4j/init/01_init_graph.cypher | docker exec -i advdb-neo4j cypher-shell -u neo4j -p studentpw
Get-Content -Raw -Encoding UTF8 neo4j/queries/02_recommendation_queries.cypher | docker exec -i advdb-neo4j cypher-shell -u neo4j -p studentpw
```
**Linux / macOS (Bash):**
```bash
docker exec -i advdb-neo4j cypher-shell -u neo4j -p studentpw < neo4j/init/01_init_graph.cypher
docker exec -i advdb-neo4j cypher-shell -u neo4j -p studentpw < neo4j/queries/02_recommendation_queries.cypher
```

---

## 5. Component C — Scale-Up & `EXPLAIN (ANALYZE, BUFFERS)` Benchmarks

### Run the Benchmark Suite
**Windows PowerShell:**
```powershell
Get-Content -Raw -Encoding UTF8 benchmarks/component_c_benchmarks.sql | docker exec -i advdb-postgres psql -U dbadmin -d advdb
```
**Linux / macOS (Bash):**
```bash
docker exec -i advdb-postgres psql -U dbadmin -d advdb < benchmarks/component_c_benchmarks.sql
```

### Verified Performance Results
`benchmarks/component_c_benchmarks.sql` scales the database using `generate_series` to **5,003 customers**, **50,008 products**, **100,002 orders**, and **200,004 order items**, then compares execution plans before and after adding composite covering B-tree and GIN indexes:

| Benchmark Query | Target Bottleneck | Before Indexing | After Indexing | Improvement |
| :--- | :--- | :--- | :--- | :--- |
| **Q1 (`orders`)** | Filter `status = 'delivered'` & `order_date >= '2026-10-01'` | `Seq Scan` (`6.032 ms`, `1,725` buffers) | `Bitmap Index Scan` via `idx_orders_status_date` (`1.577 ms`, `351` buffers) | **3.8x faster**, **80% fewer buffers** |
| **Q2 (`order_items`)** | Aggregate sales for `product_id = 1` (leading-miss composite PK) | `Index Scan` on `order_items_pkey` (`3.150 ms`, `555` buffers) | `Index Only Scan` via `idx_order_items_product_covering` (`0.075 ms`, `6` buffers) | **42x faster**, **99% fewer buffers** |
| **Q3 (`products`)** | Array containment `tags @> ARRAY['gaming', 'oled']` across 50k items | `Seq Scan` (`11.711 ms`, `1,555` buffers) | `Bitmap Index Scan` via `idx_products_tags_gin` (`3.551 ms`) | **3.3x faster** |
| **Q4 (`mv_product_sales_summary`)** | Top-10 product revenue ranking across 200k line items | Live 3-table join + group aggregation | `REFRESH MATERIALIZED VIEW CONCURRENTLY` + `top-N heapsort` (`8.059 ms`) | Precomputed concurrent analytics |