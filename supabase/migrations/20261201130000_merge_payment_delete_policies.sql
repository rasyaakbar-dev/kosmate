-- Keep a single DELETE policy for payments. Admins can delete any payment;
-- owners can delete only pending or overdue payments for their rooms.
DROP POLICY IF EXISTS "Authorized users can delete payments"
  ON public.payment;
DROP POLICY IF EXISTS "Owners can delete unpaid payments for their rooms"
  ON public.payment;

CREATE POLICY "Authorized users can delete payments"
  ON public.payment
  FOR DELETE TO authenticated
  USING (
    (SELECT public.is_admin())
    OR (
      status IN ('pending'::public.payment_status, 'overdue'::public.payment_status)
      AND room_id IN (
        SELECT r.room_id
        FROM public.room r
        JOIN public.house h ON h.house_id = r.house_id
        WHERE h.owner_id = (
          SELECT user_id
          FROM public.users
          WHERE auth_id = (SELECT auth.uid())
        )
      )
    )
  );
