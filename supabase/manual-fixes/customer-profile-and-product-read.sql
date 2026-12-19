-- Manual production patch for RAHIMZAI GLOBAL SHOPPING.
-- Review this file before applying it in the Supabase SQL Editor.
-- RLS was verified enabled on both tables before preparing this patch.

-- The store_products table already has a public SELECT RLS policy.
-- This missing table-level grant caused PostgREST 42501 permission errors.
GRANT SELECT ON TABLE public.store_products TO anon, authenticated;

-- Allow signed-in customers to create their own profile row if the signup
-- trigger did not create it. Existing SELECT/UPDATE policies remain in force.
GRANT SELECT, INSERT, UPDATE ON TABLE public.customer_profiles TO authenticated;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'customer_profiles'
      AND policyname = 'Customers can insert own profile'
  ) THEN
    CREATE POLICY "Customers can insert own profile"
      ON public.customer_profiles
      FOR INSERT
      TO authenticated
      WITH CHECK ((SELECT auth.uid()) = user_id);
  END IF;
END
$$;

-- Do not grant anon access to customer_profiles.
