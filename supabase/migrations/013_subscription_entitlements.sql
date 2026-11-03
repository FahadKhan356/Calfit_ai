-- ============================================================================
-- 013 · Subscription entitlements & daily AI quotas
--
-- Plan model (mirrors lib/core/domain/entities/plan_limits.dart — keep in sync)
--
--   Feature                 Free        Pro (any active paid plan)
--   ----------------------  ----------  --------------------------
--   AI food photo scans     3 / day     Unlimited (sentinel 1000000)
--   AI coach chats          3 / day     100 / day
--   Calories + macros       yes         yes
--   Micronutrients          locked      yes   (gated in the app UI)
--
-- Who is "Pro" is decided HERE, on the server, from public.subscriptions
-- (status = 'active' and not expired). The app never gets to say it is Pro.
--
-- Safe to re-run. Apply in the Supabase SQL editor.
-- ============================================================================

-- 1. Table defaults -----------------------------------------------------------
ALTER TABLE public.user_ai_limits
  ALTER COLUMN daily_chat_limit SET DEFAULT 3,
  ALTER COLUMN daily_scan_limit SET DEFAULT 3;

-- 2. Users may READ their usage, but never write it. ---------------------------
--    (Previously FOR ALL: a user could reset scans_used_today with one REST
--    call.) Writes now happen only through the SECURITY DEFINER functions.
DROP POLICY IF EXISTS "Users can manage their own ai limits" ON public.user_ai_limits;
DROP POLICY IF EXISTS "Users can read their own ai limits" ON public.user_ai_limits;
CREATE POLICY "Users can read their own ai limits"
  ON public.user_ai_limits
  FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

-- 3. Server-side plan resolution ----------------------------------------------
CREATE OR REPLACE FUNCTION public.resolve_plan_limits(p_user_id UUID)
RETURNS TABLE (o_plan TEXT, o_chat_limit INT, o_scan_limit INT)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_plan TEXT;
BEGIN
  SELECT s.plan
    INTO v_plan
    FROM public.subscriptions s
   WHERE s.user_id = p_user_id
     AND s.status = 'active'
     AND s.plan <> 'free'
     AND (s.expires_at IS NULL OR s.expires_at > NOW())
   LIMIT 1;

  IF v_plan IS NULL THEN
    RETURN QUERY SELECT 'free'::TEXT, 3, 3;
  ELSE
    RETURN QUERY SELECT v_plan, 100, 1000000;
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.resolve_plan_limits(UUID) FROM PUBLIC;

-- 4. Atomic check-and-consume --------------------------------------------------
CREATE OR REPLACE FUNCTION public.check_and_consume_ai_quota(
  p_user_id UUID,
  p_quota_type TEXT,                       -- 'chat' | 'scan'
  p_local_date DATE DEFAULT CURRENT_DATE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_plan TEXT;
  v_chat_limit INT;
  v_scan_limit INT;
  v_date DATE;
  v_row public.user_ai_limits%ROWTYPE;
  v_allowed BOOLEAN := FALSE;
  v_used INT := 0;
  v_limit INT := 0;
BEGIN
  -- A signed-in user may only touch their own quota.
  IF auth.uid() IS NOT NULL AND auth.uid() <> p_user_id THEN
    RAISE EXCEPTION 'not allowed';
  END IF;
  IF p_quota_type NOT IN ('chat', 'scan') THEN
    RAISE EXCEPTION 'invalid quota type: %', p_quota_type;
  END IF;

  -- The client sends its local calendar date (so the day rolls over at local
  -- midnight). Trust it only within a timezone's reach of the server date.
  v_date := CASE
    WHEN ABS(p_local_date - CURRENT_DATE) <= 1 THEN p_local_date
    ELSE CURRENT_DATE
  END;

  SELECT r.o_plan, r.o_chat_limit, r.o_scan_limit
    INTO v_plan, v_chat_limit, v_scan_limit
    FROM public.resolve_plan_limits(p_user_id) r;

  -- Ensure the row exists, refresh limits from the real plan, and roll the
  -- counters over when a new day starts. The date only ever moves forward.
  INSERT INTO public.user_ai_limits (
    user_id, plan_type, daily_chat_limit, daily_scan_limit,
    chats_used_today, scans_used_today, last_reset_date
  )
  VALUES (p_user_id, v_plan, v_chat_limit, v_scan_limit, 0, 0, v_date)
  ON CONFLICT (user_id) DO UPDATE SET
    plan_type        = EXCLUDED.plan_type,
    daily_chat_limit = EXCLUDED.daily_chat_limit,
    daily_scan_limit = EXCLUDED.daily_scan_limit,
    chats_used_today = CASE WHEN user_ai_limits.last_reset_date < v_date
                            THEN 0 ELSE user_ai_limits.chats_used_today END,
    scans_used_today = CASE WHEN user_ai_limits.last_reset_date < v_date
                            THEN 0 ELSE user_ai_limits.scans_used_today END,
    last_reset_date  = GREATEST(user_ai_limits.last_reset_date, v_date);

  -- Row lock => two simultaneous scans cannot both take the last free slot.
  SELECT * INTO v_row FROM public.user_ai_limits WHERE user_id = p_user_id FOR UPDATE;

  IF p_quota_type = 'chat' THEN
    v_limit := v_row.daily_chat_limit;
    v_used := v_row.chats_used_today;
    IF v_used < v_limit THEN
      UPDATE public.user_ai_limits
         SET chats_used_today = chats_used_today + 1
       WHERE user_id = p_user_id;
      v_allowed := TRUE;
      v_used := v_used + 1;
    END IF;
  ELSE
    v_limit := v_row.daily_scan_limit;
    v_used := v_row.scans_used_today;
    IF v_used < v_limit THEN
      UPDATE public.user_ai_limits
         SET scans_used_today = scans_used_today + 1
       WHERE user_id = p_user_id;
      v_allowed := TRUE;
      v_used := v_used + 1;
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'allowed',     v_allowed,
    'quota_type',  p_quota_type,
    'used_today',  v_used,
    'daily_limit', v_limit,
    'remaining',   GREATEST(0, v_limit - v_used),
    'plan_type',   v_plan
  );
END;
$$;

-- 5. Read-only status (no consumption) ----------------------------------------
CREATE OR REPLACE FUNCTION public.get_user_ai_limits(
  p_user_id UUID,
  p_local_date DATE DEFAULT CURRENT_DATE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_plan TEXT;
  v_chat_limit INT;
  v_scan_limit INT;
  v_date DATE;
  v_row public.user_ai_limits%ROWTYPE;
BEGIN
  IF auth.uid() IS NOT NULL AND auth.uid() <> p_user_id THEN
    RAISE EXCEPTION 'not allowed';
  END IF;

  v_date := CASE
    WHEN ABS(p_local_date - CURRENT_DATE) <= 1 THEN p_local_date
    ELSE CURRENT_DATE
  END;

  SELECT r.o_plan, r.o_chat_limit, r.o_scan_limit
    INTO v_plan, v_chat_limit, v_scan_limit
    FROM public.resolve_plan_limits(p_user_id) r;

  INSERT INTO public.user_ai_limits (
    user_id, plan_type, daily_chat_limit, daily_scan_limit,
    chats_used_today, scans_used_today, last_reset_date
  )
  VALUES (p_user_id, v_plan, v_chat_limit, v_scan_limit, 0, 0, v_date)
  ON CONFLICT (user_id) DO UPDATE SET
    plan_type        = EXCLUDED.plan_type,
    daily_chat_limit = EXCLUDED.daily_chat_limit,
    daily_scan_limit = EXCLUDED.daily_scan_limit,
    chats_used_today = CASE WHEN user_ai_limits.last_reset_date < v_date
                            THEN 0 ELSE user_ai_limits.chats_used_today END,
    scans_used_today = CASE WHEN user_ai_limits.last_reset_date < v_date
                            THEN 0 ELSE user_ai_limits.scans_used_today END,
    last_reset_date  = GREATEST(user_ai_limits.last_reset_date, v_date);

  SELECT * INTO v_row FROM public.user_ai_limits WHERE user_id = p_user_id;

  RETURN jsonb_build_object(
    'user_id',           v_row.user_id,
    'plan_type',         v_row.plan_type,
    'daily_chat_limit',  v_row.daily_chat_limit,
    'daily_scan_limit',  v_row.daily_scan_limit,
    'chats_used_today',  v_row.chats_used_today,
    'scans_used_today',  v_row.scans_used_today,
    'chats_remaining',   GREATEST(0, v_row.daily_chat_limit - v_row.chats_used_today),
    'scans_remaining',   GREATEST(0, v_row.daily_scan_limit - v_row.scans_used_today),
    'last_reset_date',   v_row.last_reset_date
  );
END;
$$;

REVOKE ALL ON FUNCTION public.check_and_consume_ai_quota(UUID, TEXT, DATE) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.get_user_ai_limits(UUID, DATE) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.check_and_consume_ai_quota(UUID, TEXT, DATE) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_user_ai_limits(UUID, DATE) TO authenticated;

-- ============================================================================
-- ⚠️  RUN BEFORE PUBLIC LAUNCH (not now)
--
-- public.subscriptions currently lets a user INSERT/UPDATE their own row. That
-- is what makes the debug "mock purchase" work during development, but it also
-- means anyone could mark themselves Pro with a single REST call.
--
-- Once real payments are connected, only the RevenueCat webhook (Supabase edge
-- function using the service-role key, which bypasses RLS) should write here.
-- Then run:
--
--   DROP POLICY IF EXISTS "Users can insert own subscription" ON public.subscriptions;
--   DROP POLICY IF EXISTS "Users can update own subscription" ON public.subscriptions;
--
-- (Users keep SELECT on their own row so the app can read its plan.)
-- ============================================================================

