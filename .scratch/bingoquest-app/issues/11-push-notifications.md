# 11: Push notifications

**What to build:** Members receive push notifications for five key events. Expo push tokens are stored per user. Notifications are sent from Supabase Edge Functions triggered by database changes (Postgres triggers → Edge Function webhooks) and the pg_cron job.

**Blocked by:** 07, 08, 04

**Status:** ready-for-agent

## Token registration

- Client registers its Expo push token with the backend on app launch (if not already stored)
- Stored in `push_tokens(member_id, expo_push_token)`; unique constraint prevents duplicates
- A Member may have tokens from multiple devices

## Five notification events

| Event | Trigger mechanism | Recipients |
|---|---|---|
| Board published (Game → `ready`) | Postgres trigger on `games.state` update to `ready` | All Team Members except Leader |
| Game goes Active (`ready` → `active`) | pg_cron job (ticket 07) calls Edge Function after state update | All Team Members |
| Any Member achieves a Bingo | Postgres trigger on `completions` insert, calls Edge Function if new bingos detected | All Team Members except the completing Member |
| 24 hours before Game ends | pg_cron job runs hourly, finds Games ending in 23–25 hours not yet notified | All Team Members |
| New Member joins Team | Postgres trigger on `team_memberships` insert | All existing Team Members |

## Implementation

- Notifications are sent via the **Expo Push API** (`https://exp.host/--/api/v2/push/send`) from a Supabase Edge Function
- Each Edge Function receives a payload identifying the event and affected game/team, queries the relevant push tokens, and batches the Expo API call (max 100 tokens per request)
- Add a `notified_24h` boolean column to `games` to prevent duplicate 24h reminders

## Notification copy

- Board published: `"🗺️ The board for [Game Name] is ready — take a peek!"`
- Game Active: `"🎯 [Game Name] has started — good luck!"`
- Bingo achieved: `"🏆 [Member Name] just scored a BINGO in [Game Name]!"`
- 24h warning: `"⏰ 24 hours left in [Game Name] — make your move!"`
- New member: `"👋 [Member Name] joined [Team Name]!"`

## Acceptance criteria

- [ ] Expo push token is stored on first app launch and not duplicated on subsequent launches
- [ ] A Member with tokens on two devices receives notifications on both
- [ ] Board published notification reaches all Members within 30 seconds of the Leader launching
- [ ] Game Active notification is sent within 5 minutes of the start date (matches pg_cron cadence)
- [ ] Bingo notification is not sent to the Member who scored the Bingo
- [ ] 24h reminder is sent exactly once per Game per Member (not on every cron tick)
- [ ] New member notification reaches existing Members within 30 seconds of joining
- [ ] Edge Functions handle Expo API errors gracefully (log and continue; do not crash)
- [ ] Members with no registered push token are silently skipped (no error)
