// ============================================================================
// 02_catalog_queries.js : 5 Meaningful Native MongoDB Queries (Part B)
// Includes nested dot-notation, multikey array queries, $exists, and aggregations
// ============================================================================

db = db.getSiblingDB("ecommerce_catalog");

// Q1. Deep Nested Dot-Notation Filter: OLED laptops with >= 32 GB RAM and 120Hz refresh
print("=== Q1: High-Refresh OLED Laptops (>= 32GB RAM) ===");
printjson(
  db.product_specs.find(
    {
      "hardware.display.panel": "OLED",
      "hardware.display.hz": { $gte: 120 },
      "hardware.ram.gb": { $gte: 32 }
    },
    { _id: 0, sku: 1, brand: 1, model: 1, "hardware.cpu": 1, "hardware.gpu": 1 }
  ).toArray()
);

// Q2. Multikey Array Regex + $all Filter: Wireless devices supporting Bluetooth AND >= 24-month warranty
print("=== Q2: Bluetooth Peripherals with Extended 24-Month Warranty ===");
printjson(
  db.product_specs.find(
    {
      connectivity: { $regex: /^Bluetooth/i },
      warranty_months: { $gte: 24 }
    },
    { _id: 0, sku: 1, brand: 1, model: 1, connectivity: 1, warranty_months: 1 }
  ).toArray()
);

// Q3. Polymorphic Schema Presence ($exists): Tactile mechanical keyboards with hot-swappable PCBs
print("=== Q3: Hot-Swappable Tactile Mechanical Keyboards ===");
printjson(
  db.product_specs.find(
    {
      mechanical: { $exists: true },
      "mechanical.actuation": "Tactile",
      "mechanical.hot_swappable": true
    },
    { _id: 0, sku: 1, brand: 1, model: 1, mechanical: 1 }
  ).toArray()
);

// Q4. Aggregation Pipeline 1 ($unwind + $group + $sort): Rank most common I/O ports across all laptops
print("=== Q4 (Aggregation): Most Common Hardware Ports Across Laptop Lineup ===");
printjson(
  db.product_specs.aggregate([
    { $match: { ports: { $exists: true } } },
    { $unwind: "$ports" },
    {
      $group: {
        _id: "$ports",
        laptop_count: { $sum: 1 },
        models: { $push: "$model" }
      }
    },
    { $sort: { laptop_count: -1, _id: 1 } }
  ]).toArray()
);

// Q5. Aggregation Pipeline 2 ($facet / Polymorphic Domain Classification & Avg Warranty by Brand)
print("=== Q5 (Aggregation): Brand Portfolio Summary & Average Warranty ===");
printjson(
  db.product_specs.aggregate([
    {
      $addFields: {
        domain: {
          $switch: {
            branches: [
              { case: { $ifNull: ["$hardware", false] }, then: "Laptops" },
              { case: { $ifNull: ["$mechanical", false] }, then: "Keyboards" },
              { case: { $ifNull: ["$ergonomics", false] }, then: "Mice" },
              { case: { $ifNull: ["$acoustics", false] }, then: "Audio" }
            ],
            default: "Other"
          }
        }
      }
    },
    {
      $group: {
        _id: "$brand",
        product_count: { $sum: 1 },
        domains: { $addToSet: "$domain" },
        avg_warranty_months: { $avg: "$warranty_months" },
        skus: { $push: "$sku" }
      }
    },
    { $sort: { product_count: -1, _id: 1 } }
  ]).toArray()
);