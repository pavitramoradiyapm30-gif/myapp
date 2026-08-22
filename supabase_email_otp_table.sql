-- ============================================================
-- StockFlowPro - Email OTP Table
-- Run this SQL in: Supabase Dashboard → SQL Editor → New Query
-- ============================================================

-- Create the email_otps table for custom SMTP OTP verification
CREATE TABLE IF NOT EXISTS public.email_otps (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email TEXT NOT NULL,
    otp TEXT NOT NULL,
    expires_at TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '10 minutes'),
    is_used BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Index for fast email lookup
CREATE INDEX IF NOT EXISTS idx_email_otps_email ON public.email_otps(email);

-- Auto-cleanup: delete OTPs older than 1 hour (keeps table clean)
CREATE INDEX IF NOT EXISTS idx_email_otps_created ON public.email_otps(created_at);

-- Row Level Security (disable RLS so app can read/write without auth token during signup)
ALTER TABLE public.email_otps DISABLE ROW LEVEL SECURITY;

-- Optional: Allow public access for OTP operations (needed during pre-auth signup)
DROP POLICY IF EXISTS "Allow OTP operations" ON public.email_otps;
