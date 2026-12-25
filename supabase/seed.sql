-- LOCAL DEVELOPMENT ONLY. Never run against staging or production.
-- Placeholder legal documents so onboarding can be exercised before legal review.
insert into public.legal_documents (document, version, url, is_current) values
  ('terms',                'local-placeholder', 'https://example.com/nearly/terms', true),
  ('privacy',              'local-placeholder', 'https://example.com/nearly/privacy', true),
  ('community_guidelines', 'local-placeholder', 'https://example.com/nearly/guidelines', true)
on conflict do nothing;
