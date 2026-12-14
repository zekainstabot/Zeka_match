# Zeka Match — Royal Match-inspired development roadmap

This roadmap borrows broad, proven Match-3 product patterns while keeping Zeka Match's own identity, mechanics, art direction, and progression. It is not a request to copy Royal Match assets or presentation.

## Current foundation

- 64 campaign stages arranged into four 15-stage chapters, each followed by a bonus stage.
- Gradual introduction of chain and ice obstacles, followed by mixed-mechanic stages.
- Six special-piece types, touch interaction, hints, shuffle, coin rewards, Zeka Coins, and saved campaign unlocks.
- Automated headless tests and Android release workflow.
- Best-star ratings are being introduced alongside the existing first-completion reward rules.

## Development order

### Phase 1 — Core match quality and reliability
1. Stabilize match resolution, special-piece combinations, cascade order, and gravity provenance.
2. Finish clear/fall/refill animations so newly spawned gems never visually overlap the previous clear effect.
3. Add deterministic regression tests for edge cases and repeated play.
4. Balance the existing 64 stages by objective difficulty, move limits, and obstacle layout.
5. Verify save migration, replay behavior, and Android startup/export.

**Exit criteria:** headless tests pass, signed APK export succeeds, and the main gameplay loop is checked on a real Android device.

### Phase 2 — Campaign progression
1. Show best stars on the win/result screen and preserve them across replays.
2. Add a dedicated stage-map screen with locked, unlocked, completed, and bonus-stage states.
3. Show chapter identity and the next milestone without overwhelming the player.
4. Keep first-completion coin rewards separate from replay star improvements.
5. Add a small, clear reward presentation after each completed stage.

**Design rule:** stars are a record of performance, not a gate that prevents campaign progress.

### Phase 3 — Zeka world / decoration meta-game
1. Introduce one compact home area with a clear visual theme.
2. Let players spend earned stars on a sequence of visible restoration/build tasks.
3. Each task should visibly change the environment and unlock a short story beat.
4. Keep the system optional to the core match loop and avoid pay-to-win advantages.

**Do not start this phase until the stage map and star persistence are stable.**

### Phase 4 — Retention systems
1. Daily goals with a small number of achievable tasks.
2. Limited-time events built from existing board mechanics.
3. Collectible sets with transparent drop and reward rules.
4. Event difficulty and reward pacing must be tested before release.

### Phase 5 — Social play
1. Add teams only after account identity, cloud saves, and moderation requirements are understood.
2. Start with asynchronous team goals and opt-in leaderboards.
3. Avoid real-time multiplayer until the game has reliable backend infrastructure.

### Phase 6 — Monetization and release operations
1. First validate retention, progression pacing, and level fairness.
2. Add optional cosmetics or convenience purchases without selling required wins.
3. Clearly disclose purchase contents and prevent accidental purchases.
4. Add analytics only with a documented privacy approach and platform compliance.

## Current implementation milestone

- [x] Add persistent best-star ratings (1–3) for completed stages.
- [x] Preserve the best rating when a replay scores lower.
- [x] Allow replay to improve stars without repeating first-completion coins or Zeka Coins.
- [x] Display the star rating on the win screen.
- [ ] Verify the new tests and Android CI on the latest branch commit.
- [ ] Build and polish the dedicated campaign map.

## Scope guardrails

- Do not copy Royal Match characters, art, names, UI assets, levels, or audio.
- Do not add social, online, or monetization systems before the core game and save system are stable.
- Keep existing modular code intact unless a concrete bug or responsibility conflict requires a change.
- Keep all work on the feature branch until tests and Android export succeed; do not merge to main without explicit approval.
