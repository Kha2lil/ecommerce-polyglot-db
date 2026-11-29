-- ============================================================================
-- 01_types.sql : Custom ENUMs & Composite Types (Component A)
-- ============================================================================

-- Order lifecycle states
CREATE TYPE order_status_enum AS ENUM (
    'pending',
    'paid',
    'shipped',
    'delivered',
    'cancelled'
);

-- Supported single-merchant payment methods
CREATE TYPE payment_method_enum AS ENUM (
    'EDAHABIA',
    'VISA'
);

-- Payment processing states
CREATE TYPE payment_status_enum AS ENUM (
    'pending',
    'completed',
    'failed',
    'refunded'
);

-- Internal staff roles
CREATE TYPE staff_role_enum AS ENUM (
    'admin',
    'inventory_manager',
    'support_agent'
);

-- Composite type for structured shipping/billing addresses
CREATE TYPE address_type AS (
    street      VARCHAR(150),
    city        VARCHAR(80),
    wilaya      VARCHAR(80),
    postal_code VARCHAR(10),
    country     VARCHAR(60)
);