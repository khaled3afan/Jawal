-- Split combined public/owner policies so anonymous reads do not evaluate
-- predicates against private ownership columns.
DROP POLICY IF EXISTS "shops read" ON public.shops;
CREATE POLICY "shops public read" ON public.shops
  FOR SELECT TO anon
  USING (
    status = 'active'::public.shop_status
    AND NOT is_demo
    AND private.shop_has_active_subscription(root_shop_id)
  );
CREATE POLICY "shops owner and admin read" ON public.shops
  FOR SELECT TO authenticated
  USING (
    (
      status = 'active'::public.shop_status
      AND NOT is_demo
      AND private.shop_has_active_subscription(root_shop_id)
    )
    OR owner_id = (SELECT auth.uid())
    OR private.is_admin()
  );

DROP POLICY IF EXISTS "offers read" ON public.shop_products;
CREATE POLICY "offers public read" ON public.shop_products
  FOR SELECT TO anon
  USING (
    is_active
    AND EXISTS (
      SELECT 1
      FROM public.shops s
      WHERE s.id = shop_products.shop_id
        AND s.status = 'active'::public.shop_status
        AND NOT s.is_demo
        AND private.shop_has_active_subscription(s.root_shop_id)
    )
  );
CREATE POLICY "offers owner and admin read" ON public.shop_products
  FOR SELECT TO authenticated
  USING (
    (
      is_active
      AND EXISTS (
        SELECT 1
        FROM public.shops s
        WHERE s.id = shop_products.shop_id
          AND s.status = 'active'::public.shop_status
          AND NOT s.is_demo
          AND private.shop_has_active_subscription(s.root_shop_id)
      )
    )
    OR EXISTS (
      SELECT 1
      FROM public.shops s
      WHERE s.id = shop_products.shop_id
        AND (s.owner_id = (SELECT auth.uid()) OR private.is_admin())
    )
  );
