-- ============================================================================
-- FitFuel AI: User AI Quota & Limits Tracking (table only)
--
-- Daily limits for AI chat & AI food scans live in this table. The logic that
-- decides each user's limits (Free vs Pro) and consumes quota atomically is in
--   supabase/migrations/013_subscription_entitlements.sql
-- Run this file first on a fresh project, then that migration.
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.user_ai_limits (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  plan_type TEXT DEFAULT 'free',            -- 'free' or an active paid plan id
  daily_chat_limit INT DEFAULT 3,
  daily_scan_limit INT DEFAULT 3,
  chats_used_today INT DEFAULT 0,
  scans_used_today INT DEFAULT 0,
  last_reset_date DATE DEFAULT CURRENT_DATE
);

-- Users can read their own usage; all writes go through the SECURITY DEFINER
-- functions (migration 013), never directly from the client.
ALTER TABLE public.user_ai_limits ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can read their own ai limits" ON public.user_ai_limits;
CREATE POLICY "Users can read their own ai limits"
  ON public.user_ai_limits
  FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);
