# BingoQuests — Domain Context

A team-based competitive bingo game where players complete real-world tasks (sports, travel, reading, experiences) to score points. Each team plays across multiple games. The player with the most points at the end of a game wins.

---

## Glossary

| Term            | Definition                                                                                                                                                                                                                |
| --------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Team**        | A persistent group of users who play games together. Created by a Leader. Has an invite code and QR code for joining.                                                                                                     |
| **Leader**      | The user who created the Team. Responsible for creating Games and defining Tasks.                                                                                                                                         |
| **Member**      | Any user who has joined a Team (including the Leader).                                                                                                                                                                    |
| **Game**        | A single round of BingoQuests within a Team. Has a board size, start date, end date, and a set of Tasks randomly placed on the Board. A Team can run multiple Games over time.                                            |
| **Board**       | The bingo grid for a Game. Same grid layout for all Members, but each Member tracks their own completions independently.                                                                                                  |
| **Board Size**  | 3×3, 4×4, or 5×5 — chosen by the Leader when creating the Game.                                                                                                                                                           |
| **Task**        | A real-world activity written by the Leader (e.g. "Read 50 pages", "Take a photo at a landmark"). Tasks are randomly shuffled onto the Board at game creation.                                                            |
| **Cell**        | One slot on the Board, containing one Task.                                                                                                                                                                               |
| **Completion**  | A Member's record of finishing a Cell. Includes a required self-report (tap) and optionally a photo and/or text note. Completions are not shared — Member A completing Cell (1,2) has no effect on Member B's Cell (1,2). |
| **Bingo**       | Completing all Cells in a single row, column, or diagonal. Awards a line bonus.                                                                                                                                           |
| **Blackout**    | Completing every Cell on the Board. Awards a blackout bonus.                                                                                                                                                              |
| **Leaderboard** | Ranked list of all Members in a Game by total Points. Also has an All Time view across all Games.                                                                                                                         |
| **Points**      | Score earned by a Member in a Game. See scoring rules below.                                                                                                                                                              |
| **Invite Code** | A short alphanumeric code (e.g. `BQST-4X7K`) generated per Team, used to join the Team.                                                                                                                                   |

---

## Scoring Rules

| Event                                       | Points   |
| ------------------------------------------- | -------- |
| Complete a Cell                             | +1       |
| Complete a row, column, or diagonal (Bingo) | +3 bonus |
| Complete every Cell on the Board (Blackout) | +5 bonus |

---

## Game States

1. **Draft** — Leader is adding Tasks. Board not yet generated.
2. **Ready** — All Tasks added, board generated. Awaiting start date. Board visibility depends on Leader's setting.
3. **Active** — From the start date (inclusive) until the end date (exclusive). Members can submit Completions.
4. **Ended** — At or after the end date. No new Completions. Winner declared.

---

## Key Design Decisions

### Board visibility before game start

Leader can toggle whether the Board is visible to Members before the start date. Default: visible. Completions are locked until the game goes Active regardless.

### Completion verification

Self-report (tap "Mark Complete"). Optionally attach a photo and/or a text note. No approval or voting required — honor system with optional receipts.

### Team joining

Via invite code (typed) or QR code (scanned). No approval step — joining is open to anyone with the code.

### Authentication

Google Sign-In and Apple Sign-In (primary). Email + password (fallback). No guest/anonymous mode — Leaderboard requires identity.

### Task assignment

Tasks are randomly shuffled onto the Board by the system when the Leader submits. The Leader has no control over placement.

### Notifications

- Game starts (when start date arrives)
- Any Member achieves a Bingo
- 24 hours before end date
- Leader publishes the Board
- New Member joins the Team

---

## Visual Identity

- **App name**: BingoQuests
- **Tone**: Energetic, adventurous, social. A mobile game, not a productivity app.
- **Color palette**: Deep navy (#1A1F3C) base, amber/gold (#F5A623) primary accent, teal (#2DD4BF) secondary.
- **Iconography**: Quest/adventure — flags, compasses, stars, badges.

---

## Resources

- **Lovable prototype**: https://id-preview--2dbdaef1-cd12-4f25-84be-b30b03a68711.lovable.app/

---

## Out of Scope (v1)

- Leader approval or peer voting on Completions
- "One cell away" push notifications
- Guest/anonymous mode
- Task templates or reuse across Games
