-- Photos and albums appear on every device of an account.
-- Additive: one account choice, two owner-only album tables, live signals.

ALTER TABLE public.user_settings
  ADD COLUMN IF NOT EXISTS photo_sync_enabled BOOLEAN NOT NULL DEFAULT FALSE;
COMMENT ON COLUMN public.user_settings.photo_sync_enabled IS
  'Account-wide choice. A device that has not decided follows it; a device that turned sync off stays off.';

-- Row security already limits photo_notes to its owner. Its table grant came only
-- from project defaults that newer Supabase projects no longer set.
GRANT SELECT, INSERT, UPDATE, DELETE ON public.photo_notes TO authenticated;

CREATE TABLE public.library_albums (
  id UUID PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL CHECK (char_length(btrim(name)) BETWEEN 1 AND 500),
  icon TEXT NOT NULL CHECK (char_length(icon) BETWEEN 1 AND 100),
  is_favorite BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL CHECK (updated_at >= created_at),
  deleted_at TIMESTAMPTZ,
  UNIQUE (id, user_id)
);
CREATE INDEX idx_library_albums_user ON public.library_albums (user_id);

CREATE TABLE public.library_album_photo_notes (
  album_id UUID NOT NULL,
  photo_note_id UUID NOT NULL REFERENCES public.photo_notes(id) ON DELETE CASCADE,
  user_id UUID NOT NULL,
  added_at TIMESTAMPTZ NOT NULL,
  removed_at TIMESTAMPTZ CHECK (removed_at >= added_at),
  PRIMARY KEY (album_id, photo_note_id),
  FOREIGN KEY (album_id, user_id) REFERENCES public.library_albums(id, user_id) ON DELETE CASCADE
);
CREATE INDEX idx_library_album_photo_notes_user ON public.library_album_photo_notes (user_id);
CREATE INDEX idx_library_album_photo_notes_note ON public.library_album_photo_notes (photo_note_id);

ALTER TABLE public.library_albums ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.library_album_photo_notes ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.library_albums, public.library_album_photo_notes FROM PUBLIC, anon, authenticated;
-- Removal is a dated row, so no client needs DELETE.
GRANT SELECT, INSERT, UPDATE ON public.library_albums, public.library_album_photo_notes TO authenticated;

CREATE POLICY "Users manage their own albums" ON public.library_albums
  FOR ALL TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);
CREATE POLICY "Users manage photos in their own albums" ON public.library_album_photo_notes
  FOR ALL TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK (
    (SELECT auth.uid()) = user_id
    AND EXISTS (
      SELECT 1 FROM public.photo_notes p
      WHERE p.id = photo_note_id AND p.user_id = (SELECT auth.uid())
    )
  );

-- Rows carry identifiers only; row security limits each signal to its owner.
ALTER PUBLICATION supabase_realtime ADD TABLE
  public.library_change_events, public.library_albums, public.library_album_photo_notes;
