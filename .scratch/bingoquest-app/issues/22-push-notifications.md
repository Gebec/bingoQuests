# 22: Push notifications (client)

**What to build:** Register the device's Expo push token, request permission, and surface the five notification events (backend ticket 11) in an Alerts tab.

**Blocked by:** 13, 15; backend 11

**Status:** ready-for-agent

## Token registration

- Request notification permission (Expo Notifications) on first launch after sign-in
- Register the Expo push token with the backend on app launch if not already stored, per backend ticket 11's `push_tokens(member_id, expo_push_token)` table — coordinate the exact call shape (RPC vs. direct insert) with whoever implements ticket 11; this ticket owns the client-side trigger point and permission UX
- A user who denies permission is not blocked from using the rest of the app

## Alerts tab

- Lists received notifications — Board published, Game Active, Bingo achieved, 24h warning, new Member joined — in reverse-chronological order
- Tapping a notification deep-links to the relevant screen (e.g. a Bingo notification opens that Game's Board; a new-Member notification opens the Team detail)
- Tab icon shows an unread-count badge

## Acceptance criteria

- [ ] A user who grants permission has their Expo push token registered exactly once per device; relaunching does not duplicate it
- [ ] A user who denies permission can still use the rest of the app normally
- [ ] Each of the five notification types received while the app is foregrounded appears in the Alerts tab
- [ ] Tapping a notification (in-app or from the OS tray) opens the correct Game/Team screen
- [ ] The Alerts tab's unread badge clears when the tab is opened
