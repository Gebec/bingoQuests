# 17: Shuffle preview + launch (Leader)

**What to build:** A Leader previews a shuffled Board layout, can re-shuffle, and confirms launch (Draft → Ready).

**Blocked by:** 16; backend 06

**Status:** ready-for-agent

## Flow

- **Preview screen**: calls `shuffle_board_preview`, renders the proposed layout as a read-only grid
- **"Shuffle again"**: re-calls `shuffle_board_preview` for a new layout — this is a pure read, nothing persists between calls, so only the most recent response is ever shown
- **"Confirm launch"**: calls `launch_game`, which atomically assigns every Task's position and flips the Game to `ready`; on success, navigate to a confirmation screen and back to the Team's Game list
- Launch triggers the "Board published" push notification (ticket 22 / backend ticket 11) — no additional client action needed here beyond the `launch_game` call itself

## Acceptance criteria

- [ ] The preview shows a different layout each time "Shuffle again" is tapped
- [ ] Nothing is written to the Tasks table until "Confirm launch" is tapped
- [ ] After launch, the Game's state is `ready` and every Task has a fixed, non-null position
- [ ] Launch is unreachable (disabled/hidden) until all slots are filled, consistent with ticket 16's gating
- [ ] A second launch attempt on an already-launched Game surfaces the backend's error clearly, not a crash
