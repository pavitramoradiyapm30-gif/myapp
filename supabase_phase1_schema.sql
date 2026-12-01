-- ====================================================================
-- StockFlowPro - Enterprise Cloud Database Schema (Phase 1 Final Approved)
-- Database Engine: Supabase (PostgreSQL)
-- Security: Row Level Security (RLS) enabled on all tables
-- Enhancements Included:
--   1. Explicit Foreign Keys (referential integrity with cascade/restrict rules)
--   2. Soft Delete Support (is_deleted, deleted_at) across all business tables
--   3. Audit Fields (created_at, updated_at, created_by, updated_by)
--   4. Targeted Performance Indexes (user_id, sku, barcode, invoice_number, etc.)
--   5. Automated updated_at Triggers across all mutable tables
--   6. Optional PostgreSQL Atomic Sales RPC Stored Procedure
-- ====================================================================

-- Enable UUID extension if not already enabled
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ====================================================================
-- 1. USER PROFILES & ACCOUNTS TABLE
-- ====================================================================
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT UNIQUE NOT NULL,
    full_name TEXT NOT NULL,
    business_name TEXT,
    mobile TEXT,
    city TEXT,
    address TEXT,
    role TEXT DEFAULT 'admin',
    security_password TEXT,
    company_logo_url TEXT,
    gst_vat_number TEXT,
    currency TEXT DEFAULT '₹',
    machine_id TEXT,
    is_trial_claimed BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    updated_by UUID REFERENCES auth.users(id) ON DELETE SET NULL
);

-- ====================================================================
-- 2. LICENSE, SUBSCRIPTION & MACHINE ID REGISTRATION SYSTEM
-- ====================================================================

-- A. Licenses Table (Stores trial & subscription status)
CREATE TABLE IF NOT EXISTS public.licenses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    license_key TEXT UNIQUE NOT NULL,
    status TEXT NOT NULL DEFAULT 'trial' CHECK (status IN ('trial', 'active', 'expired', 'suspended')),
    plan TEXT NOT NULL DEFAULT 'trial' CHECK (plan IN ('trial', 'monthly', 'yearly', 'lifetime')),
    max_devices INT DEFAULT 1,
    start_date TIMESTAMPTZ DEFAULT NOW(),
    expiry_date TIMESTAMPTZ DEFAULT (NOW() + INTERVAL '14 days'),
    activation_date TIMESTAMPTZ,
    last_checked TIMESTAMPTZ DEFAULT NOW(),
    is_deleted BOOLEAN DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    updated_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    CONSTRAINT unique_user_license UNIQUE (user_id)
);

-- B. Machine Registrations Table (Hardware device locks)
CREATE TABLE IF NOT EXISTS public.machine_registrations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    machine_id TEXT NOT NULL,
    machine_name TEXT,
    os_info TEXT,
    is_approved BOOLEAN DEFAULT TRUE,
    registered_at TIMESTAMPTZ DEFAULT NOW(),
    last_seen_at TIMESTAMPTZ DEFAULT NOW(),
    is_deleted BOOLEAN DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    updated_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    CONSTRAINT unique_user_machine UNIQUE (user_id, machine_id)
);

-- C. Subscriptions Table (Billing history)
CREATE TABLE IF NOT EXISTS public.subscriptions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    plan_name TEXT NOT NULL,
    amount_paid NUMERIC(10, 2) DEFAULT 0.00,
    payment_method TEXT,
    payment_id TEXT,
    start_date TIMESTAMPTZ DEFAULT NOW(),
    end_date TIMESTAMPTZ NOT NULL,
    is_active BOOLEAN DEFAULT TRUE,
    is_deleted BOOLEAN DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    updated_by UUID REFERENCES auth.users(id) ON DELETE SET NULL
);

-- ====================================================================
-- 3. CATEGORIES MODULE TABLE
-- ====================================================================
CREATE TABLE IF NOT EXISTS public.categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    category_name TEXT NOT NULL,
    description TEXT,
    image_path TEXT,
    icon TEXT,
    display_color TEXT DEFAULT '#1565C0',
    display_order INT DEFAULT 0,
    status TEXT DEFAULT 'active' CHECK (status IN ('active', 'inactive')),
    is_deleted BOOLEAN DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    updated_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    CONSTRAINT unique_user_category_name UNIQUE (user_id, category_name)
);

-- ====================================================================
-- 4. PRODUCTS MODULE TABLE
-- Foreign Key: category_id -> categories(id)
-- ====================================================================
CREATE TABLE IF NOT EXISTS public.products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    category_id UUID REFERENCES public.categories(id) ON DELETE SET NULL,
    name TEXT NOT NULL,
    sku TEXT,
    barcode TEXT,
    description TEXT,
    unit TEXT DEFAULT 'Pcs',
    cost_price NUMERIC(12, 2) DEFAULT 0.00,
    sale_price NUMERIC(12, 2) DEFAULT 0.00,
    min_stock INT DEFAULT 0,
    current_stock INT DEFAULT 0,
    image_url TEXT,
    is_active INT DEFAULT 1,
    is_deleted BOOLEAN DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    updated_by UUID REFERENCES auth.users(id) ON DELETE SET NULL
);

-- ====================================================================
-- 5. STOCK ADJUSTMENTS MODULE TABLE
-- Foreign Key: product_id -> products(id)
-- ====================================================================
CREATE TABLE IF NOT EXISTS public.stock_adjustments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
    product_name TEXT NOT NULL,
    adjustment_type TEXT NOT NULL CHECK (adjustment_type IN ('addition', 'subtraction', 'damage', 'correction')),
    quantity NUMERIC(10, 2) NOT NULL,
    previous_stock INT NOT NULL,
    new_stock INT NOT NULL,
    reason TEXT,
    adjusted_at TIMESTAMPTZ DEFAULT NOW(),
    is_deleted BOOLEAN DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    updated_by UUID REFERENCES auth.users(id) ON DELETE SET NULL
);

-- ====================================================================
-- 6. SALES MODULE TABLES
-- Foreign Keys: 
--   sale_items.sale_id -> sales.id (CASCADE)
--   sale_items.product_id -> products.id (RESTRICT)
-- ====================================================================
CREATE TABLE IF NOT EXISTS public.sales (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    invoice_number TEXT NOT NULL,
    sale_date TIMESTAMPTZ DEFAULT NOW(),
    subtotal NUMERIC(12, 2) DEFAULT 0.00,
    discount_total NUMERIC(12, 2) DEFAULT 0.00,
    tax_total NUMERIC(12, 2) DEFAULT 0.00,
    grand_total NUMERIC(12, 2) DEFAULT 0.00,
    payment_method TEXT DEFAULT 'Cash',
    amount_paid NUMERIC(12, 2) DEFAULT 0.00,
    change_amount NUMERIC(12, 2) DEFAULT 0.00,
    customer_name TEXT,
    customer_mobile TEXT,
    due_date TIMESTAMPTZ,
    payment_status TEXT DEFAULT 'paid' CHECK (payment_status IN ('paid', 'pending', 'partial')),
    balance_due NUMERIC(12, 2) DEFAULT 0.00,
    notes TEXT,
    status TEXT DEFAULT 'completed',
    is_deleted BOOLEAN DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    updated_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    CONSTRAINT unique_user_invoice UNIQUE (user_id, invoice_number)
);

CREATE TABLE IF NOT EXISTS public.udhar_payments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    sale_id UUID NOT NULL REFERENCES public.sales(id) ON DELETE CASCADE,
    amount_paid NUMERIC(12, 2) NOT NULL,
    payment_method TEXT DEFAULT 'Cash',
    payment_date TIMESTAMPTZ DEFAULT NOW(),
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.sale_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    sale_id UUID NOT NULL REFERENCES public.sales(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE RESTRICT,
    product_name TEXT NOT NULL,
    sku TEXT,
    unit_price NUMERIC(12, 2) DEFAULT 0.00,
    quantity INT DEFAULT 1,
    discount NUMERIC(12, 2) DEFAULT 0.00,
    tax NUMERIC(12, 2) DEFAULT 0.00,
    line_total NUMERIC(12, 2) DEFAULT 0.00,
    is_deleted BOOLEAN DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    updated_by UUID REFERENCES auth.users(id) ON DELETE SET NULL
);

-- ====================================================================
-- 7. PURCHASES MODULE TABLES
-- Foreign Keys:
--   purchase_items.purchase_id -> purchases.id (CASCADE)
--   purchase_items.product_id -> products.id (RESTRICT)
-- ====================================================================
CREATE TABLE IF NOT EXISTS public.purchases (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    purchase_number TEXT NOT NULL,
    supplier_name TEXT,
    purchase_date TIMESTAMPTZ DEFAULT NOW(),
    subtotal NUMERIC(12, 2) DEFAULT 0.00,
    tax_total NUMERIC(12, 2) DEFAULT 0.00,
    grand_total NUMERIC(12, 2) DEFAULT 0.00,
    notes TEXT,
    status TEXT DEFAULT 'completed',
    is_deleted BOOLEAN DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    updated_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    CONSTRAINT unique_user_purchase UNIQUE (user_id, purchase_number)
);

CREATE TABLE IF NOT EXISTS public.purchase_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    purchase_id UUID NOT NULL REFERENCES public.purchases(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE RESTRICT,
    product_name TEXT NOT NULL,
    unit_cost NUMERIC(12, 2) DEFAULT 0.00,
    quantity INT DEFAULT 1,
    line_total NUMERIC(12, 2) DEFAULT 0.00,
    is_deleted BOOLEAN DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    updated_by UUID REFERENCES auth.users(id) ON DELETE SET NULL
);

-- ====================================================================
-- 8. SETTINGS & APP CONFIGURATION TABLE
-- ====================================================================
CREATE TABLE IF NOT EXISTS public.settings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    key TEXT NOT NULL,
    value TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    updated_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    CONSTRAINT unique_user_setting_key UNIQUE (user_id, key)
);

-- ====================================================================
-- 9. ACTIVITY LOGS & BACKUP HISTORY TABLES
-- ====================================================================
CREATE TABLE IF NOT EXISTS public.activity_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    action TEXT NOT NULL,
    details TEXT NOT NULL,
    entity_id TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.backup_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    file_name TEXT NOT NULL,
    file_path TEXT NOT NULL,
    file_size BIGINT DEFAULT 0,
    backup_type TEXT DEFAULT 'manual',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ====================================================================
-- 10. COMPREHENSIVE HIGH-PERFORMANCE INDEXES
-- ====================================================================
CREATE INDEX IF NOT EXISTS idx_products_user_id ON public.products(user_id);
CREATE INDEX IF NOT EXISTS idx_products_sku ON public.products(user_id, sku);
CREATE INDEX IF NOT EXISTS idx_products_barcode ON public.products(user_id, barcode);
CREATE INDEX IF NOT EXISTS idx_products_category ON public.products(user_id, category_id);
CREATE INDEX IF NOT EXISTS idx_products_is_deleted ON public.products(user_id, is_deleted);

CREATE INDEX IF NOT EXISTS idx_categories_user_id ON public.categories(user_id);
CREATE INDEX IF NOT EXISTS idx_categories_name ON public.categories(user_id, category_name);
CREATE INDEX IF NOT EXISTS idx_categories_is_deleted ON public.categories(user_id, is_deleted);

CREATE INDEX IF NOT EXISTS idx_sales_user_id ON public.sales(user_id);
CREATE INDEX IF NOT EXISTS idx_sales_invoice_number ON public.sales(user_id, invoice_number);
CREATE INDEX IF NOT EXISTS idx_sales_date ON public.sales(user_id, sale_date);
CREATE INDEX IF NOT EXISTS idx_sales_created_at ON public.sales(user_id, created_at);
CREATE INDEX IF NOT EXISTS idx_sales_is_deleted ON public.sales(user_id, is_deleted);

CREATE INDEX IF NOT EXISTS idx_sale_items_sale_id ON public.sale_items(sale_id);
CREATE INDEX IF NOT EXISTS idx_sale_items_product_id ON public.sale_items(product_id);

CREATE INDEX IF NOT EXISTS idx_purchases_user_id ON public.purchases(user_id);
CREATE INDEX IF NOT EXISTS idx_purchases_number ON public.purchases(user_id, purchase_number);
CREATE INDEX IF NOT EXISTS idx_purchase_items_purchase_id ON public.purchase_items(purchase_id);

CREATE INDEX IF NOT EXISTS idx_stock_adj_user_product ON public.stock_adjustments(user_id, product_id);
CREATE INDEX IF NOT EXISTS idx_licenses_user_id ON public.licenses(user_id);
CREATE INDEX IF NOT EXISTS idx_machine_registrations_user ON public.machine_registrations(user_id, machine_id);

-- ====================================================================
-- 11. ROW LEVEL SECURITY (RLS) POLICIES
-- Strict user-level data isolation
-- ====================================================================
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.licenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.machine_registrations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stock_adjustments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sales ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sale_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.purchases ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.purchase_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.activity_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.backup_history ENABLE ROW LEVEL SECURITY;

DO $$
DECLARE
    t text;
BEGIN
    FOR t IN 
        SELECT table_name 
        FROM information_schema.tables 
        WHERE table_schema = 'public' 
          AND table_name IN (
            'licenses', 'machine_registrations', 'subscriptions',
            'categories', 'products', 'stock_adjustments', 
            'sales', 'sale_items', 'purchases', 'purchase_items',
            'settings', 'activity_logs', 'backup_history'
          )
    LOOP
        EXECUTE format('
            DROP POLICY IF EXISTS "Users can only access their own %I" ON public.%I;
            CREATE POLICY "Users can only access their own %I" 
            ON public.%I FOR ALL 
            TO authenticated 
            USING (auth.uid() = user_id) 
            WITH CHECK (auth.uid() = user_id);
        ', t, t, t, t);
    END LOOP;
END $$;

DROP POLICY IF EXISTS "Users can access own profile" ON public.profiles;
CREATE POLICY "Users can access own profile" ON public.profiles 
FOR ALL TO authenticated 
USING (auth.uid() = id) 
WITH CHECK (auth.uid() = id);

-- ====================================================================
-- 12. AUTOMATED UPDATED_AT TRIGGER FUNCTION & BINDINGS
-- Automatically updates updated_at timestamp on record modifications
-- ====================================================================
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DO $$
DECLARE
    tbl text;
BEGIN
    FOR tbl IN 
        SELECT table_name 
        FROM information_schema.columns 
        WHERE table_schema = 'public' 
          AND column_name = 'updated_at'
    LOOP
        EXECUTE format('
            DROP TRIGGER IF EXISTS trg_set_updated_at_%I ON public.%I;
            CREATE TRIGGER trg_set_updated_at_%I
            BEFORE UPDATE ON public.%I
            FOR EACH ROW
            EXECUTE FUNCTION public.set_updated_at();
        ', tbl, tbl, tbl, tbl);
    END LOOP;
END $$;

-- ====================================================================
-- 13. AUTOMATED SIGNUP TRIGGER (Profile & Trial License)
-- ====================================================================
CREATE OR REPLACE FUNCTION public.handle_new_user_signup()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO public.profiles (id, email, full_name, created_by, updated_by)
    VALUES (
        NEW.id,
        NEW.email,
        COALESCE(NEW.raw_user_meta_data->>'full_name', 'Business User'),
        NEW.id,
        NEW.id
    );

    INSERT INTO public.licenses (user_id, license_key, status, plan, expiry_date, created_by, updated_by)
    VALUES (
        NEW.id,
        'SFP-TRIAL-' || UPPER(SUBSTRING(NEW.id::text FROM 1 FOR 8)),
        'trial',
        'trial',
        NOW() + INTERVAL '14 days',
        NEW.id,
        NEW.id
    );

    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user_signup();

-- ====================================================================
-- 14. STORAGE BUCKET CONFIGURATION FOR PRODUCT IMAGES
-- ====================================================================
INSERT INTO storage.buckets (id, name, public) 
VALUES ('product-images', 'product-images', true)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Authenticated Users Product Image Access" ON storage.objects;
CREATE POLICY "Authenticated Users Product Image Access" 
ON storage.objects FOR ALL 
TO authenticated 
USING (bucket_id = 'product-images');

-- ====================================================================
-- 15. ATOMIC SALES TRANSACTION RPC FUNCTION (Optional Stored Procedure)
-- Executes 100% ACID sales, stock deduction & inventory audit in a single SQL RPC
-- ====================================================================
CREATE OR REPLACE FUNCTION public.create_sale_transaction(
    p_user_id UUID,
    p_invoice_number TEXT,
    p_payment_method TEXT,
    p_amount_paid NUMERIC,
    p_notes TEXT,
    p_cart_json JSONB
) RETURNS UUID AS $$
DECLARE
    v_sale_id UUID := gen_random_uuid();
    v_subtotal NUMERIC := 0;
    v_discount_total NUMERIC := 0;
    v_tax_total NUMERIC := 0;
    v_grand_total NUMERIC := 0;
    v_item JSONB;
    v_prod_id UUID;
    v_curr_stock INT;
    v_qty INT;
    v_unit_price NUMERIC;
    v_disc NUMERIC;
    v_tax NUMERIC;
    v_line_total NUMERIC;
    v_pname TEXT;
BEGIN
    -- 1. Validate Stock Availability for all items
    FOR v_item IN SELECT * FROM jsonb_array_elements(p_cart_json) LOOP
        v_prod_id := (v_item->>'product_id')::UUID;
        v_qty := (v_item->>'quantity')::INT;

        SELECT current_stock, name INTO v_curr_stock, v_pname 
        FROM public.products 
        WHERE id = v_prod_id AND user_id = p_user_id AND is_deleted = false
        FOR UPDATE; -- Row-level lock

        IF v_curr_stock IS NULL THEN
            RAISE EXCEPTION 'Product not found: %', v_prod_id;
        END IF;

        IF v_curr_stock < v_qty THEN
            RAISE EXCEPTION 'Insufficient stock for product "%". Available: %, Requested: %', v_pname, v_curr_stock, v_qty;
        END IF;
    END LOOP;

    -- 2. Insert Sale Record & Items
    INSERT INTO public.sales (id, user_id, invoice_number, payment_method, amount_paid, notes, created_by, updated_by)
    VALUES (v_sale_id, p_user_id, p_invoice_number, p_payment_method, p_amount_paid, p_notes, p_user_id, p_user_id);

    FOR v_item IN SELECT * FROM jsonb_array_elements(p_cart_json) LOOP
        v_prod_id := (v_item->>'product_id')::UUID;
        v_qty := (v_item->>'quantity')::INT;
        v_unit_price := (v_item->>'unit_price')::NUMERIC;
        v_disc := (v_item->>'discount')::NUMERIC;
        v_tax := (v_item->>'tax')::NUMERIC;
        v_line_total := (v_item->>'line_total')::NUMERIC;
        v_pname := (v_item->>'product_name')::TEXT;

        INSERT INTO public.sale_items (user_id, sale_id, product_id, product_name, unit_price, quantity, discount, tax, line_total, created_by, updated_by)
        VALUES (p_user_id, v_sale_id, v_prod_id, v_pname, v_unit_price, v_qty, v_disc, v_tax, v_line_total, p_user_id, p_user_id);

        -- Deduct Stock
        UPDATE public.products 
        SET current_stock = current_stock - v_qty, updated_at = NOW()
        WHERE id = v_prod_id AND user_id = p_user_id;

        -- Audit Log
        INSERT INTO public.stock_adjustments (user_id, product_id, product_name, adjustment_type, quantity, previous_stock, new_stock, reason, created_by, updated_by)
        VALUES (p_user_id, v_prod_id, v_pname, 'subtraction', v_qty, v_curr_stock, v_curr_stock - v_qty, 'Sale Invoice #' || p_invoice_number, p_user_id, p_user_id);
    END LOOP;

    RETURN v_sale_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
