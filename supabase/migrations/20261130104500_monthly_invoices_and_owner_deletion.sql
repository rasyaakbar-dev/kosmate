CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA pg_catalog;

CREATE TABLE public.monthly_invoice_schedule (
  booking_id bigint PRIMARY KEY
    REFERENCES public.booking(booking_id) ON DELETE CASCADE,
  next_due_date date NOT NULL,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT timezone('utc'::text, now())
);

ALTER TABLE public.monthly_invoice_schedule ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.monthly_invoice_schedule
  FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.monthly_invoice_schedule TO service_role;

INSERT INTO public.payment (user_id, room_id, amount, due_date, status)
SELECT b.user_id, b.room_id, r.price, CURRENT_DATE + 7, 'pending'
FROM public.booking b
JOIN public.room r ON r.room_id = b.room_id
WHERE b.status = 'approved'
  AND r.price > 0
  AND NOT EXISTS (
    SELECT 1
    FROM public.payment p
    WHERE p.user_id = b.user_id
      AND p.room_id = b.room_id
      AND p.status <> 'cancelled'
  );

INSERT INTO public.monthly_invoice_schedule (
  booking_id,
  next_due_date
)
SELECT
  b.booking_id,
  (
    GREATEST(
      COALESCE(
        MAX(p.due_date) FILTER (WHERE p.status <> 'cancelled'),
        CURRENT_DATE
      ),
      CURRENT_DATE
    ) + INTERVAL '1 month'
  )::date
FROM public.booking b
JOIN public.room r ON r.room_id = b.room_id
LEFT JOIN public.payment p
  ON p.user_id = b.user_id
  AND p.room_id = b.room_id
WHERE b.status = 'approved'
  AND r.price > 0
GROUP BY b.booking_id;

CREATE OR REPLACE FUNCTION public.generate_monthly_invoices()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_schedule record;
  v_due_date date;
  v_generated integer := 0;
  v_inserted integer;
BEGIN
  FOR v_schedule IN
    SELECT
      s.booking_id,
      s.next_due_date,
      b.user_id,
      b.room_id,
      r.price
    FROM public.monthly_invoice_schedule s
    JOIN public.booking b ON b.booking_id = s.booking_id
    JOIN public.room r ON r.room_id = b.room_id
    WHERE s.is_active
      AND b.status = 'approved'
      AND s.next_due_date <= CURRENT_DATE + 7
    ORDER BY s.next_due_date
    FOR UPDATE OF s SKIP LOCKED
  LOOP
    v_due_date := v_schedule.next_due_date;

    WHILE v_due_date <= CURRENT_DATE + 7 LOOP
      IF v_schedule.price > 0 THEN
        INSERT INTO public.payment (user_id, room_id, amount, due_date, status)
        SELECT
          v_schedule.user_id,
          v_schedule.room_id,
          v_schedule.price,
          v_due_date,
          'pending'
        WHERE NOT EXISTS (
          SELECT 1
          FROM public.payment p
          WHERE p.user_id = v_schedule.user_id
            AND p.room_id = v_schedule.room_id
            AND p.due_date = v_due_date
            AND p.status <> 'cancelled'
        );

        GET DIAGNOSTICS v_inserted = ROW_COUNT;
        v_generated := v_generated + v_inserted;
      END IF;

      v_due_date := (v_due_date + INTERVAL '1 month')::date;
    END LOOP;

    UPDATE public.monthly_invoice_schedule
    SET next_due_date = v_due_date
    WHERE booking_id = v_schedule.booking_id;
  END LOOP;

  RETURN v_generated;
END;
$$;

CREATE OR REPLACE FUNCTION public.handle_booking_status_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_price numeric;
  v_first_due_date date;
  v_scheduled_booking_id bigint;
BEGIN
  IF NEW.status = 'approved'::public.booking_status
     AND OLD.status <> 'approved'::public.booking_status THEN
    UPDATE public.room
    SET status = 'occupied'::public.room_status
    WHERE room_id = NEW.room_id;

    SELECT price INTO v_price
    FROM public.room
    WHERE room_id = NEW.room_id;

    IF v_price > 0 THEN
      v_first_due_date := NEW.request_date + 7;

      INSERT INTO public.monthly_invoice_schedule AS existing_schedule (
        booking_id,
        next_due_date,
        is_active
      )
      VALUES (
        NEW.booking_id,
        (v_first_due_date + INTERVAL '1 month')::date,
        true
      )
      ON CONFLICT (booking_id) DO UPDATE
      SET next_due_date = EXCLUDED.next_due_date,
          is_active = true
      WHERE NOT existing_schedule.is_active
      RETURNING booking_id INTO v_scheduled_booking_id;

      IF FOUND THEN
        INSERT INTO public.payment (user_id, room_id, amount, due_date, status)
        VALUES (
          NEW.user_id,
          NEW.room_id,
          v_price,
          v_first_due_date,
          'pending'
        );
      END IF;
    END IF;
  ELSIF NEW.status IN (
      'cancelled'::public.booking_status,
      'rejected'::public.booking_status
    )
    AND OLD.status = 'approved'::public.booking_status THEN
    UPDATE public.room
    SET status = 'available'::public.room_status
    WHERE room_id = NEW.room_id;

    UPDATE public.monthly_invoice_schedule
    SET is_active = false
    WHERE booking_id = NEW.booking_id;
  END IF;

  RETURN NEW;
END;
$$;

UPDATE public.room r
SET status = 'occupied'::public.room_status
WHERE r.status <> 'occupied'::public.room_status
  AND EXISTS (
    SELECT 1
    FROM public.booking b
    WHERE b.room_id = r.room_id
      AND b.status = 'approved'::public.booking_status
  );

REVOKE ALL ON FUNCTION public.generate_monthly_invoices()
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.generate_monthly_invoices() TO service_role;

REVOKE ALL ON FUNCTION public.handle_booking_status_change()
  FROM PUBLIC, anon, authenticated;

DROP POLICY IF EXISTS "Owners can delete payments for their rooms"
  ON public.payment;
CREATE POLICY "Owners can delete unpaid payments for their rooms"
  ON public.payment
  FOR DELETE TO authenticated
  USING (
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
  );

SELECT cron.schedule(
  'generate-monthly-invoices',
  '0 0 * * *',
  'SELECT public.generate_monthly_invoices();'
);
