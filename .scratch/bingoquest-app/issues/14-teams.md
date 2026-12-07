# 14: Teams — create, invite, join, list

**What to build:** A user can create a Team (becoming its Leader), share its Invite Code / QR code, join a Team by typing a code or scanning a QR code, and see their Teams listed.

**Blocked by:** 13; backend 04

**Status:** ready-for-agent

## Screens / Flows

- **Create Team**: name input → `create_team` RPC → the creator becomes Leader and lands on the new Team's detail screen
- **Team detail (Leader)**: shows the Invite Code as text and as a QR code encoding a deep link (e.g. `bingoquests://join?code=<code>`) for sharing
- **Join by code**: text input for an Invite Code → `join_team_by_invite_code` RPC
- **Join by QR**: camera scanner (`expo-camera` or `expo-barcode-scanner`) decodes the deep link, extracts the code, and calls the same join RPC
- **Teams list**: `list_my_teams` RPC → shows each Team's member count and whether it has an active Game; used by the Home screen (ticket 15) and a "My Teams" entry point

## Acceptance criteria

- [ ] Creating a Team makes the creator its Leader and immediately shows the new Invite Code
- [ ] The Invite Code and its QR code both join the same Team
- [ ] Typing a valid Invite Code joins the Team and it appears in the user's Teams list
- [ ] Typing an invalid/unknown code shows a clear error, not a crash
- [ ] Scanning a Team's QR code joins the Team with no typing required
- [ ] A deep link opened while already signed in routes straight into the join flow, pre-filled with the scanned code
- [ ] The Teams list shows an accurate member count and active-Game status per Team
