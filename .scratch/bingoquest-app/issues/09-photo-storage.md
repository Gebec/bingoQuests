# 09: Completion photo storage

**What to build:** A Member can attach a photo to a Completion. The client uploads the photo directly to Supabase Storage using a signed URL, then updates the Completion record with the resulting public URL. Photos are readable by all Team members.

**Blocked by:** 08

**Status:** ready-for-agent

## Implementation

### Storage bucket
- Create a Supabase Storage bucket named `completion-photos`
- Set it to **private** (not public) — access via signed URLs
- RLS on the bucket:
  - A Member can upload to their own path (`{member_id}/{completion_id}/*`)
  - Any member of the same Team as the Completion can read
  - No deletes in v1

### Upload flow
1. Client requests a signed upload URL from the backend, passing game id + completion id
2. Backend validates the caller owns the Completion, returns a signed URL for `{member_id}/{completion_id}/photo`
3. Client PUTs the image directly to Supabase Storage using the signed URL
4. Client calls an update endpoint to set `completions.photo_url` to the permanent URL
5. Backend validates the file exists at the expected path before writing the URL

### Photo constraints
- Accept JPEG and PNG only
- Maximum file size: 10 MB (enforced on the signed URL generation side)

### Read access
- Photos are served via Supabase Storage signed read URLs (short-lived, ~1 hour)
- The Completions API (ticket 08) returns a freshly signed read URL rather than the raw storage path

## Acceptance criteria

- [ ] A Member can upload a photo and it appears on their Completion record
- [ ] A Member cannot write to another Member's storage path
- [ ] Team members can view photos attached to any Completion in their Game
- [ ] A user outside the Team cannot access photos (storage RLS check)
- [ ] Uploading a file larger than 10 MB is rejected
- [ ] `completions.photo_url` is null until a photo is successfully uploaded (not a broken URL)
