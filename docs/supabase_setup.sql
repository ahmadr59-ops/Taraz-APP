-- راه‌اندازی همگام‌سازی ابری رایگان و رمزنگاری‌شده در Supabase (Free Tier)
-- این اسکریپت را یک‌بار در SQL Editor پروژه Supabase خود اجرا کنید.

CREATE TABLE IF NOT EXISTS public.user_backups (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  payload JSONB NOT NULL,
  previous_payload JSONB,
  tx_count INTEGER NOT NULL DEFAULT 0,
  updated_at_ms BIGINT NOT NULL
);

ALTER TABLE public.user_backups ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can manage only their own backups" ON public.user_backups;
CREATE POLICY "Users can manage only their own backups"
  ON public.user_backups
  FOR ALL
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- تابع حذف کامل حساب کاربری و تمام داده‌های ابری (منطبق با قوانین حریم خصوصی Google Play)
CREATE OR REPLACE FUNCTION public.delete_own_account()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
BEGIN
  DELETE FROM public.user_backups WHERE user_id = auth.uid();
  DELETE FROM auth.users WHERE id = auth.uid();
END;
$$;

REVOKE ALL ON FUNCTION public.delete_own_account() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.delete_own_account() TO authenticated;
