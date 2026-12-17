# Strannik 2D — Decision Log

_Design doc. Owner: the user. Agents must not edit this file without explicit approval (see `CLAUDE.md`). Append-only: add new decisions at the bottom; don't rewrite history. When a decision is reversed, add a new row saying so._

## 2D project decisions

| Date | Decision |
|---|---|
| 2026-12-01 | Project created: a 2D side-scrolling looter-shooter platformer with melee, conceptually identical to the 3D Strannik (story, factions, themes, systems). Separate Godot project and git repo (`strannik-2d`). |
| 2026-12-01 | Characters are painted, limb-based sprites on Godot's Skeleton2D; armor and gear are overlaid on the body and limb sprites. |
| 2026-12-01 | Mood: gloomy, gritty, gothic; style: stylized gothic (dark fairy tale, *American McGee's Alice* carried over). Plenty of gibs, blood and gore; dismemberment. |
| 2026-12-01 | 2.5D means parallax depth only; play happens on one plane. Atmospheric 2D lighting and a day/night cycle. |
| 2026-12-01 | World is a hybrid: handcrafted hubs and landmarks stitched together by generated, partly destructible regions. |
| 2026-12-01 | Aiming is free 360° mouse aim. Hit feedback is light screen shake plus zoom punch on big hits. |
| 2026-12-01 | Gear can layer over, partially hide, or fully hide the body part underneath; hiding is common. |
| 2026-12-01 | The world goes vertical too (caves, mines, towers, castles). Terrain can be dug and blasted through. |
| 2026-12-01 | Day/night: 10-minute day, 6-minute night. For now night changes only lighting; the cycle is built so night-specific spawns and enemy behavior (e.g. sleeping) can be added later. |
| 2026-12-01 | Proof of concept first: procedural platform world, ahead of Milestone 0 (the limb rig). |
| 2026-12-01 | World tiles are 64×64 px. (Pixels per meter stays TBD.) |
| 2026-12-01 | Generated terrain must be completable within the player's jump limits. Cliffs above the limit get crate steps. |
| 2026-12-01 | One-way platforms exist, as mesas behind the ground. |
| 2026-12-01 | Crates are objects rather than terrain tiles, so they can become destructible. |
| 2026-12-01 | Generated gaps are bottomless for now; revisit with caves. |
| 2026-12-01 | Wind is a world-wide force with an amount and a left/right direction. |
| 2026-12-01 | Foliage art is never mirrored; variety comes from scale and variants. |
| 2026-12-01 | The sky blends four painted backgrounds (morning, midday, dusk, night), with a tint on the world, a sun that lights it, and stars at night. |
| 2026-12-01 | Sunrise is 05:00 and sunset 20:00. Dawn and dusk last 90 seconds each and count as part of the 10-minute day (placeholder tuning values). |
| 2026-12-01 | Foliage rocks rigidly and never distorts. |
| 2026-12-01 | Things farther in the background blend toward the sky color instead of darkening. |
| 2026-12-01 | The sun has lens flare and bokeh, hidden when something covers it. |
| 2026-12-01 | Fireflies appear at night and light the landscape. For now night changes only lighting and ambience (stars, fireflies); this replaces "only lighting". |
| 2026-12-02 | Fireflies removed for now (reverses the row above); night's ambience is just stars. |
| 2026-12-02 | The camera has two prominent vignettes and a slight desaturation over the world for a grittier look; the HUD is not affected. |
| 2026-12-02 | Background fade, lens flare and bokeh stay very subtle; the sun's rays sit behind its disk. |
| 2026-12-02 | Backtracking: moving away from the cursor keeps the character facing it and steps backward (animated) at a slower speed. |
| 2026-12-02 | Walking is the default movement; holding Shift runs. A jump reaches about 2.5 tiles, so two-row cliffs are jumpable; releasing jump early gives a short hop. |
| 2026-12-02 | Holding S crouches: slower movement, a shorter body (for ducking under fire later), and no standing up under a solid ceiling. |
| 2026-12-02 | The widest generated gaps need a running jump; a walking jump doesn't clear them. |
| 2026-12-02 | Characters standing on a background platform draw behind everything nearer to the camera; they change depth when they land on a different layer. |
| 2026-12-02 | Quick belt: number keys 1–0 hold player-chosen items; pressing a slot draws or puts away its item. One-handed weapons go in the right hand, shields in the left, and both can be out at once. Prototype: 1 = sword, 2 = shield. Replaces "1 = sword, 2 = pistol, one weapon in hand at a time". |
| 2026-12-02 | Melee swings aim toward the cursor; blocking raises the shield toward it. |
| 2026-12-02 | Left click = quick swing; hold left = wind-up and heavy swing on release; hold right = block (sword parry without a shield). No running while blocking or winding up. |
| 2026-12-02 | Items are drawn from and put back into the backpack, with a reach-over-the-shoulder animation. |
| 2026-12-02 | The sun always has a soft glow and aura, with no crisp edge. |
| 2026-12-02 | The camera slowly zooms in while the player stands still, and zooms out when walking, more when running. |
| 2026-12-02 | A subtle film-grain filter covers the whole picture (not the HUD) for a grittier look. |
| 2026-12-02 | Melee: the camera eases out slowly during a wind-up and pops (quick zoom in and out, no shake) on the swing; heavy swings pop harder. |
| 2026-12-02 | The character raises his arms while falling. |
| 2026-12-02 | Only a shield blocks; with no shield, block does nothing (the sword-only parry is removed). |
| 2026-12-02 | Gold coins lie scattered in the world: a spinning coin with a faint gold glow, random white shimmers, sparkles and hops; collecting bursts into sparks with a "+1 gold" popup. |
| 2026-12-02 | Dust puffs under the feet on landing and with each step, stronger when running; collecting a coin flashes and throws a few small falling sparks. |
| 2026-12-02 | No popup text when collecting coins. Desaturation and film grain get test sliders (off to maximum) while the look is tuned. |
| 2026-12-02 | Gaps are shallow pits with a floor (1–2 rows below the lower rim, always climbable), replacing bottomless gaps. |
| 2026-12-02 | Coins cast a soft gold light (most visible at night); collecting adds a brief gold glow and light flash, and the flash spins at a random angle. |
| 2026-12-02 | Desaturation and film grain default to 20%. |
| 2026-12-02 | Bushes wobble when moved through; running into a wall bounces the player back; custom arrow/hand cursors (replacing the planned crosshair; crosshair for guns TBD); interactables in reach brighten slightly and show a name tooltip on hover. |
| 2026-12-03 | Falling: both arms go up with the elbows bent (they may cover the face). Jumping upward, the arms barely rise; an empty hand goes up as soon as he leaves the ground. Refines "raises his arms while falling". |
| 2026-12-03 | A carried sword keeps the arm angled back, more when walking and more again when running. |
| 2026-12-03 | Coins lying over an edge fall to the ground below instead of hanging in the air. |
| 2026-12-03 | Crates are one-way: characters walk through them (like bushes) and can land and stand on top. |
| 2026-12-03 | Melee swings leave a faint white trail (about half opacity) that follows the blade's actual arc, varying slightly in size per swing. |
| 2026-12-03 | Changing depth (e.g. between a mesa and the ground) cross-fades over about 0.3 s, so trees between the depths cover or uncover the character gradually instead of popping. |
| 2026-12-03 | HUD: a character frame (level; placeholder circles) is always shown top-left. Equipment (E), Backpack (B) and Loot windows can be dragged, stay on screen with a 24 px margin, never overlap, and close with their X, their key, or Esc (all at once). |
| 2026-12-03 | The gold count is shown at the bottom of the backpack panel. |
| 2026-12-03 | F = interact: for now it opens the loot window for the hovered thing (bushes hold test loot). |
| 2026-12-03 | Items have a name, type (treasure, belt, ammo…), rarity (common, uncommon, rare for now), material (for crafted items), description and worth in gold; some stack. Hovering an item shows a tooltip; a stack's tooltip shows the total worth with one item's worth after it in parentheses. The loot window lists icon, name and type per row. |
| 2026-12-03 | Inventory controls: drag or click to move a stack (onto the same item merges, onto another swaps); Shift-click takes half; right-click takes one (again: one more); double-click equips or unequips. On loot rows these move items straight into the backpack. A worn bag can't be taken off while it would leave its contents nowhere. |
| 2026-12-03 | Cursor: a pointing hand over items and buttons (X, Loot All), a grabbing hand while holding an item; the empty slot an item would drop into is darkened. |
| 2026-12-03 | Debug panels are hidden by default; Esc shows or hides them when no game window is open. |
| 2026-12-03 | Film grain defaults to 10% (replaces 20% for grain; desaturation stays 20%). |
| 2026-12-03 | Sounds: footsteps play a random grass step (never the same twice in a row), louder when running. Collecting a coin rings a bell ding; a coin landing from a hop dings much more softly, only when it's on screen. |
| 2026-12-03 | Clicking (or pressing F on) a hovered interactable within reach opens its loot instead of swinging. Crates are lootable: each item in a crate's loot table has its own chance (a gem, some ammo, sometimes a belt). The thing being looted stays highlighted while its loot window is open; once emptied, its tooltip says "(Empty)" in smaller, fainter text. |
| 2026-12-03 | Loot window rows: double-click or Shift-click takes the whole stack into the backpack; right-click takes one; dragging places it in a chosen slot; a single click does nothing. Replaces "click a row to take it" (and Shift-click = half does not apply to loot rows). |
| 2026-12-03 | Bandit NPCs: the shared rig and animations with their own heads, no backpacks; groups of 1–3 that wander near where they appear and idle (look around, fidget, hop, squat, chat). Not hostile yet. |
| 2026-12-04 | Each character draws as one unit: the limbs of overlapping characters never interleave. Bandits vary in size (84–100% of the player). Squatting bandits leave droppings, which fade after 2 minutes. |
| 2026-12-04 | Generated ground rolls in gentle hills (rises up to 18 px, dips up to 6 px; mesa tops only sag, up to 10 px), staying level at cliffs, steps, pit rims, the world's ends and crates, so every promised jump is unchanged. Crates vary slightly in size and lightness. |
| 2026-12-04 | Running into a wall no longer bounces the player back (set aside, code kept; reverses that part of the 2026-12-02 row). Characters knocked into a wall by a hit still bounce off it. |
| 2026-12-04 | Melee hits on characters: an impact burst (orange gaussian glow and light, one spinning impact flash, fast linear streaks, a few small white sparks that fall with gravity), a white flash on the body, knockback scaled by swing strength (heavy swings much harder), and springy body reactions (torso, head and arms recoil by the hit's strength and sway with the body's motion afterward). Heavy hits pop the camera zoom. Decides "enemy flinch" from the combat-feel candidates. |
| 2026-12-04 | Bandits no longer check their belt as a fidget (set aside); scratching the head puts the hand on the back of the scalp. |
| 2026-12-04 | Melee knockback: half a tile for a quick hit, up to two tiles for a full heavy one. Impact sparks fly mostly back toward the attacker (about 75/25). Knocked into the air, a body bends back with its arms out in front instead of raising them. Weapons have a base damage; heavy swings multiply it by wind-up and each hit varies ±10%. Bandits have health (60). Fresh droppings steam faintly. |
| 2026-12-04 | Everything dropped (coins, droppings, later loot) rests on the ground under its own center and falls off edges. Crates next to a wall sit flush against it, so nothing can wedge between them. |
| 2026-12-04 | The sword trail is fainter (about a third opacity; replaces "about half"). Damage numbers read "−N", small, thrown off the hit like the sparks. Hurt enemies show a health bar with their name above (bandits: Sad, Glad, Mad or plain Bandit) and their health in numbers below. Dying enemies play a death animation (collapse; fall back or forward; sway then fall; drop to the knees then tip), chosen so they don't topple into a wall, then ragdoll; a heavy killing blow throws the ragdoll at once. Enemies knocked into a wall recoil off it. Droppings can be picked up as a Poop item; things picked up from the ground zoom to the player, shrinking. The open container is outlined in white with a dashed line to its loot panel; hover tooltips say what clicking does. Seed 221224 is the test world's default. |
| 2026-12-04 | The test world is endless: segments are generated and joined on seamlessly (flat at the joins) as the player nears either end; the player starts in the middle. Ragdoll joints never separate. |
| 2026-12-04 | Every hit on an enemy pops the camera like a swing (replaces "zoom punch on big hits" for melee). Enemies keep personal space (one steps aside if they overlap). Bushes shake when enemies walk through them or a sword swipes through them. The ragdoll's torso is one rigid piece and the limbs follow it and the ground. New item icons are drawn on the empty slot frame, the item a little smaller than the frame. |
| 2026-12-04 | Hover text says what clicking does: "Click to search" (crates) or "Click to forage" (bushes); on an open container that still holds something, "Click to loot all" (clicking takes everything); once found empty, "(Empty)" replaces it. |
| 2026-12-04 | Enemies draw under dropped items. Killed enemies drop coins: each grows in as it bursts out, bounces, and can be collected once it has first landed. A click while fighting (mid-swing, or within 1.5 s of the last swing) swings instead of looting. The sword no longer shimmers. |
| 2026-12-04 | Enemies ragdoll the instant they die, as a physics ragdoll (its own solver; the point-and-stick ragdoll and the death animations are set aside, code kept; replaces "the ragdoll's torso is one rigid piece" above). Any resting pose is fine as long as it looks natural, crumpled or kneeling included: no lying-flat, slumping-against-walls or crate rules. |
| 2026-12-04 | Ragdoll bench: left/right twins are compared over the first 0.25 s after death only (later, tiny engine rounding grows in a tumble, so resting poses may differ without a bug). |
| 2026-12-05 | Sounds and music: each sword swing plays a swing sound with slight random pitch and volume (heavy swings lower and louder); each hit on an enemy plays one of two splats, never the same twice running. Overclear Woodland plays by day and Night over the Steppe by night, crossfading. Combat starts on a hit on an enemy and ends 4 s after the last hit or swing; Blood of the Earth starts at a random point when combat starts and fades out 5 s after combat ends, the day/night track resuming where it left off. At night an owl hoots soon after nightfall and every 25–55 s, with a light echo (not during combat). |
| 2026-12-05 | Hits on enemies raise a dust cloud; bodies kick up dust when they hit a wall or the ground. Coins thrown by a dying enemy never land inside walls; near a wall they fly away from it. Bandits wear matched outfits in grays and browns (one colour per shirt, one per trousers, no patchwork). Right-click does nothing in loot panels (replaces "right-click takes one" there). |
| 2026-12-05 | Combat music fades back into the day/night track sooner: 3 s after combat ends, over about 2 s (replaces "fades out 5 s after combat ends" above). |
| 2026-12-05 | Blood: a blow sprays blood drops and flashes a splat over the wound; stains on the ground and walls dry darker and fade after a couple of minutes; a faint red haze gathers over heavy fighting and lingers a while; enemies grow redder and bloodier the more health they lose; the player, his gear and his weapons get bloodier the more he fights, slowly fading once he's been out of combat a while (blotches only, no reddening). |
| 2026-12-06 | Enemies look the player in the face (they were looking just over it). Blood: about 70% of the drops spray back toward the attacker, in a short, high arc, mostly larger drops; blood also splashes onto the scenery behind a fight; stains soak into the surface (its texture shows through) and never show past its edge. |
| 2026-12-06 | Sounds: half the hits on an enemy make it grunt (one grunt at a time); jumping, landing and bodies slamming into the ground or walls (knockback, ragdolls) have sounds; taking loot and equipping make a sound. Combat music fades back over about 5 s, easing in and out (replaces "over about 2 s"). Owls wait until it is fully dark and hoot during combat too (replaces "soon after nightfall, not during combat"); crickets chirp now and then in the dark. |
| 2026-12-06 | Owls start as sunset turns into night, about 20 s after sunset (replaces "once it is fully dark"). |
| 2026-12-06 | Bandits sometimes wear a sash (about 40%); sashes come in six colours: green, red, blue, white, black and gray. |
| 2026-12-06 | Clouds drift across the sky: faint, slightly soft, nearer ones faster, moving with the wind, with a little parallax against the sky; more visible by day than at night. |
| 2026-12-06 | Weather: clear, partly cloudy, mostly cloudy, light rain and heavy rain, changing gradually and (for testing) at random. Cloud cover hides the sun, makes the sky and landscape grey and less colourful, and brings more clouds, including faint large ones over the foreground. Rain falls as faint wind-slanted lines, some landing on the landscape, some crossing the whole screen; a rain sound plays, louder in heavier rain, with thunder now and then in heavy rain. |
| 2026-12-06 | Junk rarity for next-to-worthless items (the poop is junk). The character frame's level number is hidden for now; the frame will later show the level and other character stats. |
| 2026-12-07 | Bandits fight. About half the groups are hostile (attack the player when he comes near); the others stay neutral until he hits one of them or any NPC near them, then they and NPCs nearby turn hostile (a placeholder for faction standing). Swords, about 40% also with shields, drawn when a fight starts. They chase (walk when close, run when far), kite with small steps back and forth, mix quick and heavy blows by the situation, block with shields, take turns, and some flank to the player's other side. They give up when he gets far away, but stay hostile. How hostile groups are told apart is TBD. |
| 2026-12-07 | Enemy blows on the player have the same impact effects as his and knock him back a bit; no player health yet. Getting hit breaks off a wind-up. Raised shields stop blows from the front, for the player and enemies alike; a heavy blow breaks the block (no damage, the shield is knocked down a moment, the blocker is pushed back). A proper block sound is still to come. |
| 2026-12-07 | Enemies are listed in a roster with XP each; bandits give 25 XP, shown as a light blue "+25 XP" floating out of the body. Fewer bandits carry shields: about 12% (was 40%). |
| 2026-12-07 | Bandits chase better: they jump walls up to a little over two tiles, keep apart instead of stacking up, each runs and walks at its own varying pace, and about half walk a moment before running. Their quick blows are telegraphed with a short draw-back. A broken guard makes them visibly reel, and they can't block again for about 2 s. |
| 2026-12-07 | The player can outrun enemies: he moves a bit faster than them, and they give up once he is far enough ahead for a moment (they stay hostile and take up the fight again when he comes back near). Combat music starts when enemies turn on him and stays on while they are after him. |
| 2026-12-07 | Gore and feedback: dead enemies drop their sword and shield, which bounce and fade right after the first bounce; the player gets much bloodier from blows he takes, and a blood overlay flashes on screen when he's hit; blows sometimes throw extra splats; a bloodlust overlay builds over the screen with time in combat and blows landed, lingers, then fades; bits of earth fly up from footsteps, landings, bodies hitting the ground and stomps. Corpses take the depth of what they land on, like the living. |
| 2026-12-07 | The block sound is decided: a shield impact sound when a blade hits a shield, both ways. |
| 2026-12-07 | New moves: a stomp (S in the air, also while knocked about) that drives straight down, raises a dust cloud that grows with the fall, thuds, pops the camera and shoves nearby enemies (no damage, turns them hostile); a dodge (double-tap A or D), a short low sideways hop either way that shoves an enemy it runs into. |
| 2026-12-07 | Enemy health bars, names and health stay shown while they fight the player (a trial; may be turned off). |
| 2026-12-07 | Looting: clicks loot again soon after fighting (only mid-swing or within 0.6 s of landing a hit counts as fighting); the loot reach is shorter; loot windows draw out from the looted thing (a dotted line, then the window grows from its end) and close the same way backwards. |
| 2026-12-07 | Quick bar: four belt slots (1–4), always shown bottom middle; only weapons and shields go on it; items move to and from the backpack by dragging or double-click; putting one on the belt draws it at once. The player starts with an Iron Sword and a Buckler in the backpack. Equipment and Backpack windows are open at the start. Taking items out of the equipment or off the belt makes the item sound. |
| 2026-12-07 | Items: one material each, from Cloth, Leather, Iron, Wood for now. Weapons and shields are items typed "Melee" and "Shield", with no subtype. The tooltip shows the material's name alone. |
| 2026-12-09 | Mouse buttons follow the hands: left always uses the main-hand or two-handed item (swing, fire, dig); right uses the off-hand item if there is one, otherwise the main item's secondary action (sword: nothing; pistol, rifle, shotgun: aim; lantern + pistol: right raises the lantern). Replaces "right without a shield does nothing". |
| 2026-12-09 | Guns: the Revolver is the first gun (item type "Firearm"), one-handed, one shot per click. Aiming steadies the shot (tighter spread, more camera reach toward the cursor, slower walk, no running); firing from the hip stays possible but less accurate. Guns can go on the quick belt. The player starts with a Revolver in the backpack too. |
| 2026-12-08 | The player has health (100). At 0 he ragdolls like an enemy, the screen fades to black and he respawns at the start point with full health; dying costs nothing else for now. |
| 2026-12-08 | Levels: XP fills a bar on the character frame; the first level needs 100 XP and each next one 1.5× the last (placeholder curve). A level-up plays a golden glow with rising motes and a gold screen hue, shows "Level Up", heals fully and grants 5 skill points (placeholder: not shown or spent yet). |
| 2026-12-08 | The quick bar has ten belt slots (keys 1–9, 0), replacing four (1–4). |
| 2026-12-08 | Scale: 100 px = 1 m (the player is about 1.73 m, a tile 0.64 m). Resolves "pixels per meter TBD". The minimap shows how far east or west of the start the player is, in meters. |
| 2026-12-08 | Regions: the world is divided into named regions about every 500 m (± up to 80 m), each with a name and an area (e.g. "Blackwood", "Beyond the Woods"), shown at the top middle when entering one (placeholder names). |
| 2026-12-08 | Items taken from loot show a "+N Name" line rising from where they came from, which stops, holds and fades. |
| 2026-12-08 | Mesas of different tiers whose tops are level keep at least three empty columns between them, so they never read as one continuous shelf. |
| 2026-12-09 | Guns, firing: hold left to keep firing. Bullets fly through one-way platform tops from the side and from below (hitting them only coming down from above, like the player) and stop at walls and ground. Shots only reach what's in view or just outside it. Each shot ejects a casing, puffs grey smoke along the shot (it drifts on, growing until it vanishes) with a yellow muzzle glow and white sparks; heavy firing builds a grey smoke haze, like the blood haze. Bullet impacts throw sparks and dirt mostly back toward the shooter (about 70/30). |
| 2026-12-09 | Guns, accuracy and ammo: spread widens with movement, in the air and with each shot (recovering over time), and narrows while aiming. The Revolver holds 6 rounds, fired from the ammo in the backpack; it reloads with both hands on R or by itself when empty. While shooting or aiming a reticle replaces the cursor: a centre dot and a ring sized by the current spread (faintly filled), whose ring shows the loaded rounds (spent ones dim). Resolves "whether aiming a gun switches to a crosshair". |
| 2026-12-09 | Gun sounds: a gunshot; a click on starting to aim and on reloading; a bullet whoosh on every shot; bullets hitting terrain thud. |
| 2026-12-09 | Swapping weapons is one motion: putting one away and drawing the next in the same reach. While aiming a gun, clicks never loot. Clicking an empty bush or crate does nothing (no empty window). Every looted item shows its "+N Name" line, gems included. |
| 2026-12-09 | Health regenerates out of combat: 1 HP a second, starting 5 s after the player last took a hit, swung or landed a blow, or had an enemy after him. |
| 2026-12-09 | The player starts with the Iron Sword, Buckler and Revolver on quick belt slots 1–3 (none drawn), not in the backpack. Replaces "an empty belt" (2026-12-07). |
| 2026-12-10 | World-space UI (enemy names and health bars, damage numbers, XP popups, "+N Name" lines) always draws over the screen overlays (haze, rain, vignette, colour filter, film grain, screen blood) and isn't darkened by night or weather; it stays under the HUD, tooltips and the reticle. |
| 2026-12-10 | The player gets bloodier only from his own wounds or from blows landed near him (within about a sword's reach); hitting enemies from afar, e.g. with a gun, doesn't bloody him. |
| 2026-12-10 | Bandit gunners: about 20% of bandits carry a revolver. They keep their distance (about 320–520 px), shoot short bursts when they have a clear line to the player, miss fairly often and reload after 6. Half are ranged only: if the player gets close they back off and keep firing from the hip. The other half are hybrids: they switch to a sword up close and back to the revolver at range. |
| 2026-12-10 | Damage numbers for blows the player takes come off his own body (thrown away from the attacker), like those on enemies. |
| 2026-12-10 | Regions come about every 150 m (± about 25 m), replacing about every 500 m (2026-12-08). |
| 2026-12-10 | Each level-up adds 20 max health for good (on top of the full heal and skill points). |
| 2026-12-10 | The minimap always shows the full width around the player; unexplored ground is no longer blacked out at the sides. |
| 2026-12-10 | Enemy groups that were wiped out respawn at their spot once the player has stayed well away (off screen) for about 90 s; never in sight. Areas he cleared or died in are populated again when he comes back. |
| 2026-12-10 | Melee enemies on a ledge too tall to follow the player down sometimes get brave and leap down to him. |
| 2026-12-10 | Landing a stomp springs the player back up a little (squash, stretch and a small hop), more the stronger the stomp. |
| 2026-12-10 | Blood on the player starts fading about 12 s after he is out of combat and is gone in about a minute (replaces 25 s and about 2.5 minutes). Heavy shooting in one place builds a visible grey smoke haze. The time tooltip shows the hour only, with the weather under it. |
| 2026-12-10 | Reverses the 2026-12-10 stomp hop: landing a stomp doesn't lift the player off the ground. His body squashes down and springs back up (a visual spring only), bouncier the stronger the stomp. |
| 2026-12-10 | HUD layout: the quick belt can't be moved and stays at the bottom middle of the screen; the minimap group can't be moved and stays at the top right. Other panels keep their place relative to the nearest screen edges when the resolution or aspect ratio changes (a panel moved to the right side stays on the right). |
| 2026-12-10 | Low-health heartbeat: below 20 health the screen pulses red at the edges in a double heartbeat, with a heartbeat sound loud enough to carry over the music, faster and stronger the closer to death. It stops at 20 health or more, or on death. |
| 2026-12-14 | Bullets fly through one-way tops (mesas, crates) unless fired down onto them from clearly above (the gun more than about 64 px above the top); from about level with a top, or a little above it, shots pass through. |
| 2026-12-14 | A stomp jolts its surroundings: nearby bushes wobble, coins and hearts on the ground hop, and corpses bounce, more the closer and the stronger the stomp. |
| 2026-12-14 | Hit or shot while walking or running on the ground, the player isn't knocked back but slowed for the knockback's duration (more for stronger hits); standing still or in the air he's still knocked back. |
| 2026-12-14 | A killing shot only takes an enemy's head off if it hit the head; melee kills keep their usual chance on any blow. |
| 2026-12-14 | Crystal hearts heal the player. Dead enemies drop one only while he is hurt: 30%, up to 45% the lower his health; for now only the medium heart, worth +20 health. Hearts glow red, sparkle, give off a few rising motes and rock gently; they vanish after about 30 s with a flicker, and are left lying while his health is full. Collecting one shows "+20 HP", bursts like a coin over a red glow, and gives him a red level-up glow (no screen hue). |
| 2026-12-14 | Slopes and uneven ground don't slow characters down: walking and running cover the same ground sideways as on the flat, uphill and downhill. |
| 2026-12-14 | The world streams in segments: about three are loaded around the player, plus the starting area; the rest unload. When an area loads again, its terrain is the same; coins collected there stay gone; coins dropped there stay; looted bushes and crates stay looted; and its bandit camps keep their losses until the 90 s respawn rule refills them. Survivors return to camp at full health. Hearts, corpses, blood and fading effects are not kept. |

| 2026-12-14 | **Death leads to Nav** (replaces "respawns at the start point", 2026-12-08). When the player dies, his soul wakes in Nav, a ghostly version of the world, at the start of the region he died in, and must fly back to his body. Reaching it, he gets up where he fell with full health, keeping his level, XP and items. The souls of the enemies he killed since his last crossing wait near where they died and hunt him. If they drag him all the way down, the run is lost and a new world starts. |
| 2026-12-14 | Nav's look and rules: always midday, no weather, no HUD; the living show as faint, still shadows; a pointer and distance lead to the body; Nav has its own soundtrack ("Spectral Ritual"). Coming back, the world fades in from Nav's blue to its own colours. |
| 2026-12-15 | Nav, being held: the dead grab his feet and drag him down, slowing him (one soul already slows him a lot, more slow him further). He breaks free by tapping Space (the struggle ring fills with each tap and empties faster the more souls hold on); at most five souls count, however many hold on, so the ring can always be beaten. The Nav dash is removed. |
| 2026-12-15 | Nav, the dead: relentless once they notice him; they aim at his feet only, sometimes leading ahead of him or cutting across his path, and now and then burst at him in a sudden rush. Reaching for him (lunging, bursting, closing in) they stretch their arms out just over their heads at a slightly random angle; holding on, their hands are on his ankles with arms stretched, and they face him. |
| 2026-12-15 | Nav, feedback: held, the screen jitters, and each soul's first grab sends a pulse; the ring reads "The dead have you!" (white) over "Tap Space to try and break free.", the second line, the edge arrow and the distance turning from light blue to grey the longer he is held (blue again once free). Breaking free: a bright flash, a big pulse, a soft wide glow, a white flash on his soul, faint turning rays behind him, bokeh and motes swept off by Nav's current, and a few slowing flips from a curled pose; if he was dragged low, he is eased back up toward mid-height. |
| 2026-12-15 | Nav, atmosphere: his and the dead souls' trails (smoke that slows, grows, lingers and is swept away; motes swept by Nav's current); a distant, slightly low scream echoes every so often; his body glows and pulses, with very faint slowly turning rays, a slight lens flare, and bokeh and motes drifting off with the current. The soul unfolds from the corpse's pose as the screen fades in; after moving he drifts back upright slowly. Nav's subtitle is "Realm of the wandering dead"; its intro clears as soon as the dead grab him. |
| 2026-12-15 | Lost in Nav: once he has been dragged down and the screen is black, "Lost in Nav" / "The dead dragged your soul into the dark." shows large and centred, with "Press any key to start over." below; the new run starts on a key press. The music is gone and at normal pitch before the world fades back in (also on returning to the body). |
| 2026-12-15 | HUD and feedback: the part of a health bar just lost shows light red (pink) with a white emboss, for enemies and the player; the player's bars move at the enemy bars' pace. XP is yellowish-gold (the bar, its gain and the "+XP" popups). Enemy health bars have rounded corners and are slightly wider. Tooltips (items, weather and time) are near-black, slightly see-through. The sword trail is a little fainter. |
| 2026-12-15 | Stomp dust varies in opacity (some puffs much fainter), and the cloud from a big stomp is smaller (reaches about three quarters of its old size). |
| 2026-12-15 | Bandit gunners: about 35% of bandits carry a revolver (was 20%). Ranged-only gunners get away before he reaches them: when he comes close or rushes in, they turn their back, lower the gun and run (reloading as they go), then turn to shoot again; they back off while shooting given the room, hopping onto boxes and ledges behind them. Gunners keep each way of moving for a short random while before changing, so they don't flicker between chasing and kiting. |
| 2026-12-16 | Food is a new item type (common). First foods: cranberries and blueberries; the player starts with some in the backpack. Food stacks and can go on the quick belt. |
| 2026-12-16 | Eating: double-click food (backpack or quick belt) or press its quick belt key. The character takes it from a hip pouch with a free hand and stuffs it in his mouth; it restores health (berries: 10), with the heart pickup's heal glow and "+N HP" number. |
| 2026-12-16 | Usable items have a cooldown, shown on their slot as a semi-transparent cover whose top edge sweeps from the top of the icon to the bottom as it runs out. Foods share one cooldown (berries: 4 s); a gun's covers its wait between shots and its reload. |

## Inherited from the 3D project

These decisions were made for the 3D game (`strannik-2`) before the 2D project existed. They still apply here **except where the 2D docs say otherwise** (3D-only items such as camera views, low-poly art, Blender pipeline and FOV punch are superseded).

| Date | Decision |
|---|---|
| 2026-10-30 | Project started in Godot 4.4; this doc created. |
| 2026-10-30 | Alternating pacing (horror exploration ↔ bullet-storm combat). |
| 2026-10-30 | Over-the-shoulder third-person camera with aim mode. |
| 2026-10-30 | Progression: XP/levels + skill tree + loot + folklore boons. |
| 2026-10-30 | Renderer switched from GL Compatibility to Forward+. |
| 2026-10-30 | Setting blends mythic medieval, 19th-century and post-Soviet/early-industrial eras. |
| 2026-10-30 | Protagonist: the Strannik, a nameless wanderer. |
| 2026-10-30 | World: hubs/regions, seamless chunk-streamed open world, partly procedural. |
| 2026-10-30 | Gods favor/wrath system: offerings and actions build favor; shrine destruction etc. builds wrath → curse → minions → god boss. |
| 2026-10-30 | Combat: guns + melee + possible shield + folk magic; limited-fuel jetpack for traversal. |
| 2026-10-30 | Inventory: equipment slots + WoW-style bags + hub stashes. |
| 2026-10-30 | Input: mouse/keyboard first, via Input Map actions. |
| 2026-10-30 | Art: painterly low-poly with detailed grungy textures. |
| 2026-11-02 | Pantheon of 7 gods; data-driven, scalable god system; web of relationships; omens + menu; passive + active boons. Details in `factions.md`. |
| 2026-11-02 | Defeated gods are destroyed permanently (perma-boon + Church favor); Church is a rival to the old gods; standing decays slightly; boons stack. |
| 2026-11-03 | Assets imported as `.blend` files directly (not glTF exports), one asset per file. |
| 2026-11-03 | Git LFS for binary assets. |
| 2026-11-03 | Camera passes through and fades props; crosshair focus with outline + name tooltip for interactables. |
| 2026-11-03 | Stalker packs as first enemy; sword + pistol on number-key slots; blood droplets + decals via `Gore` autoload. |
| 2026-11-04 | Enemies take cover behind trees when shot at; per-weapon ragdoll knockback; blood painted on bodies; lingering volumetric gun smoke. |
| 2026-11-04 | Under fire, enemies randomly alternate between hiding and fleeing; enemies bark data-driven lines when hit or shot at. |
| 2026-11-04 | XP on kills (+50 per stalker) with popup; red damage numbers; enemy size and animation variation; pistol casings; grey smoke. |
| 2026-11-04 | Enemies path on a runtime-baked navmesh with RVO avoidance; characters collide with trunks, not the full tree hulls; gun smoke made thinner and shorter-lived. |
| 2026-11-04 | Enemy footstep dust; lootable-looking corpses with name tooltip ("Peasant"); gold coin drops with auto-collect; crates 1.5× bigger; steel casings. |
| 2026-11-04 | Pickups collect instantly with a flash; blue gems (10% per enemy); pickups are `PickupDefinition` data; enemies respawn out of view to keep the test level stocked. |
| 2026-11-04 | Game runs at 1.15× speed; player footstep dust; pickup popups; glass gems. |
| 2026-11-04 | Moving fog/cloud effects tried and dropped; gibs on hits; headshots (instant kill, 250 XP, extra gore, bigger throw); gems 1.5× bigger. |
| 2026-11-11 | Vision update: 3D platformer; third- and first-person views; art is low-poly cartoon-esque but dark and grimy (ref: *American McGee's Alice*); themes add industrialization, pollution and Orthodox Christianity; pacing alternates exploration/resource gathering/survival with bullet-storm combat; combat intense, impactful, visceral; world semi-random, semi-destructible and alive (growth, decay, unpredictability). |
| 2026-11-11 | Story: the Strannik is a deserter (former high-ranking officer) who learned a dark secret (TBD), returned to find his village burned, and searches for his family. |
| 2026-11-11 | Faction system: gods are factions alongside others; factions are neutral by default and hostile at bad standing. |
| 2026-11-11 | Sandbox goal: Morrowind-style open world where the main quest and free exploration/gathering are equally rewarding. |
| 2026-11-17 | Docs restructured: design docs per system in `docs/design/` (user approval required to edit), implementation notes in `docs/tech/` (agents keep in sync with code), milestone status in `docs/roadmap.md`. Gods doc broadened into `factions.md`. |
| 2026-11-17 | Stalkers are armed with a gun or a sword. Gunners keep stalking/cover behaviour and shoot (singles/bursts, reload after 8); sword-wielders charge. The player has health and respawns at the level start after dying. |
