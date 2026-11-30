CREATE UNIQUE INDEX IF NOT EXISTS idx_room_house_room_number_unique
  ON public.room (house_id, lower(btrim(room_number)));
