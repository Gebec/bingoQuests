-- Completion photo storage: private bucket + RLS, and the function that
-- links an uploaded photo to its Completion.
-- See .scratch/bingoquest-app/issues/09-photo-storage.md for the ticket this implements.

-- ============================================================================
-- Bucket
-- ============================================================================

-- Private (public = false): per the ticket, read access is via signed URLs,
-- not a public bucket. file_size_limit and allowed_mime_types are enforced
-- by the Storage service itself on every upload (signed-URL or otherwise),
-- which is what satisfies this ticket's "Maximum file size: 10 MB" and
-- "Accept JPEG and PNG only" constraints - no application code needed for
-- either.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('completion-photos', 'completion-photos', false, 10485760, array['image/jpeg', 'image/png'])
on conflict (id) do nothing;

-- ============================================================================
-- Storage RLS
--
-- Objects in this bucket are always named `{member_id}/{completion_id}/photo`
-- (the Upload flow's step 2). storage.foldername(name) returns every segment
-- but the last, i.e. {member_id, completion_id} here - the standard Supabase
-- helper for this, which (unlike reading the generated path_tokens column
-- back out of NEW inside a WITH CHECK) has no ambiguity about whether a
-- generated column is populated yet when the policy evaluates.
-- ============================================================================

-- Upload: the ticket's own bullet is "a Member can upload to their own path
-- ({member_id}/{completion_id}/*)", which this reads as "to a path for one
-- of their own Completions" rather than just a matching first segment - the
-- `exists` clause below is what actually ties the path to a real Completion
-- row this Member owns, directly backing "A Member cannot write to another
-- Member's storage path" even if they can see/guess someone else's
-- completion_id. No separate "request a signed upload URL" backend
-- function exists: the client computes this deterministic path itself
-- (auth.uid() + a completion_id it already has from submit_completion,
-- ticket 08) and calls Storage's own createSignedUploadUrl directly: this
-- RLS policy IS the backend-side validation the ticket describes, enforced
-- by the Storage service on the signed upload itself, the same way every
-- other table in this app relies on RLS rather than custom checks.
create policy completion_photos_insert_own on storage.objects
  for insert to authenticated with check (
    bucket_id = 'completion-photos'
    and (storage.foldername(objects.name))[1] = auth.uid()::text
    and exists (
      select 1 from public.completions c
      where c.id::text = (storage.foldername(objects.name))[2]
        and c.member_id = auth.uid()
    )
  );

-- Read: gated by the Completion's actual Team, via completions -> games,
-- not by the path's own member_id segment - this is what makes "Team
-- members can view photos attached to any Completion in their Game" true
-- for every Member, not just the one who uploaded it, while still
-- excluding "a user outside the Team" (same is_team_member helper, ticket
-- 01, used throughout this app's RLS).
--
-- `objects.name` is qualified deliberately, not just for style: `games` has
-- its own `name` column (the Game's name), and an unqualified `name` here
-- resolves against this subquery's own FROM clause (games.name) before it
-- would ever be considered a correlated reference to the outer
-- storage.objects row - silently, with no ambiguity error, since Postgres
-- only reaches for an outer reference when no inner column matches. Caught
-- by testing this policy end-to-end against a live local Supabase instance
-- (a bare `select * from storage.objects` returned zero rows for every
-- authenticated user, including the Member who owned the object) - the
-- sibling INSERT policy below only joins `completions`, which has no `name`
-- column, so the same mistake there would have had no symptom at all.
create policy completion_photos_select_team_member on storage.objects
  for select to authenticated using (
    bucket_id = 'completion-photos'
    and exists (
      select 1 from public.completions c
      join public.games g on g.id = c.game_id
      where c.id::text = (storage.foldername(objects.name))[2]
        and public.is_team_member(g.team_id, auth.uid())
    )
  );

-- No update/delete policy: "No deletes in v1" per the ticket, and uploads
-- are always a fresh object at a not-yet-used path (one Completion, one
-- photo), so no update path is needed either. RLS defaults to deny, so
-- both are already blocked without an explicit policy.

-- ============================================================================
-- Link an uploaded photo to its Completion
-- ============================================================================

-- SECURITY DEFINER (search_path pinned, matching ticket 04's create_team /
-- join_team_by_invite_code): ticket 01 never added an UPDATE policy for
-- `completions` at all (only INSERT/SELECT), so a SECURITY INVOKER UPDATE
-- here would run as the `authenticated` role against a table with no
-- UPDATE policy - RLS defaults to deny, and an UPDATE that matches no
-- RLS-visible-for-update row just silently affects zero rows, no error.
-- Caught by testing this end-to-end: the function returned a success
-- payload with photo_url set, but the row was unchanged. This isn't a
-- privilege escalation - the ownership check two paragraphs below (mirrors
-- add_task/submit_completion's "select into strict ... exception when
-- no_data_found" + explicit owner check, since completions_select_team_member
-- RLS would otherwise let the caller see a teammate's Completion row here)
-- already fully constrains the write to the caller's own Completion before
-- DEFINER's elevated privilege is ever used; it only lets that
-- already-validated write actually take effect.
--
-- The existence check against storage.objects (a real Postgres table in the
-- `storage` schema, queryable like any other) is what satisfies the
-- ticket's step 5, "Backend validates the file exists at the expected path
-- before writing the URL" - completions.photo_url can only ever be set to a
-- path this function has just confirmed is a real, already-uploaded object,
-- which is what keeps the ticket's "`photo_url` is null until a photo is
-- successfully uploaded (not a broken URL)" true by construction.
--
-- Stores the raw storage path, not a URL, in `photo_url` - the column name
-- predates this ticket (ticket 01) and isn't renamed here (out of scope),
-- but per the ticket's own "Read access" section, the bucket is private and
-- the *actual* signed read URL is minted fresh on every read (short-lived,
-- ~1 hour), so persisting one here would go stale almost immediately.
--
-- Takes only _completion_id, not a path: the expected path is fully
-- deterministic (auth.uid() + _completion_id, same as the Upload flow's own
-- `{member_id}/{completion_id}/photo`) and is computed here, not supplied
-- by the caller. Accepting an arbitrary path parameter would let a caller
-- point their own Completion at any other object in the bucket they can
-- name - including, e.g., a legitimately-uploaded photo belonging to a
-- different Completion entirely - which the "exists in storage.objects"
-- check alone wouldn't catch, since it only confirms *some* object exists,
-- not that it's *this* upload.
create function public.set_completion_photo(_completion_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  _completion public.completions;
  _expected_path text;
begin
  begin
    select * into strict _completion from public.completions where id = _completion_id;
  exception when no_data_found then
    raise exception 'Completion not found: %', _completion_id;
  end;

  if _completion.member_id <> auth.uid() then
    raise exception 'Only the Member who made this Completion can attach a photo to it';
  end if;

  _expected_path := auth.uid()::text || '/' || _completion_id::text || '/photo';

  if not exists (
    select 1 from storage.objects
    where bucket_id = 'completion-photos' and name = _expected_path
  ) then
    raise exception 'No uploaded photo found at % - upload it before calling this', _expected_path;
  end if;

  update public.completions set photo_url = _expected_path where id = _completion_id;

  return jsonb_build_object(
    'id', _completion.id,
    'game_id', _completion.game_id,
    'task_id', _completion.task_id,
    'member_id', _completion.member_id,
    'completed_at', _completion.completed_at,
    'note', _completion.note,
    'photo_url', _expected_path
  );
end;
$$;
