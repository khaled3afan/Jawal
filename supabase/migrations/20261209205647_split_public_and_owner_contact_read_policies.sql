-- The public directory reads phone/WhatsApp from shop_contacts. Split its
-- combined policy too, so anonymous access never evaluates shops.owner_id.
DROP POLICY IF EXISTS "contacts read" ON public.shop_contacts;
CREATE POLICY "contacts public read" ON public.shop_contacts
  FOR SELECT TO anon
  USING (
    EXISTS (
      SELECT 1
      FROM public.shops s
      WHERE s.id = shop_contacts.shop_id
        AND s.status = 'active'::public.shop_status
        AND NOT s.is_demo
        AND private.shop_has_active_subscription(s.root_shop_id)
    )
  );
CREATE POLICY "contacts owner and admin read" ON public.shop_contacts
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.shops s
      WHERE s.id = shop_contacts.shop_id
        AND (
          (
            s.status = 'active'::public.shop_status
            AND NOT s.is_demo
            AND private.shop_has_active_subscription(s.root_shop_id)
          )
          OR s.owner_id = (SELECT auth.uid())
          OR private.is_admin()
        )
    )
  );
