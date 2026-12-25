# TERVEX

TERVEX is a professional discovery and collaboration network for developers, designers, founders and student builders.

## Product scope

- Email/password authentication with Supabase Auth
- Builder profiles and skill/interest tags
- Mutual, consent-based matching
- Project and open-call discovery
- Applications to join projects
- Realtime one-to-one messaging after a mutual match
- Pair Jam invitations
- Block and report controls

## Stack

- Next.js 15 / React 19 / TypeScript
- Supabase Postgres, Auth and Realtime
- Vercel deployment

## Required setup

1. Create a Supabase project.
2. In Supabase SQL Editor, run `supabase/schema.sql`.
3. Copy `.env.example` to `.env.local`.
4. Add the Supabase project URL and publishable/anon key.
5. In Supabase Authentication settings, configure the site URL and redirect URLs for localhost and the deployed Vercel domain.
6. Enable email/password authentication. For a closed beta, email confirmation is recommended; for a fast internal test, you may temporarily disable confirmation in Supabase Auth settings.
7. Run `npm install`, then `npm run dev`.

## Deployment

This folder is configured as an independent Next.js app. In Vercel, use `tervex-app` as the Root Directory and add the two environment variables above for Preview and Production.

## Security notes

- Never put a Supabase service-role key in a browser environment variable.
- The SQL schema enables Row Level Security on all user data tables.
- Mutual matching is created by a database trigger only after both people like one another.
- Messages can only be read by members of the corresponding conversation.
- GitHub profile links are self-declared in this MVP; they are not represented as verified skill credentials.
- TERVEX is designed for professional collaboration, not romantic dating. Users must be at least 18 to register in this initial release.
