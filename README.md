# JOAT-ReportPro Online Master App

Initial development foundation for the browser-based online platform.

## Technology
- React + Vite (browser interface)
- Supabase Auth (accounts)
- Supabase Postgres (schools, membership, folders, documents, activity)
- Supabase Storage (private files)
- Row Level Security (school isolation and role permissions)

## Important scope
This is Phase 1 foundation, not a production-ready deployment. It includes the project shell, authentication screens, role-aware dashboard shell, and a proposed Supabase SQL schema/RLS policies. It does not yet include a production document editor, complete owner administration workflow, or tested 30-day storage cleanup.

Teachers can open/download documents but cannot upload files. Headteachers can manage folders and upload originals. Teachers can save browser-editor working documents, which are separate from administrator originals and expire after 30 days.

## Setup
1. Create a Supabase project under the JOAT platform owner's account.
2. In Supabase SQL Editor, review and run `supabase/schema.sql`.
3. Create a private Storage bucket named `school-documents`.
4. Copy `.env.example` to `.env` and enter the Supabase project URL and anon/publishable key.
5. Install Node.js LTS.
6. Run:
   ```bash
   npm install
   npm run dev
   ```

## Security notes
- Never put a Supabase service-role key in this browser application.
- The first platform owner account must be provisioned securely. Do not let a public signup form assign itself the `owner` role. Phase 2 will add a secure owner bootstrap/administration process.
- Folder passwords are stored as salted hashes in the database. The SQL uses `crypt()`/`gen_salt()` from pgcrypto.
- Storage policies must be configured for the private bucket; see `supabase/storage-policies.sql`.
- The 30-day cleanup must run server-side (for example with a scheduled Edge Function). A browser timer is not secure or reliable.

## Next development phase
- Secure owner console to approve schools and appoint headteachers.
- School registration and teacher registration by School ID.
- Headteacher folder creation/password changes and original-document upload.
- Teacher folder unlock, browser editing, save working copy, download.
- Scheduled 30-day expiry and physical object deletion.
- Audit log and backup/export procedure.
