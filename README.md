# E-Commerce Polyglot Persistence Capstone (UEF11)

**Université Constantine 2 — Advanced Databases (2026/2027)**

## 1. Architecture Overview
This project implements a unified **E-Commerce & Marketplace** system using a polyglot persistence architecture on the standard UEF11 Docker lab:
- **PostgreSQL 18 (sql profile — Component A & C):** Object-relational core (address_type composite type, TEXT[] tags array, users -> customers/staff_members inheritance), 13 tables in 3NF, PL/pgSQL functions/triggers/procedures, ACID row-locked checkout (sp_checkout_cart), role-based views + materialized view, RBAC/Row-Level Security, and performance indexing (B-tree + GIN).
- **MongoDB 8 (doc profile — Component B Primary):** Native polymorphic document store (ecommerce_catalog.product_specs) storing category-specific nested hardware/peripheral schemas linked to PostgreSQL via sku.
- **Neo4j 5 (graph profile — Component B Extension):** Property graph (:Customer, :Product, :Category) powering collaborative filtering, variable-length category traversal, shortest-path affinity, and compatibility upsells linked via email and sku.

## 2. Clean Rebuild & Startup (Standard Lab)
> Note: In the standard course docker-compose.yml, the PostgreSQL superuser is dbadmin (database advdb). Keep docker-compose.yml unmodified so it runs identically on the grading environment.

### Step A — Wipe Volumes & Boot Containers
docker compose down -v
docker compose --profile sql --profile doc --profile graph up -d
docker compose ps

### Step B — Initialize & Query MongoDB (mongosh)
Get-Content -Raw -Encoding UTF8 mongodb/init/01_init_catalog.js | docker exec -i advdb-mongo mongosh -u student -p student --authenticationDatabase admin
Get-Content -Raw -Encoding UTF8 mongodb/queries/02_catalog_queries.js | docker exec -i advdb-mongo mongosh -u student -p student --authenticationDatabase admin

### Step C — Initialize & Query Neo4j (cypher-shell)
Get-Content -Raw -Encoding UTF8 neo4j/init/01_init_graph.cypher | docker exec -i advdb-neo4j cypher-shell -u neo4j -p studentpw
Get-Content -Raw -Encoding UTF8 neo4j/queries/02_recommendation_queries.cypher | docker exec -i advdb-neo4j cypher-shell -u neo4j -p studentpw

## 3. Component C — Performance & Tuning Benchmarks
Get-Content -Raw -Encoding UTF8 benchmarks/component_c_benchmarks.sql | docker exec -i advdb-postgres psql -U dbadmin -d advdb
