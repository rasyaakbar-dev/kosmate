UPDATE public.room r
SET status = 'occupied'::public.room_status
WHERE r.status <> 'occupied'::public.room_status
  AND EXISTS (
    SELECT 1
    FROM public.booking b
    WHERE b.room_id = r.room_id
      AND b.status = 'approved'::public.booking_status
  );
