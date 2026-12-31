# Luak Explorer

Flutter app for sharing and discovering travel information in Payakumbuh and
Lima Puluh Kota, backed by Supabase.

## Supabase setup

1. Create a Supabase project.
2. Open **SQL Editor** and run [`supabase/schema.sql`](./supabase/schema.sql),
   then run [`supabase/role_workflows.sql`](./supabase/role_workflows.sql) and
   [`supabase/fix_is_admin_permissions.sql`](./supabase/fix_is_admin_permissions.sql).
   The workflow migration adds reports, curator applications, notifications,
   admin statistics, verification notes, and their role-based policies.
   For an existing project, also run
   [`supabase/spot_media_carousel.sql`](./supabase/spot_media_carousel.sql) to
   add media ordering and enforce the 10-file limit. This migration is already
   included in `schema.sql` for new projects.
   Run [`supabase/separate_spot_ratings.sql`](./supabase/separate_spot_ratings.sql)
   for existing projects to move tip scores into standalone spot ratings and
   remove the old rating column from tips. New projects get this from
   `schema.sql`.
   If guest browsing reports a permission error for `users`, run
   [`supabase/fix_anon_profile_read.sql`](./supabase/fix_anon_profile_read.sql)
   to grant access to the safe public profile view without exposing emails.
3. Project URL and publishable key are configured as client defaults in
   `lib/main.dart`. Run the app:

   ```powershell
   flutter run
   ```

   To override them, pass `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` through
   `--dart-define`. The publishable key is intended for client apps and does
   not bypass RLS. Never put a `service_role` key in a Flutter app.
4. Public browsing is available without an account. Register or sign in to
   like, comment, save, share, or contribute stories and spot suggestions. A
   database profile is created automatically when an account is registered.

The app reads only verified spots. New spot suggestions are saved with
verification status **Menunggu** and do not appear in public browsing until an
administrator verifies them in Supabase. Categories and kecamatan are seeded
by the SQL file.

`Users.password` is intentionally not stored in the public profile table.
Supabase Auth owns password storage and verification; the `users.id` field
references `auth.users.id`.

Spot media are uploaded to the Supabase Storage bucket `media-spot` and their
public URLs are stored in `media_spot.url_media`. Create that public bucket and
configure authenticated upload policies in Supabase Storage before contributors
submit photos or videos; keep anonymous uploads disabled.
On the web, choose media through the browser's file/gallery picker. Live camera
capture requires camera permission and a secure page (HTTPS or localhost).
On Android, gallery selection explicitly uses the Android Photo Picker rather
than the legacy file chooser, and camera capture opens the device's camera app.
On iOS, gallery selection and camera capture use the native media picker and
camera app.

## Implemented data flows

- Supabase Auth sign-up/sign-in and profile creation.
- Read verified spots, active stories, categories, and kecamatan.
- Browse public content without signing in; authentication is required for
  personal interactions and contributions.
- Submit a spot for verification.
- Attach up to 10 photos and/or videos to each spot suggestion; videos use the
  `media_spot` table alongside photos and are shown in the feed carousel.
- Persist bookmarks and log activity atomically.
- Read and submit tips, and vote tips as helpful.
- Create public/private collections and add spots to collections through the
  repository.
- Admin dashboard statistics, spot verification, report handling, and curator
  application review.
- User notifications and curator applications backed by Supabase.
