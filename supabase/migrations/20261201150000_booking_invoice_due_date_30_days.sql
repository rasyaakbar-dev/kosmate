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
      v_first_due_date := CURRENT_DATE + 30;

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
