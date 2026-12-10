# Zeka Match — 15-level difficulty chapters

## Difficulty rhythm in every 15-stage chapter

Each chapter has exactly 15 regular levels, in this order:
- 5 Easy
- 4 Medium
- 3 Hard
- 2 Very Hard
- 1 Extremely Hard

The first levels of a new mechanic chapter are gentle teaching levels. Difficulty then rises through the five bands. Difficulty must come from obstacle placement, combinations, board layout and move limits—not only inflated score targets.

After each 15-level chapter, insert one separate bonus stage. The bonus stage is outside the 15-level difficulty count, offers a larger regular-coin reward, and must be completed before the next chapter unlocks.

## Current campaign map

| Levels | Chapter | Mechanics | Difficulty sequence |
|---|---|---|---|
| 1–15 | Core match-3 | Basic match-3 | 5 Easy, 4 Medium, 3 Hard, 2 Very Hard, 1 Extremely Hard |
| 16 | Bonus | Basic match-3 | Bonus |
| 17–31 | Chain | Chain + core match-3 | Same 15-stage sequence |
| 32 | Bonus | Chain + core match-3 | Bonus |
| 33–47 | Ice | Ice + core match-3; ice taught first | Same 15-stage sequence |
| 48 | Bonus | Ice + core match-3 | Bonus |
| 49–63 | Chain + Ice | All mechanics learned so far | Same 15-stage sequence |
| 64 | Bonus | Chain + Ice | Bonus |

## Teaching order

- Chain is introduced in the first few easy levels of its chapter, practised through the remaining difficulty bands, and revisited in the later mixed chapter.
- Ice is introduced and practised by itself in its own chapter. Chain returns in the next chapter so the new mechanic is eventually combined with all earlier mechanics.
- Future mechanics are not added automatically. When approved, they get their own teaching chapter and a later mixed chapter that retains all earlier mechanics.

## Implemented obstacle rules

- A chained tile cannot be selected or swapped. A match on that tile or an orthogonally adjacent tile removes one chain layer.
- Ice is an overlay on a cell. Matching the tile under the ice removes one ice layer.
- Mixed levels require the score goal and all listed obstacle targets to be completed.
- The board displays obstacle markers and the HUD tracks remaining obstacle objectives.

## Rewards and unlocks

- First completion of any regular or bonus stage grants its regular coin reward and exactly 1 Zeka Coin.
- Bonus stages grant a larger regular-coin reward.
- Replaying a completed stage may improve its stars but never grants the first-completion currency again.
- The next stage unlocks only after winning the current stage.
- Losing grants no completion rewards and unlocks nothing.

## Save migration

Existing saved campaign progress is migrated from the previous 35-stage layout to the new chapter positions. Wallet balances are preserved; completed stages and the unlocked stage are shifted to their corresponding chapter ranges.

## Verification status

The new 64-stage layout and difficulty metadata are implemented in code. Android export and hands-on gameplay testing are still required before this campaign is considered verified.
