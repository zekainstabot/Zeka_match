# Zeka Match — Level progression and mechanic teaching rules

This document is the canonical design contract for the campaign. Do not reorder or skip these teaching beats when adding levels.

## Non-negotiable teaching loop

For every new obstacle/mechanic:
1. **First contact:** introduce only that new mechanic, with a low-pressure objective and a small number of affected cells.
2. **Guided practice:** give the player several levels where the same mechanic is the main challenge. Increase its placement or complexity gradually.
3. **Mixed review:** bring back every previously introduced mechanic. New mechanics must never replace old ones in the campaign.
4. **Mastery/challenge:** use combinations and more demanding layouts only after the player has had practice with each mechanic separately.

A new mechanic is not considered taught until the player has seen it alone, practised it across multiple levels, and then encountered it alongside earlier mechanics.

## Initial campaign order

| Level range | Campaign beat | Mechanics present | Purpose |
|---|---|---|---|
| 1–10 | Core match-3 onboarding | Basic tiles only | Teach swaps, matches, cascades, goals and move limits |
| 11–13 | Chain introduction | Chain | First contact; small, readable chain layouts |
| 14–20 | Chain practice | Chain | Reinforce freeing chained tiles with gradually harder layouts |
| 21–23 | Ice introduction | Ice | Introduce ice without chain pressure |
| 24–28 | Ice practice | Ice | Practise clearing ice in increasingly varied layouts |
| 29–35 | First mixed chapter | Chain + Ice | Both old and new mechanics appear together |
| 36 onward | Mixed mastery | Chain + Ice + future mechanics | Add new mechanics only after their own introduction and practice beats |

The exact level goals, move counts, obstacle locations and quantities are tuned during playtesting. Do not increase difficulty merely by inflating target scores.

## Implemented obstacle rules

- **Chain:** a chained tile cannot be selected or swapped. A match on that tile or on an orthogonally adjacent tile removes one chain layer. The tile stays in its cell when only an adjacent match breaks its chain.
- **Ice:** ice is an overlay on a cell. Matching the tile under the ice removes one ice layer; the matched tile then follows normal match-and-refill behavior.
- **Mixed levels:** the player must reach the score goal and clear both the required chain count and required ice count before moves run out.
- The board displays chain and ice markers, prevents swaps involving locked tiles, excludes locked tiles from hints, and updates obstacle progress in the objective HUD.
- Each mechanic chapter shows a short rule reminder. The result screen replaces the board after a win or loss.


## Future mechanic insertion rule

When a future mechanic is approved:
- reserve an introduction block of at least 3 levels;
- reserve a practice block of at least 4 levels;
- then add a mixed-review block that includes all previously introduced mechanics;
- retain older mechanics in later campaign chapters, with occasional focused levels so they remain familiar.

## Rewards and progression

- First completion of each level grants its regular coin reward and exactly **1 Zeka Coin**.
- Replaying a completed level may improve its star rating, but must not grant the first-completion currency again.
- A level unlocks the next level only after a win.
- Losing never grants completion rewards or unlocks the next level.

## Implementation status

The first playable implementation of the chain and ice rules, level layouts, objective tracking, and tutorial reminders has been added to the Godot project. It still requires a successful Android export and hands-on gameplay testing before it can be considered verified.
