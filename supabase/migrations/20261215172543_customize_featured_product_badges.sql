ALTER TABLE public.homepage_product_highlights
  ADD COLUMN IF NOT EXISTS featured_badge text NOT NULL DEFAULT 'رائج';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conrelid = 'public.homepage_product_highlights'::regclass
      AND conname = 'homepage_product_highlights_featured_badge_length_check'
  ) THEN
    ALTER TABLE public.homepage_product_highlights
      ADD CONSTRAINT homepage_product_highlights_featured_badge_length_check
      CHECK (char_length(featured_badge) <= 40);
  END IF;
END
$$;
