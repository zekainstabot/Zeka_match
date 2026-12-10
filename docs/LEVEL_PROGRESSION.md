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

This is the design contract. The current gameplay code still needs the actual chain/ice board rules, visuals, interaction, and level-layout data before these obstacle chapters can be playable. Do not label obstacle levels as implemented until those systems are integrated and tested.
