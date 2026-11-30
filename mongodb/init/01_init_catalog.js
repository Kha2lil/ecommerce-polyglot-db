// ============================================================================
// 01_init_catalog.js : Native Document Model for Polymorphic Catalog (Part B)
// Polyglot Bridge: `sku` (links to PostgreSQL `products.sku`)
// ============================================================================

db = db.getSiblingDB("ecommerce_catalog");
db.product_specs.drop();

db.product_specs.insertMany([
  {
    sku: "SKU-LAP-001",
    brand: "Lenovo",
    model: "ThinkPad X1 Carbon Gen 12",
    hardware: {
      cpu: { vendor: "Intel", series: "Core Ultra 7 155H", cores: 16, boost_ghz: 4.8 },
      ram: { gb: 32, standard: "LPDDR5x", mhz: 6400, upgradeable: false },
      storage: { gb: 1024, bus: "PCIe 4.0 NVMe" },
      display: { inches: 14.0, resolution: "2880x1800", panel: "OLED", hz: 120 }
    },
    ports: ["2x Thunderbolt 4", "2x USB-A 3.2", "HDMI 2.1", "3.5mm Combo"],
    certifications: ["MIL-STD-810H", "Intel Evo"],
    warranty_months: 24
  },
  {
    sku: "SKU-LAP-005",
    brand: "Apple",
    model: "MacBook Pro 14 M3 Pro",
    hardware: {
      cpu: { vendor: "Apple", series: "M3 Pro", cores: 12, boost_ghz: 4.05 },
      ram: { gb: 18, standard: "Unified LPDDR5", mhz: 6400, upgradeable: false },
      storage: { gb: 512, bus: "Apple NVMe" },
      display: { inches: 14.2, resolution: "3024x1964", panel: "Mini-LED", hz: 120 }
    },
    ports: ["3x Thunderbolt 4", "HDMI 2.1", "SDXC Card Slot", "MagSafe 3"],
    certifications: ["ENERGY STAR"],
    warranty_months: 12
  },
  {
    sku: "SKU-LAP-006",
    brand: "ASUS",
    model: "ROG Zephyrus G14",
    hardware: {
      cpu: { vendor: "AMD", series: "Ryzen 9 8945HS", cores: 8, boost_ghz: 5.2 },
      gpu: { vendor: "NVIDIA", model: "RTX 4070", vram_gb: 8 },
      ram: { gb: 32, standard: "LPDDR5x", mhz: 6400, upgradeable: false },
      storage: { gb: 1024, bus: "PCIe 4.0 NVMe" },
      display: { inches: 14.0, resolution: "2880x1800", panel: "OLED", hz: 120 }
    },
    ports: ["1x USB4", "1x USB-C 3.2", "2x USB-A 3.2", "HDMI 2.1", "microSD"],
    certifications: ["Pantone Validated", "G-SYNC"],
    warranty_months: 24
  },
  {
    sku: "SKU-KEY-002",
    brand: "Keychron",
    model: "Q1 Pro",
    mechanical: {
      form_factor: "75%",
      switch_model: "Keychron K Pro Banana",
      actuation: "Tactile",
      hot_swappable: true,
      gasket_mounted: true,
      chassis: "6063 CNC Aluminum"
    },
    connectivity: ["Bluetooth 5.1", "USB-C Wired"],
    battery_mah: 4000,
    programmable_via: ["QMK", "VIA"],
    warranty_months: 12
  },
  {
    sku: "SKU-KEY-007",
    brand: "Logitech",
    model: "MX Mechanical Mini",
    mechanical: {
      form_factor: "75%",
      switch_model: "Kailh Choc V2 Tactile Quiet",
      actuation: "Tactile",
      hot_swappable: false,
      gasket_mounted: false,
      chassis: "Aluminum Top Case"
    },
    connectivity: ["Bluetooth Low Energy", "Logi Bolt Receiver"],
    battery_mah: 1500,
    programmable_via: ["Logi Options+"],
    warranty_months: 24
  },
  {
    sku: "SKU-MOU-003",
    brand: "Logitech",
    model: "MX Master 3S",
    ergonomics: {
      handedness: "Right-handed",
      sensor: "Darkfield",
      dpi: { min: 200, max: 8000, step: 50 },
      scroll: "MagSpeed Electromagnetic",
      quiet_clicks: true
    },
    connectivity: ["Bluetooth Low Energy", "Logi Bolt Receiver"],
    battery_life_days: 70,
    warranty_months: 24
  },
  {
    sku: "SKU-AUD-004",
    brand: "Sony",
    model: "WH-1000XM5",
    acoustics: {
      driver_mm: 30,
      anc: { enabled: true, chips: ["V1", "QN1"], mic_count: 8 },
      supported_codecs: ["LDAC", "AAC", "SBC"]
    },
    battery_hours: { anc_on: 30, anc_off: 40 },
    multipoint_pairing: true,
    weight_grams: 250,
    warranty_months: 12
  },
  {
    sku: "SKU-AUD-008",
    brand: "Bose",
    model: "QuietComfort Ultra",
    acoustics: {
      driver_mm: 35,
      anc: { enabled: true, chips: ["CustomTune DSP"], mic_count: 6 },
      supported_codecs: ["aptX Adaptive", "AAC", "SBC"]
    },
    battery_hours: { anc_on: 24, anc_off: 32 },
    multipoint_pairing: true,
    weight_grams: 252,
    warranty_months: 12
  }
]);

db.product_specs.createIndex({ sku: 1 }, { unique: true });
db.product_specs.createIndex({ brand: 1 });
db.product_specs.createIndex({ connectivity: 1 });