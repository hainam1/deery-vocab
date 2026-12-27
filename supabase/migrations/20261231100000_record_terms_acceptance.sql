-- Keep which version of the terms and privacy policy each account agreed to, and when.
CREATE TABLE private.terms_acceptances (
    user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    version text NOT NULL CHECK (version ~ '^\d{4}-\d{2}-\d{2}$'),
    accepted_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, version)
);
REVOKE ALL ON private.terms_acceptances FROM PUBLIC, anon, authenticated;
ALTER TABLE private.terms_acceptances ENABLE ROW LEVEL SECURITY;

CREATE FUNCTION public.has_accepted_terms(p_version text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
    SELECT EXISTS (SELECT FROM private.terms_acceptances
        WHERE user_id = auth.uid() AND version = p_version)
$$;

-- The first time counts: agreeing again keeps the earlier moment.
CREATE FUNCTION public.accept_terms(p_version text) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $$
    INSERT INTO private.terms_acceptances (user_id, version)
    VALUES (auth.uid(), p_version) ON CONFLICT DO NOTHING
$$;

REVOKE ALL ON FUNCTION public.has_accepted_terms(text), public.accept_terms(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.has_accepted_terms(text), public.accept_terms(text) TO authenticated;
