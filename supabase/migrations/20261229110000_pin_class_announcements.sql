-- Keep existing pin choices and let teachers unpin new announcements.
ALTER TABLE public.learning_group_announcements
    ALTER COLUMN is_pinned SET DEFAULT true;
