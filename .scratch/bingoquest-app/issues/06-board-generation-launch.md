# 06: Board generation + Game launch (Draft → Ready)

**What to build:** A Leader confirms the launch of a fully populated Game. The server shuffles Tasks onto Board positions using the domain logic, assigns (row, col) to every Task, and transitions the Game to `ready` state. Members can then read the Board (subject to the visibility toggle). The Leader can re-request a shuffle before confirming.

**Blocked by:** 05, 03

**Status:** ready-for-agent

## Operations

### Shuffle Board (preview)
- Called by the Leader before confirming launch
- Runs `generateBoardLayout` from the domain logic module to produce a position assignment
- Returns the proposed layout without writing to the database (stateless preview)
- Can be called multiple times; each call returns a new shuffle

### Launch Game (confirm)
- Validates: Game is in `draft` state, all Task slots are filled, caller is the Leader
- Runs `generateBoardLayout` server-side, assigns (row, col) to every `tasks` row in a single transaction
- Transitions `games.state` from `draft` → `ready`
- Returns the full Board with all Task positions

### Read Board
- Returns all Tasks for the Game with their assigned (row, col) positions
- If Game is in `ready` state and `board_visible_before_start` is false, return 403 for non-Leader Members
- If Game is in `active` or `ended` state, always return the Board to all Members

## Acceptance criteria

- [ ] Shuffle preview returns a valid complete position assignment without persisting anything
- [ ] Two consecutive shuffle previews return different layouts (probabilistic — retry if same)
- [ ] Launching a Game with unfilled slots returns a clear error
- [ ] After launch, every Task has a non-null `row` and `col`
- [ ] No two Tasks in the same Game share the same (row, col) after launch
- [ ] Game state is `ready` after a successful launch
- [ ] A Member cannot read the Board of a `ready` Game when `board_visible_before_start` is false
- [ ] A Member can read the Board of a `ready` Game when `board_visible_before_start` is true
- [ ] Launch operation is atomic — partial position assignment cannot occur
