CREATE OR REPLACE FUNCTION public.guard_booking_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public, pg_temp
AS $$
DECLARE
  current_profile public.users%ROWTYPE;
  first_payment_status public.payment_status;
  current_month_payment_status public.payment_status;
  policy_date date := (now() AT TIME ZONE 'UTC')::date;
  days_since_start integer;
  days_remaining_in_month integer;
BEGIN
  IF auth.uid() IS NULL OR public.is_admin() THEN
    RETURN NEW;
  END IF;

  SELECT * INTO current_profile
  FROM public.users
  WHERE auth_id = auth.uid();

  IF current_profile.role = 'tenant'
     AND OLD.user_id = current_profile.user_id THEN
    IF (to_jsonb(NEW) - 'status') IS DISTINCT FROM
       (to_jsonb(OLD) - 'status')
       OR NEW.status <> 'cancelled'::public.booking_status THEN
      RAISE EXCEPTION 'Tenants may only cancel their own bookings';
    END IF;

    IF OLD.status = 'approved'::public.booking_status THEN
      days_since_start := policy_date - OLD.request_date;
      days_remaining_in_month :=
        (date_trunc('month', policy_date::timestamp) +
         INTERVAL '1 month - 1 day')::date - policy_date;

      IF days_since_start < 30 THEN
        SELECT p.status INTO first_payment_status
        FROM public.payment p
        WHERE p.user_id = OLD.user_id
          AND p.room_id = OLD.room_id
          AND p.due_date >= OLD.request_date
          AND p.status <> 'cancelled'::public.payment_status
        ORDER BY p.due_date ASC
        LIMIT 1;

        IF first_payment_status IS DISTINCT FROM
           'paid'::public.payment_status THEN
          RAISE EXCEPTION
            'The first-month payment must be settled before cancelling';
        END IF;
      ELSIF days_remaining_in_month BETWEEN 7 AND 14 THEN
        SELECT p.status INTO current_month_payment_status
        FROM public.payment p
        WHERE p.user_id = OLD.user_id
          AND p.room_id = OLD.room_id
          AND p.due_date >= date_trunc('month', policy_date::timestamp)::date
          AND p.due_date <
            (date_trunc('month', policy_date::timestamp) +
             INTERVAL '1 month')::date
          AND p.status <> 'cancelled'::public.payment_status
        ORDER BY p.due_date DESC
        LIMIT 1;

        IF current_month_payment_status IS DISTINCT FROM
           'paid'::public.payment_status THEN
          RAISE EXCEPTION
            'The current-month payment must be settled during the month-end restriction period';
        END IF;
      END IF;
    END IF;
  ELSIF current_profile.role = 'owner'
        AND EXISTS (
          SELECT 1
          FROM public.room r
          JOIN public.house h ON h.house_id = r.house_id
          WHERE r.room_id = OLD.room_id
            AND h.owner_id = current_profile.user_id
        ) THEN
    IF (to_jsonb(NEW) - 'status') IS DISTINCT FROM
       (to_jsonb(OLD) - 'status')
       OR NEW.status NOT IN (
         'approved'::public.booking_status,
         'rejected'::public.booking_status,
         'cancelled'::public.booking_status
       ) THEN
      RAISE EXCEPTION 'Owners may only update booking status';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;
