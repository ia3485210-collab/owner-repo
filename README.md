# Living World

A small autonomous settlement simulation in Godot 4 and GDScript. The player watches the residents; they choose how to live.

## The first settlement

- Two roofless, furnished homes with two adult residents in each
- A restrained, detailed top-down pixel look with Lego-style figures
- Residents choose work when household supplies run low
- Food, water, firewood, hunger, thirst, energy, sleep, and hearths
- A daytime market for selling supplies above the settlement's reserve
- Evening visits between households
- Home 1, Home 2, and Auto camera views
- Pause and 1x, 2x, and 4x simulation speed controls

## Controls

Use the buttons along the bottom of the window to select a home or automatic camera, pause, and adjust the simulation speed.

## Open the project

1. Install Godot 4.7 or newer.
2. In Godot, choose **Import** and select this repository folder.
3. Open `project.godot` and run the main scene.

The world uses small, locally stored pixel-art SVGs with nearest-neighbor filtering, plus GDScript for the simulation and terrain. It needs no external asset downloads or add-ons. The visual design and project goals are in [DESIGN_BRIEF.md](DESIGN_BRIEF.md).
