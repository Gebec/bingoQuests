Status: ready-for-agent

# BingoQuests — Full App Spec

## Problem Statement

Teams of friends, colleagues, or hobbyists want a fun, competitive way to motivate each other to complete real-world challenges — sports activities, travel experiences, book reading, creative tasks, and more. Existing tools are either passive (shared to-do lists) or disconnected (group chats). There is no dedicated experience that combines structured challenge design, individual progress tracking, live competition, and a satisfying reward loop — all in a single mobile app.

## Solution

BingoQuests is a React Native mobile app where a Leader creates a Team, sets up a Game with a bingo-style Board of real-world Tasks, and Members compete to complete as many Tasks as possible before the end date. The Board is the same for all Members, but each Member's Completions are tracked independently. Points are awarded for completing individual Cells and bonus Points for completing full rows, columns, or diagonals (Bingos) or the entire Board (Blackout). A live Leaderboard ranks Members by Points throughout the Game. The Member with the most Points when the Game ends wins.

## User Stories

### Authentication

1. As a new user, I want to sign up with my Google account, so that I can join quickly without creating a new password.
2. As a new user, I want to sign up with my Apple ID, so that I can use Face ID and keep my email private.
3. As a new user, I want to sign up with an email and password, so that I can use the app without a Google or Apple account.
4. As a returning user, I want to log in with the same method I signed up with, so that I can access my Teams and Games.
5. As a user, I want my session to persist across app launches, so that I don't have to log in every time.

### Teams

6. As a user, I want to create a new Team with a name, so that I can invite others to play with me.
7. As a Team creator, I want to automatically become the Leader of my Team, so that I can manage its Games.
8. As a Leader, I want to see a unique Invite Code for my Team, so that I can share it with people I want to invite.
9. As a Leader, I want to see a QR code for my Team, so that I can let people scan and join instantly in person.
10. As a user, I want to join a Team by typing an Invite Code, so that I can start playing with my group.
11. As a user, I want to join a Team by scanning a QR code, so that I can join without typing anything.
12. As a Member, I want to see all Teams I belong to on my Home screen, so that I can quickly navigate between them.
13. As a Member, I want to see the number of adventurers (Members) in each Team, so that I know the size of my group.
14. As a Member, I want to see whether a Team has an active Game, so that I know where the competition is happening right now.

### Game Creation (Leader)

15. As a Leader, I want to create a new Game for my Team, so that we can start a new round of BingoQuests.
16. As a Leader, I want to give the Game a name, so that Members know what theme or season it represents.
17. As a Leader, I want to choose a Board Size (3×3, 4×4, or 5×5) for the Game, so that I can calibrate the challenge to our group's ambition and time.
18. As a Leader, I want to set a start date for the Game, so that Members know when Completions will open.
19. As a Leader, I want to set an end date for the Game, so that the competition has a clear finish line.
20. As a Leader, I want to toggle whether the Board is visible to Members before the Game starts, so that I can choose between building anticipation or giving Members time to plan.
21. As a Leader, I want to add Tasks one by one to the Game, so that I can describe each real-world challenge clearly.
22. As a Leader, I want to browse a library of predefined Tasks, so that I can quickly populate the Board without writing everything from scratch.
23. As a Leader, I want to edit Task's text, so that I can tailor it to my team's context.
24. As a Leader, I want to see how many Tasks I still need to add to fill the Board, so that I know when I'm ready to launch.
25. As a Leader, I want the app to prevent me from launching the Game until all Task slots are filled, so that no empty Cells appear on the Board.
26. As a Leader, I want to delete a Task I've added, so that I can correct mistakes before launching.
27. As a Leader, I want the system to randomly shuffle Tasks onto the Board when I launch the Game, so that the layout feels fair and unpredictable.
28. As a Leader, I want to preview the shuffled Board before confirming the launch, so that I can see how it looks.
29. As a Leader, I want to re-shuffle the Board from the preview screen, so that I can try a different layout.
30. As a Leader, I want to confirm and launch the Game, so that Members are notified and the Game enters the Ready state.

### Game Board (Member)

31. As a Member, I want to see the Board for an active Game, so that I can pick my next Task to complete.
32. As a Member, I want to see which of my Cells are completed (amber) and which are incomplete (dark), so that I can track my own progress at a glance.
33. As a Member, I want to see my current rank and Points in the Game header, so that I know where I stand without opening the Leaderboard.
34. As a Member, I want to see how many days are left in the Game, so that I can manage my pace.
35. As a Member, I want to see how many Cells I've completed and how many Bingos I've scored, so that I have a quick progress summary.
36. As a Member, I want to tap any incomplete Cell to open the Completion sheet, so that I can record finishing a Task.
37. As a Member, I want to tap a completed Cell to see my Completion details (photo, note, date), so that I can revisit memories I captured.
38. As a Member, I want completed Bingo lines to be visually highlighted on the Board, so that I can see which lines I've finished.
39. As a Member, I want to see the Board in read-only mode before the Game starts (if the Leader made it visible), so that I can plan which Tasks to tackle first.

### Task Completion

40. As a Member, I want to tap "Mark as Complete" to self-report finishing a Task, so that my Completion is recorded immediately.
41. As a Member, I want to set a date when the task was completed, so that I finish tasks that I completed earlier (eq. when offline).
42. As a Member, I want to optionally take a photo with my camera when completing a Task, so that I can capture the moment.
43. As a Member, I want to optionally choose a photo from my library when completing a Task, so that I can use a photo I already took.
44. As a Member, I want to optionally add a text note when completing a Task, so that I can share context or a short story with my team.
45. As a Member, I want the Completion to be saved without requiring a photo or note, so that self-reporting is fast and frictionless.
46. As a Member, I want to see my photo and note after completing a Cell, so that I can confirm my Completion was recorded.

### Scoring & Bingos

46. As a Member, I want to earn 1 Point for each Cell I complete, so that consistent effort is always rewarded.
47. As a Member, I want to earn a 3-Point bonus when I complete a full row, column, or diagonal on the Board, so that strategic play is rewarded.
48. As a Member, I want to earn a 5-Point bonus when I complete every Cell on the Board (Blackout), so that going all-in has a meaningful payoff.
49. As a Member, I want to be notified immediately when I score a Bingo, so that the achievement feels satisfying in the moment.
50. As a Member, I want to see a celebration animation when I score a Bingo, so that the milestone feels rewarding.
51. As a Member, I want "+2" or "+3" badges on completed cells that contributed to a Bingo, so that I can see which lines earned me bonuses.

### Leaderboard

52. As a Member, I want to see a ranked list of all Members in the current Game by Points, so that I know where I stand relative to my team.
53. As a Member, I want to see a progress bar under each Member on the Leaderboard, so that I can gauge how many Bingos they've achieved.
54. As a Member, I want my own row highlighted on the Leaderboard, so that I can find myself instantly.
55. As a Member, I want to see a podium view for the top 3 Members, so that the competition feels exciting.
56. As a Member, I want to toggle between "This Game" and "All Time" on the Leaderboard, so that I can see both current standings and historical dominance.
57. As a Member, I want to access the Leaderboard directly from the Board screen, so that I don't have to navigate away to check standings.

### Notifications

58. As a Member, I want a push notification when a Game I'm in goes Active (start date arrives), so that I know it's time to start completing Tasks.
59. As a Member, I want a push notification when any Member on my Team achieves a Bingo, so that I stay engaged and competitive.
60. As a Member, I want a push notification 24 hours before a Game ends, so that I have time to make a final push.
61. As a Member, I want a push notification when the Leader publishes the Board, so that I can preview Tasks before the Game starts.
62. As a Member, I want a push notification when a new Member joins my Team, so that I know the group is growing.

### Game End

63. As a Member, I want to see the Game marked as Ended when the end date passes, so that I know the competition is over.
64. As a Member, I want to see a winner announcement screen when a Game ends, so that the victory feels celebratory.
65. As a Member, I want to see the final Leaderboard after a Game ends, so that all Members can see the conclusive results.
66. As a Leader, I want to start a new Game for the Team after one ends, so that we can run the next round without creating a new Team.

### Home & Navigation

67. As a Member, I want to see all my active Games in a card carousel on the Home screen, so that I can jump straight into play.
68. As a Member, I want each active Game card to show my current rank, points, and days remaining, so that the Home screen gives me a competitive pulse check.
69. As a Member, I want a bottom tab bar with Home, My Games, Alerts, and Profile, so that I can navigate the app quickly.
70. As a Member, I want a Profile screen showing my name and account details, so that I can manage my identity.

## Implementation Decisions

### Platform

- React Native (cross-platform iOS and Android).
- Expo is recommended for faster bootstrapping and OTA updates.

### Authentication

- Google Sign-In and Apple Sign-In as primary methods; Apple Sign-In is required by the App Store when any social login is offered.
- Email + password as fallback.
- No guest/anonymous mode — Leaderboard requires a persistent identity.

### Backend

- A real-time capable backend is required for live Leaderboard updates and push notifications.
- Supabase (Postgres + Realtime + Storage + Auth) is the recommended choice: it covers auth, database, file storage (Completion photos), and real-time subscriptions in one service.
- Alternatively Firebase (Firestore + Storage + Auth + Cloud Messaging) is a valid substitute.

### Data model (logical, not schema)

- `User` — id, display name, avatar
- `Team` — id, name, invite code, leader id, created at
- `TeamMembership` — team id, user id, joined at
- `Game` — id, team id, name, board size, start date, end date, board visibility toggle, state (Draft | Ready | Active | Ended)
- `Task` — id, game id, text, board position (row, col) — position is null until Leader launches
- `Completion` — id, game id, task id, member id, completed at, optional photo URL, optional note text

### Game State Machine

States and transitions:

- `Draft` → `Ready` (Leader submits all Tasks and confirms launch)
- `Ready` → `Active` (start date arrives — triggered by a scheduled job or client-side check on app open)
- `Active` → `Ended` (end date passes — same mechanism)

Completions can only be created while a Game is `Active`.

### Board Generation

Tasks are randomly shuffled into Cell positions when the Leader confirms launch. The shuffle is server-side to ensure all Members see the same Board. Positions are stored as (row, col) on each Task record.

### Game Domain Logic (pure functions — the primary test seam)

These functions contain no I/O and are the single most important module to test:

- `generateBoardLayout(taskCount: number, boardSize: BoardSize): Position[]` — returns a shuffled array of (row, col) positions
- `detectBingos(completedPositions: Position[], boardSize: BoardSize): BingoLine[]` — returns all completed lines (rows, columns, diagonals); a BingoLine is a list of Positions
- `calculateScore(completedCellCount: number, bingoLines: BingoLine[], boardSize: BoardSize): number` — applies the scoring rules: +1/cell, +3/line, +5 if blackout
- `getGameState(game: { startDate: Date; endDate: Date }, now: Date): GameState` — returns `Draft | Ready | Active | Ended`

### Scoring Rules

- Complete a Cell: +1 Point
- Complete a row, column, or diagonal (Bingo): +3 bonus Points
- Complete every Cell (Blackout): +5 bonus Points (awarded once, on top of all line bonuses)

### Completion

Self-report is required (tap "Mark as Complete"). Photo and text note are optional. No approval or peer voting. One Completion per Member per Cell.

### Team Joining

Invite Code (short alphanumeric, e.g. `BQST-4X7K`) and QR code (encodes a deep link that opens the join flow). Both point to the same Team. No approval step.

### Push Notifications

Delivered via Expo Notifications (wraps APNs and FCM). Five trigger events: game starts, any Member achieves a Bingo, 24h before end, board published, new Member joins Team.

### Photo Storage

Completion photos are uploaded to cloud object storage (Supabase Storage or Firebase Storage) and referenced by URL on the Completion record. Photos are scoped per Completion.

## Testing Decisions

**What makes a good test:**
Test external behavior, not implementation. A good test calls a pure function with known inputs and asserts on the output — it does not inspect internal state, call order, or intermediate variables. Tests should read like specifications: given this board state, these completions produce this score.

**Primary test module: Game Domain Logic**

All four pure functions in the Game Domain Logic module should be fully tested:

- `detectBingos` — test all line types (rows, columns, both diagonals) for each board size (3×3, 4×4, 5×5); test partial lines that don't yet qualify; test that already-detected bingos in a previous state are still returned.
- `calculateScore` — test cell-only score with no bingos; test cell + single bingo; test cell + multiple bingos; test blackout (all cells complete, all lines complete, blackout bonus applied once).
- `generateBoardLayout` — test that the returned positions cover the full grid exactly once (no duplicates, no missing positions); test each board size.
- `getGameState` — test all four state transitions with boundary dates (exactly at start, exactly at end, before start, after end).

**No UI or network tests in v1.** Component tests and API integration tests are deferred until the domain logic is stable and the backend choice is confirmed.

## Out of Scope

- Leader approval or peer voting on Completions
- "One cell away" push notifications
- Guest/anonymous mode
- In-app chat or reactions on Completions
- Multiple Leaders per Team
- Removing or kicking Members from a Team
- Editing a Game after it has been launched (state: Ready or later)

## Further Notes

- The Lovable prototype (https://id-preview--2dbdaef1-cd12-4f25-84be-b30b03a68711.lovable.app/) is the visual reference for all screens. Use "Sign in with Email" to bypass auth in the prototype.
- Members are called "adventurers" in the UI (as seen in the prototype) — the domain term is still Member.
- The term "bingo" in the UI maps to the domain concept Bingo (a completed row, column, or diagonal).
- Real-time Leaderboard updates (without requiring a manual refresh) are desirable but can be relaxed to polling in v1 if real-time subscriptions add complexity.
