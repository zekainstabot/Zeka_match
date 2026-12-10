# Zeka Match

A portrait-first Android match-three puzzle game built with **Godot 4.7.2 Stable**.

## Project structure

- `scenes/Main.tscn` — main scene.
- `scripts/ui/Main.gd` — screen composition and HUD.
- `scripts/ui/BoardView.gd` — touch-friendly board and tile interaction.
- `scripts/core/GameState.gd` — independent game rules, swaps, matches, gravity, score, and moves.

The game uses generated geometric tokens and built-in UI styles, so the first prototype has no external asset dependencies.

## Open the project

1. Install Godot 4.7.2 Stable.
2. Clone or download this repository.
3. Import the folder containing `project.godot` in Godot.
4. Run the project.

## Android

The project is configured for a portrait mobile viewport and the Compatibility renderer. To create an APK, configure Android export support in Godot and install the matching export templates and Android build tools. See the [official Android export guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html).

This repository currently contains the Godot project source; it does not yet contain a built APK or a signed store release.
