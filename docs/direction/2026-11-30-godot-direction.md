<!-- PM's note: this is Steve's direction, received 2026-11-30 and saved word for word. Only heading and list formatting was added. Don't edit it. If Steve changes the direction, add a new dated file. The two images that came with it are reference-1-vessel.jpg and reference-2-seal.jpg, in this folder. The text says "the attached image", but there were two. They're for reference only. We don't know where they came from or their licence, so don't put them in the game or on the store page. -->

# GASP — Direction Reset & Development Pivot

Official Project Direction | Godot / 2D-2.5D / Handcrafted Storybook Aesthetic

To all development teams:

We are making a formal direction change for GASP.

We are returning to the original Godot-based concept and moving away from the recent Unreal Engine, first-person, fully 3D exploration.

The attached image is the new visual reference and should be treated as the primary inspiration for the project’s presentation and atmosphere.

This is not a request to simply reskin the existing concept. It is a direction reset that requires every team to reassess its work against the intended experience.

⸻

## 1. The Vision

GASP is a survival-crafting adventure set within the atmosphere of a gas giant.

The player lives aboard a flying vessel: a ramshackle, evolving settlement suspended above an enormous and dangerous world of clouds.

The vessel is simultaneously:

* The player’s home.
* Their primary survival system.
* Their workshop and production center.
* Their transportation and exploration platform.
* A physical representation of their progression.

The player begins with a modest, barely functional vessel and gradually transforms it into a sprawling airborne home.

They venture into the atmosphere to explore, salvage wreckage, discover resources, encounter abandoned structures, and find the materials and technology needed to expand their capabilities.

The central fantasy is simple:

Build a home in the sky. Keep it flying. Explore the unknown. Bring the world back home with you.

## 2. Visual and Presentation Direction

The attached image is our visual north star.

The target aesthetic is Ghibli-inspired, handcrafted, warm, and atmospheric. Think illustrated storybook environments brought to life through animation and interactive gameplay.

Key characteristics:

* 2D or 2.5D side-view presentation.
* A highly detailed, modular flying vessel.
* Visible interior rooms, machinery, workshops, storage, and living spaces.
* A layered cutaway presentation that makes the vessel feel like a place the player actually inhabits.
* Weathered materials, exposed pipes, patched metal, timber, canvas, warm lighting, and small personal details.
* Beautiful, painterly cloudscapes with enormous scale, atmospheric depth, dramatic weather, and changing lighting.
* Character movement and interactions that feel physical and expressive.
* A world that feels cozy and inviting despite its inherent dangers.

The reference image is inspiration, not a literal blueprint. Do not reproduce its exact vessel, layout, UI, characters, or composition.

We want to capture its feeling and visual language.

## 3. Gameplay Direction

The game should prioritize the experience of living aboard and developing a flying settlement.

The core gameplay pillars are:

### Survival

* Maintain the vessel and its essential systems.
* Manage resources, supplies, and the needs of the crew or player.
* Respond to environmental hazards and unexpected problems.

### Building and Crafting

* Expand the vessel organically.
* Construct functional rooms, machinery, workshops, and equipment.
* Create meaningful relationships between modules and systems.
* Make upgrades visually apparent within the world.

### Exploration

* Leave the safety of the vessel to investigate the gas giant.
* Discover wrecks, resources, structures, and points of interest.
* Take calculated risks to bring valuable discoveries home.
* Gradually unlock the ability to explore more dangerous regions.

### Progression

* Start with a small, vulnerable vessel.
* Develop better tools, equipment, and production capabilities.
* Expand the settlement and improve its ability to survive.
* Eventually gain access to new exploration capabilities and more ambitious expeditions.

Do not assume that every previously designed gameplay mechanic must survive this pivot. Evaluate existing systems according to whether they support this experience.

## 4. Engine and Technical Direction

Godot is the selected engine.

The project should be designed around a 2D/2.5D side-view experience rather than a first-person 3D game.

Reassess:

* Scene architecture and world representation.
* Vessel construction and modular building.
* Interior and exterior presentation.
* Character movement and interaction.
* Camera behavior and scrolling.
* Lighting, parallax, weather, and atmospheric effects.
* UI and interaction design.
* Performance targets and input support.
* Existing systems that can be reused or adapted.

Do not introduce Unreal-specific assumptions or dependencies into future proposals.

We want an implementation that is technically achievable in Godot without sacrificing the visual ambition.

## 5. Instructions for Each Team

Each team should independently evaluate this new direction from its area of responsibility.

### Game Design

* Reassess the core gameplay loop.
* Identify which existing mechanics remain valuable.
* Propose how survival, building, exploration, and progression reinforce one another.
* Identify what the player actually does during the first 30 minutes.
* Identify the biggest gameplay risks or unresolved design questions.

### Engineering

* Audit the current codebase and architecture against the new direction.
* Identify reusable systems, systems requiring modification, and systems that should be reconsidered.
* Recommend a practical Godot implementation strategy.
* Identify technical risks, especially around modular vessel construction and the side-view presentation.
* Do not rewrite systems simply because the direction has changed.

### Art and Visual Design

* Use the supplied image as the primary visual reference.
* Develop a coherent visual language for the vessel, characters, machinery, clouds, weather, and points of interest.
* Establish how we achieve a detailed, handcrafted appearance without creating an unsustainable art-production workload.
* Consider animation, lighting, parallax, and environmental storytelling.
* Do not simply reproduce the reference image.

### UI/UX

* Reconsider the interface around a side-view, character-driven experience.
* Prioritize contextual interaction and readable information.
* Avoid unnecessary screen clutter.
* Explore how vessel status, inventory, crafting, navigation, and survival information can coexist with the illustrated world.

### QA and Production

* Identify the impact on existing milestones and testing.
* Determine which existing tests remain relevant.
* Identify what needs to be revalidated in the new presentation.
* Recommend a realistic sequence of work and dependencies.

## 6. Protect Existing Work

This is a pivot, not permission to indiscriminately discard the project.

Preserve existing source code, assets, documentation, and working systems.

Do not:

* Delete or archive existing work.
* Merge unapproved changes.
* Start large-scale rewrites.
* Begin implementing new features.
* Make irreversible architectural decisions.
* Assume that a mechanic is retained or removed without evaluating it.

The goal is to understand what we have, what remains useful, and what needs to change.

## 7. Required Deliverable

Each team should return a concise but substantive pivot assessment containing:

1. Understanding: How the new direction changes your team’s responsibilities.
2. Reuse: What existing work can be retained.
3. Changes: What needs to be redesigned, adapted, or replaced.
4. Risks: The biggest technical, design, production, or quality concerns.
5. Recommendations: The best path forward.
6. Dependencies: What decisions or work from other teams you need.

Conclude with a proposed sequence of work, identifying the dependencies between teams.

Do not begin implementation yet.

We will review the assessments together, establish the updated project plan, and explicitly authorize the next development phase.

⸻

## Final Principle

GASP should feel like a place players want to live.

The vessel should be full of personality. Its machinery should feel tangible. Its rooms should tell stories. Its surroundings should inspire curiosity and occasionally make the player nervous about being so far from safety.

We are not trying to build the most complicated simulation of a gas giant.

We are trying to build a memorable survival-crafting adventure about creating a home in an extraordinary place.

Build the world around the vessel. Build the gameplay around the player’s relationship with that world.
