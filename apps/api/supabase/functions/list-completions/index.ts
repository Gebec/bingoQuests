// Implements ticket 08's "List Completions for a Game" and "Get My
// Completions for a Game" reads, upgraded by ticket 09 to resolve each
// Completion's photo_url to a freshly signed read URL rather than the raw
// Storage path (also covers looking up one Completion right after linking
// its photo via set_completion_photo).
// See .scratch/bingoquest-app/issues/08-completions-api.md and
// .scratch/bingoquest-app/issues/09-photo-storage.md for the tickets this
// implements.
//
// Why this is an Edge Function and not a Postgres function, per ADR 0001
// (../../../../../docs/adr/0001-teams-operations-as-postgres-rpc.md):
// signing a Storage URL is an actual call to the Storage service's own
// signing endpoint, not something expressible in SQL - exactly the case
// that ADR reserves supabase/functions/ for ("anything that genuinely
// needs an external call or a non-SQL runtime"). Ticket 08's List/Get
// Completions were plain REST reads against `completions` directly
// (needing no new code at the time) because nothing about them touched
// Storage yet; ticket 09 is what makes a wrapper necessary, specifically to
// resolve photo_url before returning it. Every other read/write in this
// app stays a Postgres function or plain REST; this is the one exception,
// and only because of that external signing call.
//
// The incoming Authorization header is forwarded as-is to the Supabase
// client below, so every call this function makes - the `completions`
// read and each Storage sign call - runs as the caller, not as this
// function. That's deliberate: completions_select_team_member RLS (ticket
// 08) and completion_photos_select_team_member storage RLS (ticket 09) are
// what actually enforce "Team members can read all Completions ... / view
// photos ... ; a user outside the Team cannot" - this function has no
// authorization logic of its own to get wrong or drift out of sync with
// those policies.
import { createClient } from "jsr:@supabase/supabase-js@2";

const SIGNED_URL_TTL_SECONDS = 60 * 60; // "short-lived, ~1 hour" per ticket 09's Read access section.

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return Response.json({ error: "Use POST" }, { status: 405 });
  }

  const authHeader = req.headers.get("Authorization");
  if (!authHeader) {
    return Response.json({ error: "Missing Authorization header" }, { status: 401 });
  }

  let body: { game_id?: unknown; member_id?: unknown; completion_id?: unknown };
  try {
    body = await req.json();
  } catch {
    return Response.json({ error: "Invalid JSON body" }, { status: 400 });
  }

  const { game_id: gameId, member_id: memberId, completion_id: completionId } = body;
  if (typeof gameId !== "string" || gameId.length === 0) {
    return Response.json({ error: "game_id is required" }, { status: 400 });
  }
  if (memberId !== undefined && typeof memberId !== "string") {
    return Response.json({ error: "member_id must be a string" }, { status: 400 });
  }
  if (completionId !== undefined && typeof completionId !== "string") {
    return Response.json({ error: "completion_id must be a string" }, { status: 400 });
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
    { global: { headers: { Authorization: authHeader } } },
  );

  // "List Completions for a Game" with no filter beyond game_id; "Get My
  // Completions for a Game" by also passing member_id; a single Completion
  // by also passing completion_id - one query shape covers all three of
  // ticket 08's read operations.
  let query = supabase
    .from("completions")
    .select("id, game_id, task_id, member_id, completed_at, note, photo_url")
    .eq("game_id", gameId);
  if (memberId) query = query.eq("member_id", memberId);
  if (completionId) query = query.eq("id", completionId);

  const { data: completions, error } = await query;
  if (error) {
    return Response.json({ error: error.message }, { status: 400 });
  }

  const withSignedPhotos = await Promise.all(
    (completions ?? []).map(async (completion) => {
      if (!completion.photo_url) return completion;

      const { data: signed, error: signError } = await supabase.storage
        .from("completion-photos")
        .createSignedUrl(completion.photo_url, SIGNED_URL_TTL_SECONDS);

      // completions_select_team_member RLS already scoped this row to a
      // Completion the caller can see, so a sign failure here means the
      // stored path itself is missing/inconsistent, not an authorization
      // gap - surfaced as a null photo_url for that one row rather than
      // failing the whole list.
      return { ...completion, photo_url: signError ? null : signed.signedUrl };
    }),
  );

  return Response.json(withSignedPhotos);
});
