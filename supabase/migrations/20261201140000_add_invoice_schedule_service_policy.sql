-- This table is managed by the invoice generator and booking trigger.
-- Keep access limited to service_role, matching the table grants.
CREATE POLICY "Service role can manage monthly invoice schedules"
  ON public.monthly_invoice_schedule
  FOR ALL TO service_role
  USING (true)
  WITH CHECK (true);
