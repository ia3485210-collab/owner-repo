# Living World — Project Brief

## Core idea

Build a small settlement that feels like a place with its own daily life. The player watches. Residents make ordinary decisions themselves: earning a living, keeping their home supplied, eating, visiting one another, and sleeping when night comes.

## Look and camera

- A true top-down 2D view, with clear shapes and crisp pixel edges.
- Use a thoughtful, natural palette: weathered wood, stone, soil, muted greens, and warm hearth light.
- Show the inside of each home from the start by leaving its roof off. Make both homes furnished and lived-in.
- Residents can have Lego minifigure-like shapes, but the scene should feel considered and grounded rather than like a children's toy game.
- Give the homes, furniture, landscape, people, and interface the same visual style.
- Keep details readable at normal zoom. Use animation and lighting to bring the world to life without making the screen busy.

## Residents and homes

Start with two homes and four adult residents, two people in each home. Give each person a name, needs, work, a home, and a small amount of money. Keep their daily routines visible: getting up, leaving home, working, returning, eating, resting, talking with neighbors, and sleeping at night.

The homes should feel useful and personal. Include beds, a place to prepare food, a table, storage, and a hearth. Use the space consistently, so people appear to use the furniture instead of wandering randomly through it.

## Work and survival

Residents should work because the settlement needs supplies. Their independent decisions should respond to what is running low:

- Grow and gather food.
- Collect water.
- Gather firewood for nighttime hearths.
- Take food and water when they need them.
- Rest when tired and sleep at night.
- Sell supplies only when the settlement has more than its reserve.
- Visit their neighbors sometimes, while still making time for work and rest.

Show what each resident is doing and keep the shared supplies visible. The simulation should continue without the player assigning every task. A pause button and speed controls are for observing, not directing each person's life.

## Technical direction

- Use Godot 4 and GDScript.
- Keep the project lightweight and suitable for an ordinary Windows laptop.
- Prefer small, reusable pixel-art assets and straightforward systems.
- Keep the project easy to open: no large downloads, paid services, or complex setup.
- Build in small, visible steps. Improve the art deliberately instead of adding detail that makes the world harder to read.

## First playable milestone

The first milestone is a complete day-to-night loop with two open-roof homes, four autonomous residents, working resource needs, a market, evening neighbor visits, a visible clock and stores, and camera, pause, and speed controls.

Later improvements should deepen this world—better pixel art and character animation first, followed by smarter movement around buildings, more personal routines, and a richer settlement economy. Keep the core feeling: a living place that carries on by itself.
