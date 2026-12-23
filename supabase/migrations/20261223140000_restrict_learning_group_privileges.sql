-- Learning groups change only through their RPCs. Their original migration
-- granted SELECT but never removed the hosted default write privileges.
REVOKE ALL ON
    public.learning_groups,
    public.learning_group_members,
    public.learning_group_announcements
FROM PUBLIC, anon, authenticated;
GRANT SELECT ON
    public.learning_groups,
    public.learning_group_members,
    public.learning_group_announcements
TO authenticated;
