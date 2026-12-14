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

## Match combinations and special pieces

- A normal match of exactly three clears only those matched tiles.
- A straight match of four creates a directional rocket at the swap destination when possible; horizontal matches create a row rocket and vertical matches create a column rocket.
- A straight match of five creates a rainbow piece. Swapping it with a normal tile clears all tiles of that tile's color.
- A same-color L/T crossing with at least three tiles in both directions creates a bomb that clears a 3×3 area.
- Special pieces remain on the board until matched or swapped with an adjacent tile. Special effects can trigger other special pieces in their affected area.
- Special pieces are displayed with distinct board symbols. Their interaction with ice and chains follows the existing obstacle damage rules.

## Rewards and unlocks

- First completion of any regular or bonus stage grants its regular coin reward and exactly 1 Zeka Coin.
- Bonus stages grant a larger regular-coin reward.
- Every won stage awards at least 1 star. Higher score tiers award 2 or 3 stars; the score reference is based on the configured colour and obstacle targets.
- Replaying a completed stage preserves the best star rating. A replay can improve the rating up to 3 stars but never grants first-completion currency again.
- Legacy completed-stage boolean saves are read as 1 star and are upgraded to numeric best-star values when the stage is replayed.
- The next stage unlocks only after winning the current stage; stars do not block campaign progress.
- Losing grants no completion rewards and unlocks nothing.

## Save migration

Existing saved campaign progress is migrated from the previous 35-stage layout to the new chapter positions. Wallet balances are preserved; completed stages and the unlocked stage are shifted to their corresponding chapter ranges.

## Verification status

The 64-stage layout, difficulty metadata, and first implementation of special match pieces are committed. The new match rules still require Godot editor/import validation and hands-on gameplay testing; Android export is not yet verified.
