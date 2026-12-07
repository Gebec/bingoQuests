# 19: Task completion flow

**What to build:** The Completion sheet (mark a Cell complete with an optional photo/note/backdated date) and the read-only Completion-details view, including the Bingo celebration moment.

**Blocked by:** 18; backend 08, 09

**Status:** ready-for-agent

## Completion sheet (incomplete Cell)

- "Mark as Complete" primary action
- Completion date, defaulting to now, editable to a past date/time
- Optional photo: camera or library (`expo-image-picker`)
- Optional text note
- Save works with neither photo nor note provided
- Save flow: call `submit_completion(_game_id, _task_id, _completed_at, _note, _photo_url)` first; if a photo was picked, the upload path needs the resulting `completion_id` (per backend ticket 09, objects live at `{member_id}/{completion_id}/photo`), so: submit → request a signed upload URL via Storage's `createSignedUploadUrl` at that path → upload the image → call `set_completion_photo(_completion_id)` to link it
- `submit_completion`'s response reports newly-scored Bingo lines. Diff against the Board's prior highlighted lines (ticket 18): any new lines trigger a celebration animation and "+3"/"+5" badges on the newly-completed line's Cells
- Prevent re-opening this sheet for an already-completed Cell, and prevent submission on a non-`active` Game, in the UI itself — don't rely on the backend's rejection alone

## Completion details sheet (completed Cell)

- Read-only: shows the saved photo (fetched as a signed URL via the `list-completions` Edge Function — never the raw Storage path), note, and completion date

## Acceptance criteria

- [ ] A Cell can be marked complete with no photo and no note
- [ ] A Cell can be marked complete with a photo (camera or library) and/or a note
- [ ] A backdated completion date is saved as entered
- [ ] Completing the last Cell of a Bingo line triggers the celebration animation and badge display exactly once, for that line
- [ ] Completing a Cell that completes no line shows no celebration
- [ ] Tapping a completed Cell shows its saved photo (via a working signed URL, never a broken image or raw path), note, and date
- [ ] The UI itself prevents completing an already-completed Cell
- [ ] The UI itself prevents completing a Cell on a non-`active` Game
