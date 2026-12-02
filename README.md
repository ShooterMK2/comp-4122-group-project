# COMP4122 Group Project

## Pending work

## 1. Foundation and Open Decisions

- [x] Define base damage and the damage formula () - Lok
- [x] Decide whether special grids are random or fixed ()
- [x] Decide the boss ultimate interval ()
- [x] Decide whether levels exist (levels: yes, light run XP)
- [x] Create the autoload singleton for run state ()

## 2. Core Battle System

- [x] Build the battle state machine: player turn, enemy turn, resolve, end — Jimmy
- [x] Build the casting board and grid data structure — Jimmy
- [x] Implement the element system and weakness table ()
- [x] Implement damage multiplier modification ()
- [x] Implement special grids on the board ()
- [x] Implement turn order based on the Speed stat — Jimmy
- [x] Build the status effect framework: duration, stacking, removal ()
- [x] Implement knock-down (Break): weakness hits, skip 2 actions, ×2.45 damage - Lok
- [x] Add win/lose conditions and a result screen ()

## 3. Spells and Fragments

- [ ] Add more spells ()
- [ ] Run a spell balance pass ()

## 4. Player Systems

- [x] Implement base stats: HP, damage multipliers, DEF, Speed () - Lok
- [x] Implement the charging gauge () - Lok
- [x] Implement FEVER mode: trigger, duration, effects () - Lok
- [x] Implement the character ultimate (selectable ultimates; Overdrive = original charge damage burst)
- [x] Implement levels/progression (run Lv 1–120, battle+milestone XP, guaranteed HP + 2 random ATK/DEF/SPD + 1-of-3 non-stat pick; terrain minor pools; overlevel soft gap ~18; level HUD deferred) 

## 5. Enemy and Boss AI

- [x] Build the enemy base class and stats ()
- [x] Implement minion AI with fixed damage ()
- [x] Add minion effects **[?]**
- [x] Implement elite AI: Noble Knight + Soldiers (charge/ult insert, ally buffs)
- [x] Show enemy intent (telegraphing) — Jimmy
- [x] Implement boss AI built on the elite framework (Inferno Being)
- [x] Add boss ultimate spells on the set interval ()
- [x] Add the boss ability to ban grids on the board ()
- [x] Add boss mid-battle terrain mutation ()
- [x] Add more enemies (30 minors by primary terrain + Human Bandit + elite/boss pack)
- [x] Replace elite/boss Wooden Dummy placeholders with real encounters

## 6. Equipment, Inventory and Economy

- [x] Implement armour (player stat modifiers)
- [x] Build the backpack/inventory system ()
- [x] Implement equip/unequip logic with stat recalculation ()
- [x] Implement consumables (use anytime; next-battle modifiers)
- [x] Let inventory affect stats / story flags / gold APIs
- [x] Gold economy APIs (start at 0; income/shop sinks later)

## 7. Exploration and Run Flow

- [x] Generate the node-based map ()
- [x] Add battle nodes with scaling difficulty (terrain pools, Lv bands ≤20)
- [x] Add elite battle nodes (tagged `8_0`; Noble Knight + Soldiers)
- [x] Add the boss node (tagged `12_0`; Inferno Being; Zone Cleared + zone XP on win)
- [ ] Add shop nodes ()
- [x] Add treasure nodes ()
- [x] Add event nodes with choices and outcomes ()
- [ ] Implement save/load and run resume ()

## 8. Terrain **[?]**

- [x] Implement the terrain system **[?]** - Lok
- [x] Add terrain buffs/debuffs to specific elements **[?]** - Lok
- [x] Primary (map) + Secondary (per node) battle terrain; player-only kits; Low/Med/High 10/25/45%

## 9. UI ()

- [ ] Explore background
- [ ] Battle background
- [ ] Battle HUD: HP, timer, gauge, fragments
- [ ] Node descriptions
- [ ] Story presentation
- [ ] Dialogue system, if used
- [ ] Event node UI: choices and buttons
- [ ] Shop UI
- [x] Inventory/backpack UI
- [x] Main menu (New Game, Quit)
- [ ] Pause and settings

## 10. Art, Animation and Audio ()

- [ ] Player character art
- [ ] Enemy art
- [x] Item art (starter inventory icons)
- [x] Spell icons (shared spell glyph)
- [ ] Character animations
- [ ] Attack action animations
- [ ] Spell animations and FX
- [ ] Enemy action animations
- [ ] Status and state-change FX
- [ ] UI animations
- [ ] Sound effects and music

This repository contains a Godot 4 prototype for a turn-based, elemental
spell-casting game. Players build spells by placing rotatable fragments on a
casting board, match the board against spell patterns, and resolve the
resulting attacks and status effects against a group of enemies.

The project is a playable combat and run prototype: an exploration map,
inventory, a player card, and a battle scene wired to `RunState`.

## Requirements

- [Godot 4.7](https://godotengine.org/)
- A local clone of this repository

The project uses the Godot **GL Compatibility** renderer and is configured for
a 1280 x 720 viewport.

## Running the prototype

1. Open Godot.
2. Select **Import** and choose the repository folder.
3. Open `project.godot`.
4. Press **F5** to run the project (main menu).

The project entry point is:

```text
res://scenes/ui/main_menu.tscn
```

**New Game** calls `RunState.reset_run()` and opens the exploration map.
**Quit** leaves the game. Enter starts a run. Esc quits.

Flow: main menu → **Inventory** on the map (use consumables anytime; battle-bound effects
queue for the next fight) → battle node →
`res://scenes/battle/level_battle.tscn`. `BattleController`
(`scripts/battle/new/battle_controller.gd`) builds the fight from `RunState`
through `BattleSetup`. After victory or defeat, **Return to Map** writes run
HP back and clears pending item modifiers. Level-up choices that are still
waiting open before the scene changes.

### Run state and inventory

Autoload `RunState` (`scripts/run/run_state.gd`) holds gold (starts at 0),
equipment loadout (Weapon / Armour / Alt Armour / Accessory), owned items,
spell bag + spell deck (cap `RunConfig.SPELL_DECK_SIZE`, 30), fragment bag and
fragment deck (size 12), pending next-battle modifiers, equipped ultimate, map
progress, and **run leveling** (Lv 1–120).

**Leveling (locked):**
- XP from battle wins, map milestones, and **zone-clear bonus** (granted when winning the final Boss node — no Zone Exit button).
- Each level-up: **guaranteed MAX HP** + **2 random** of ATK / DEF / SPD (distinct), then pick **1 of 3** non-stat rewards. Grants follow `BattleBalance` curve deltas. The combat power budget is 60% level, 25% gear, and 15% consumables.
- Zone 1 **minor** battles roll 2–3 enemies from the node’s **primary terrain pool** (duplicates allowed). Levels follow terrain bands (None 1–4 … Volcano 16–20).
- Elite (`8_0` / event): **The Noble Knight** + Soldiers I–III (Desert band); Boss (`12_0`): **The Inferno Being** (Volcano band). Flat gold on elite/boss win (+40 / +100). Karma Fight uses **Human Bandit**.
- Overlevel soft combat penalty (deal less / take more); harsh around **gap 18**.

- Inventory UI: `scenes/run/inventory_screen.tscn`
- Level-up modal: `scripts/run/ui/level_up_modal.gd`
- Starter content: `scripts/content/items/starter_content.gd`
- Minor enemies: `scripts/content/enemies/minor_enemy_library.gd`
- Elite / boss: `scripts/content/enemies/elite_boss_library.gd`
- Zone encounters: `scripts/content/encounters/zone_encounters.gd`
- Ultimates: `scripts/content/ultimates/ultimate_library.gd` — own several; equip from the exploration **Player Card** only (not Inventory). Battle button uses the active skill (`Overdrive` = original charge-scaled damage burst).
- Player Card: map icon → `scripts/run/ui/player_card_overlay.gd` — HP/Lv/XP/stats/gear/ultimate; Details expands breakdown, start shield, pending modifiers.
- Battle draws fragments from the fragment deck only (reshuffle discard when empty).
- Stats display as `ATK = total (base + [equip] + {item} + <level>)` via `StatCalculator`.
- Numeric formulas: `docs/battle_balance_model.md` and `battle.md`.

The map is a 13-layer node graph. Terrain bands run Woods (`None`), Snow,
Forest, Desert, then Volcano. Node types are Battle, Event, Treasure, and
Trade. Treasure and Trade grant milestone XP. Events use
`scripts/exploration/event_database.gd`. Morality at −2 or lower queues a
karma fight.

## Battle UI

The battle UI is split into reusable scenes under `res://scenes/battle/ui/`.
`level_battle.tscn` instances them and attaches `BattleController`.

- `element_chip.tscn` — an elemental weakness/strength chip.
- `combatant_panel.tscn` — player or enemy combatant presentation.
- `spell_card.tscn` — a spell card with its shape grid.
- `battlefield.tscn` — the player panel and enemy layout.
- `spell_zone.tscn` — the scrollable spell-card area.
- `target_detail.tscn` — scrollable target and spell information.
- `battle_io.tscn` — the fragments, casting board, spell area, and casting
  controls.
- `result_overlay.tscn` and `log_console.tscn` — result and battle-log
  overlays.
- `deadlock_overlay.tscn` — Backlash and Fizzle. The live scene uses
  `scripts/battle/new/deadlock_overlay.gd`.

`battle_io.gd` coordinates the two UI periods without owning battle rules.
**CHANTING** shows the fragment and board areas. **CASTING** shows the
target-detail sidebar and enables dropping a spell onto an enemy. It emits
`cast_pressed` and `end_turn_pressed`. There is no Reset button; a filled
board is cleared through a deadlock choice or by casting.

The corresponding presentation scripts are in `scripts/battle/ui_scene/`.
They update existing scene nodes and emit input signals. Gameplay rules stay
in `BattleSession` and the battle systems.

## How to play

Combat runs in rounds. Every living combatant acts once per round, ordered by
effective Speed from highest to lowest. Speed ties go to the player, then the
lower enemy slot. The remaining order is re-sorted after every spell and every
action, so Speed changes from status effects take effect immediately.

```text
Temporary Speed = ceil(Base Speed × temporary Speed multiplier)

Effective Speed =
    Temporary Speed
    × max(1 - Chill stacks × 0.25, 0.50)
    × Slow multiplier (0.70 if Slow is active, else 1.00)
    × terrain Speed multiplier
```

On the player's turn (`BattleFlow` phase `CHANTING`, then `CASTING`):

1. Special board tiles age. A tile that is not matched lasts 5 player turns,
   including the turn it appeared, and is removed when the next turn's advance
   reaches age 5. Temporary ATK, DEF, and SPD tile effects tick down.
2. Draw a hand of 4 fragments from the fragment deck, reduced by any Overload
   debt.
3. Place fragments on the 10 x 10 casting board and rotate them to fit. Locked
   cells block placement.
4. The board highlights matches. Bright frames are spells that will form, and
   a star marks the strongest. Right-click a frame to disable that auto match.
   Draw a shape on the board and double-click to lock it. Tab or the mouse
   wheel cycles the spells that fit a manual selection.
5. Press **Cast**. The phase switches to **CASTING**. Drag a spell card onto
   a target, or select a card and double-click it. Esc deselects the card.
   Self-targeting spells do not need an enemy.
6. Press **End Turn**. Remaining occupied tiles resolve as one basic attack,
   then end-of-turn effects run. Unmatched tiles stay on the board between
   turns. The basic attack uses `0.25` base damage per occupied tile,
   expressed as a fraction of a medium hit.

If no fragment has been placed this turn and no hand fragment fits the board in
any rotation, a deadlock overlay offers **Backlash** and **Fizzle**. Backlash
costs HP, clears the board, deals basic tile damage, and ends the turn. Its
cost and minimum remaining HP are configured in
`scripts/battle/data/battle_config.gd`. Fizzle clears the board for free
without dealing damage and also ends the turn.

Enemy actions are authored skills resolved by `SkillResolver`. They do not use
the casting board. `EnemyScriptedAi` picks the intent, and the battlefield
shows the skill name before it lands. Frozen enemies skip their action and
lose 1 Freeze. Broken enemies skip their action and spend 1 Break stack, for
2 skips total (`BattleConfig.BREAK_TURNS`). `CONFIRM_ENEMY_ACTIONS` in
`battle_config.gd` is false, so the live
fight does not pause for a Continue prompt.

### Elements

The available tile elements are Fire, Ice, Earth, Wind, Lightning, Dark,
Universal, and Empty. Universal tiles can satisfy elemental requirements
according to the matching rules. `DemoSpellLibrary` builds the player spell
list (several patterns per element). The starter deck comes from
`starter_ids()`.

### Status effects

The battle systems currently model Burn, Chill, Freeze, Decay, Corruption,
Tailwind, and Conductive, with Fortify represented as Shield. Ailments (Shock,
Slow, Poison, Scorch, Weaken) are tracked separately in `AilmentSystem`. Burn
deals damage at the end of the affected unit's turn and can trigger Detonate.
Chill reduces effective Speed by 0.25 per stack, down to 0.50 of base Speed,
and loses one stack at the end of the unit's turn. Three Chill converts to one
Freeze; Freeze skips an enemy action and loses one stack on each skipped
action. Shatter consumes Freeze on a damaging Fire, Earth, or Wind spell for
bonus damage. Break is a separate counter: a weakness hit fills it (3–5 hits
for a minor, 6–9 for elite and boss). At the threshold the enemy is Broken
for 2 skipped actions. Each skip spends 1 stack, and the hit counter resets
when the last stack is spent. Spells, the basic attack, splash, direct status
damage, and Crowd Control deal ×2.45 to a Broken target. Enemy Attack skills
do not use that multiplier. Fortify adds its configured Shield amount without
a max-HP cap.
Shield reduces one normal incoming attack by 40%, then consumes exactly 1
Shield. Smite spends the required Shield and adds its configured
damage per point. Tailwind adds a bonus to the next eligible damaging
core-element spell, while Conductive adds Lightning damage and recalculates
half-strength splash damage independently for adjacent enemies. Overload draws
extra fragments immediately and adds a next-turn hand-size penalty. Decay
deals end-of-turn damage and converts to Corruption. Corruption triggers
damage before an enemy acts and restores player HP through life steal. The
numeric values and thresholds come from `scripts/battle/data/battle_config.gd`
and the current spell definitions. DoT anchors scale with `P(L) / P(1)`.

## Controls

- **Left-click a fragment**: select or deselect it.
- **Drag a fragment onto the board**: preview and place it.
- **Left-click a board cell**: place the selected fragment with that cell as
  its anchor.
- **R**: rotate the selected fragment clockwise.
- **Right-click a fragment**: rotate it clockwise.
- **Right-click a highlighted match**: disable that auto match.
- **Draw a shape, then double-click**: lock that selection as a spell.
- **Tab** or **mouse wheel**: cycle spells that fit the current manual
  selection.
- **Cast**: leave chanting and enter the casting phase.
- **Drag a spell card onto an enemy**: cast that queued spell at the enemy.
- **Double-click a selected spell card**: cast it at the current target.
- **Esc**: deselect the current spell card.
- **Left-click an enemy**: select that enemy as the current target.
- **End Turn**: resolve the basic board attack and finish the player turn.
- **Return to Map**: leave the battle after victory or defeat.

## Project layout

The project is organized by responsibility. Godot `.uid` files and imported
`.import` files are generated metadata paired with their source files and are
not listed individually below.

```text
.
├── .vscode/
│   └── settings.json                 # Workspace settings
├── addons/
│   └── godot_mcp/                    # Godot MCP editor integration
│       ├── plugin.cfg                # Add-on metadata
│       ├── plugin.gd                 # Add-on entry point
│       ├── mcp_client.gd             # MCP connection client
│       ├── tool_executor.gd          # Executes MCP tools
│       ├── runtime/
│       │   └── mcp_runtime.gd        # Runtime MCP support
│       ├── tools/                    # Editor automation tool handlers
│       └── utils/                    # MCP logging, paths, and data helpers
├── assets/                           # Tiles, spell icons, inventory UI, stat icons
│   ├── audio/
│   ├── enemies/
│   ├── icons/
│   ├── textures/tiles/               # Element tile textures
│   └── ui/
├── docs/
│   └── battle_balance_model.md       # Level curves and damage core
├── scenes/
│   ├── ui/
│   │   └── main_menu.tscn            # Project entry scene
│   ├── exploration/
│   │   ├── exploration_scene.tscn    # Map + inventory, opened by New Game
│   │   ├── event_scene.tscn
│   │   └── map_node.tscn
│   ├── run/
│   │   ├── inventory_screen.tscn
│   │   └── player_card_overlay.tscn
│   └── battle/
│       ├── level_battle.tscn         # Battle scene the map loads
│       └── ui/                       # Reusable battle UI scenes
├── scripts/
│   ├── run/                          # RunState, inventory, decks, gold, leveling
│   │   ├── run_state.gd              # Autoload
│   │   ├── run_config.gd
│   │   ├── battle_balance.gd
│   │   └── ui/
│   ├── battle/
│   │   ├── new/                      # Controller, session, flow, setup, outcome
│   │   ├── systems/                  # Damage, matching, turns, skills, statuses
│   │   ├── models/
│   │   ├── data/
│   │   ├── terrain/
│   │   └── ui_scene/
│   ├── content/
│   │   ├── spells/demo_spell_library.gd
│   │   ├── fragments/fragment_library.gd
│   │   ├── enemies/                  # Minor, elite, and boss libraries
│   │   ├── items/
│   │   ├── skills/enemy_skill_library.gd
│   │   ├── ultimates/ultimate_library.gd
│   │   └── encounters/zone_encounters.gd
│   ├── exploration/
│   ├── ui/
│   │   └── main_menu.gd              # Entry menu: New Game, Quit
│   ├── debug/                        # Balance harness
│   └── shared/
├── battle.md                         # Current battle mechanics
├── icon.svg
├── project.godot
└── README.md
```

Generated Godot editor data in `.godot/` is local project state and is not
source code.

## Asset access and texture loading

Godot assets are addressed with project-relative `res://` paths. The code
centralizes texture lookup instead of hard-coding texture assignments in every
UI control.

### Element tile textures

`scripts/shared/elements.gd` owns the element-to-texture mapping. Its
`TILE_DIRS` includes `res://assets/texture/tiles/` and
`res://assets/textures/tiles/`, and `TILE_ALIASES` maps element enum values to
filenames such as `tile_fire.png`, `tile_ice.png`, and
`tile_universal.png`. `Elements.texture_of(element)` validates the element,
searches the configured tile directories and extensions, and returns a
`Texture2D` loaded with Godot's `load(path)`.

The tile UI calls this helper whenever it displays a tile:

```gdscript
var tex: Texture2D = Elements.texture_of(element)
```

Board and hand UI under `scripts/battle/ui_scene/` use this helper for tiles.
Adding a new elemental texture requires updating the element metadata and
placing the corresponding file in the configured asset directory.

### Character and enemy artwork

`scripts/shared/asset_lookup.gd` provides `AssetLookup.character(art_name)`. It
searches the directories listed in `CHARACTER_DIRS`, tries the extensions in
`EXTENSIONS` (`png` and `webp`), and returns the first matching texture.
Combatant panels in `scripts/battle/ui_scene/` use this helper for art names.
If no file is found, the view uses a configured placeholder color instead.

The art name comes from data definitions. For example,
`scripts/battle/data/battle_config.gd` contains the current player and
wooden-dummy art identifiers. Keep those identifiers consistent with the
filename in an asset directory searched by `AssetLookup`. Map fights use the
enemy libraries in `scripts/content/enemies/`.

### Adding a new asset

1. Put the image in the appropriate `assets/` subdirectory.
2. Update `scripts/shared/elements.gd` for a new tile element, or update
   `AssetLookup.CHARACTER_DIRS` in `scripts/shared/asset_lookup.gd` when adding
   a new character-art directory.
3. Update the relevant data definition with the asset identifier.
4. Let Godot import the file, then run the battle scene and verify the UI.

## Battle architecture

Rules stay off the scene tree. UI scripts present state and emit input.

```text
Exploration writes RunState.pending_*
  → level_battle.tscn (BattleController)
    → BattleSetup builds a BattleSession from RunState and ZoneEncounters
    → BattleFlow gates input
    → BattleSession runs the rules
    → UI redraws
```

`BattleFlow` phases are `SETUP`, `ENEMY_TURN`, `CHANTING`, `CASTING`,
`DEADLOCK`, and `ENDED`. The controller asks `can_place()`, `can_cast_spell()`,
and the other predicates before accepting input.

`BattleSession` holds the board, this fight's fragment deck (`TurnDeck`), the
spell queue, and calls `SpellResolver`, `TurnResolver`, and
`TurnOrderSystem`. It has no nodes. `BattleSetup` copies the player from
`RunState.snapshot()` (stats, gear, level bonuses, pending consumables), keeps
current run HP, and builds enemies from `ZoneEncounters`. `BattleOutcome`
writes HP, XP, gold, and zone-clear state back to `RunState`.

### Implemented gameplay systems

#### `scripts/battle/systems/damage_calculator.gd`

Player spells and the basic board attack go through
`BattleBalance.core_damage`:

```text
P(L) = 10 × ((L + 10) / 11) ^ 1.1
base = C × P(L) × ATK / ATK_ref(L)
```

Spell role `C` is the authored base divided by 5 (`C = spell_base / 5`). A
base of 5 is one medium hit (`C = 1.00`). Pattern cell count sets charge, not
this coefficient. The spell then applies ATK, terrain,
ultimate, and element-spell multipliers. The shared receive path applies
defence, element, random (`0.90`–`1.15`), Weaken, overlevel, damage taken, a
flat effect bonus, then Broken. Broken multiplies the result by `2.45`.
Tailwind, Shatter, Conductive, Detonate, and Smite are flat bonuses.
`BattleConfig.SPELL_ATTACK_FACTOR` (`0.40`) is kept for debug; live spells use
the role coefficient. Direct status damage uses its configured base amount and
Broken, and bypasses Shield when `DOT_IGNORES_SHIELD` is enabled. The spell
other-multiplier is 100%. Terrain kits use Low 10%, Medium 25%, and High 45%. Enemy weaknesses
apply a 175% multiplier, strengths apply 65%, and unmatched elements use 100%.
Chill is not a damage modifier; it reduces effective Speed in
`turn_order_system.gd`.

#### `scripts/battle/systems/skill_resolver.gd`

Resolves enemy skills. Attack skills use the same `C × P(L)` core, with tier
coefficients Very Light 0.25, Light 0.50, Medium 1.00, Heavy 1.75, and Very
Heavy 2.50, then defence, Weaken, overlevel, and random. Terrain attack
bonuses do not apply to enemy skills.

#### `scripts/battle/systems/enemy_scripted_ai.gd` and `enemy_intent_system.gd`

Select the skill an enemy will use. The battlefield shows that name, and
`turn_resolver.gd` executes it through `SkillResolver`.

#### `scripts/battle/systems/fragment_generator.gd`

Builds random fragments from shape and element pools. The live fight does not
call it. `TurnDeck` draws the hand from the run fragment deck.

#### `scripts/battle/systems/spell_matcher.gd`

Scans the casting board for spell patterns. It tests possible anchors,
compares occupied cells and element requirements, accounts for Universal
tiles, and returns all valid matches so the player can choose which match to
consume. `match_selection` checks a hand-drawn set of cells.

#### `scripts/battle/systems/spell_resolver.gd`

Resolves queued player spells and the filled-board basic attack. It handles
base damage, Tailwind, Shatter, Conductive, Detonate, Smite, status
application, Conductive splash, shields, and combat logging. Shield has no
max-HP cap, reduces one normal incoming attack by 40%, and consumes exactly
one Shield. Its preview function duplicates the battle state so the UI can
show projected results without mutating the real encounter.

#### `scripts/battle/systems/status_system.gd` and `ailment_system.gd`

Shared status operations: describing a combatant's statuses, dealing direct
damage that can bypass shields when configured, applying stacks, and
processing threshold conversions such as Chill to Freeze and Decay to
Corruption. Ailments cover Shock, Slow, Poison, Scorch, and Weaken.

#### `scripts/battle/systems/turn_order_system.gd`

Builds and refreshes round order from effective Speed, with player and lower
enemy-slot tie breaking. It tracks pending and acted actors and re-sorts after
spells and actions.

#### `scripts/battle/systems/turn_resolver.gd`

Applies end-of-turn Burn, Decay, and Chill behavior and runs one living
enemy's action. Frozen enemies skip their action; otherwise the selected enemy
skill, Corruption trigger, life steal, and end-of-turn effects are processed.

#### `scripts/battle/systems/ultimate_resolver.gd`

Resolves the equipped ultimate. Overdrive is the charge-scaled damage burst.
The battle button is available during chanting once charge is high enough.

#### `scripts/battle/systems/deadlock_detector.gd` and `deadlock_resolver.gd`

Detect a hand that cannot be placed anywhere on the board in any rotation and
resolve the Backlash or Fizzle choice. Backlash uses the configured
progressive HP cost, clears the board, and applies the basic tile damage.
Fizzle clears the board without cost or damage.

#### `scripts/battle/terrain/terrain_system.gd`

Primary (map) and secondary (per node) terrain. Player kits use the Low /
Medium / High multipliers in `BattleConfig`.

### Implemented state models

- `scripts/battle/models/battle_state.gd` stores the player, enemy definitions,
  enemy combatant states, remembered target, player and enemy Speeds, round
  number, pending and acted actors, current actor, terrain, and game-over
  state. It also repairs invalid targets, finds adjacent enemies, and
  duplicates the state for previews.
- `scripts/battle/models/combatant_state.gd` stores HP, maximum HP, shield,
  statuses, and ailments. It owns damage, healing, status-stack, death, and
  duplication operations.
- `scripts/battle/models/casting_board_model.gd` stores the 10 x 10 element
  grid, checks bounds and collisions, places fragments, tracks special tiles
  and locks, counts filled cells, and supports snapshots, restoration, and
  clearing.
- `scripts/battle/models/queued_spell.gd` stores a matched spell definition and
  the elements used to satisfy that match.
- `scripts/battle/new/turn_deck.gd` draws and discards fragments for one fight.

## Data and configuration scripts

The scripts in `scripts/battle/data/` define content and centralize tunable rules.
They are lightweight resources or enums so systems can consume consistent
data without embedding content-specific logic.

- `scripts/battle/data/combatant_definition.gd` is the shared stat schema for
  player and enemy records. Both use `max_hp`, `level`, `attack`, `defence`, and
  `speed`, plus editable elemental weakness and strength lists, with
  presentation fields for the display name and artwork.
- `scripts/battle/data/battle_config.gd` is the main balance/configuration file.
  It defines board size, hand size, basic damage, enemy-action confirmation,
  shield behavior, damage-over-time anchors, status thresholds and decay rates,
  Shatter, Tailwind, Conductive, Corruption, charge, break, Backlash, and
  deadlock behavior.
- `scripts/battle/data/element_requirement.gd` represents a minimum count of one
  element needed by a spell and provides a construction helper.
- `scripts/battle/data/player_definition.gd` defines player-facing combat data
  used when constructing player state. `BattleSetup` replaces that placeholder
  with the `RunState` snapshot.
- `scripts/battle/data/enemy_definition.gd` describes enemy content.
  `wooden_dummy()` still loads the local dummy resources.
  `scripts/content/enemies/` supplies the map roster.
- `scripts/battle/data/encounter_definition.gd` is the runtime encounter
  `BattleSetup` builds for the current map node.
- `scripts/battle/data/fragment_data.gd` stores a fragment's relative cell
  positions and element values. It normalizes shapes, rotates them clockwise,
  and produces preview text.
- `scripts/battle/data/spell_definition.gd` stores a spell ID, display name,
  pattern, element requirements, base damage, primary element, and effects.
- `scripts/battle/data/spell_effect.gd` defines effect kinds and their numeric
  parameters, including damage, Burn, Chill, Fortify, Tailwind, Decay,
  Conductive, Detonate, Smite, and related effects.
- `scripts/battle/data/spell_pattern.gd` stores the relative cells that make up
  a spell shape.
- `scripts/battle/data/skill_definition.gd` and `skill_effect.gd` describe
  enemy skills and their effects.
- `scripts/battle/data/status_types.gd` and `ailment_types.gd` define the
  status and ailment enums and their display names.
- `scripts/content/spells/demo_spell_library.gd` builds the player spell list
  in code for Fire, Ice, Earth, Wind, Lightning, and Dark.
- `scripts/content/skills/enemy_skill_library.gd` builds enemy skills.
- `scripts/content/spells/enemy_spell_library.gd` still builds the wooden-dummy
  Mend spell.
- `scripts/content/encounters/zone_encounters.gd` builds the pending map
  encounter: terrain minor pools, the elite pack, the Inferno Being, or a
  Human Bandit pack.
- `scripts/content/encounters/test_encounter.gd` still builds the three
  wooden-dummy test encounter.
- `scripts/run/battle_balance.gd` holds reference power `P(L)`, stat curves,
  role coefficients, and pack difficulty.
- `scripts/run/run_config.gd` holds deck caps, XP, gold rewards, and the
  overlevel curve.

The shared scripts complement these data definitions:

- `scripts/shared/elements.gd` defines the element enum, names, letters, colors,
  aliases, validation, and tile texture loading.
- `scripts/shared/asset_lookup.gd` resolves character-art identifiers to
  textures.

## UI scripts

Battle presentation lives under `scripts/battle/ui_scene/` (scenes in
`scenes/battle/ui/`). Inventory and the player card live under
`scripts/run/ui/`. The live battle coordinator is
`scripts/battle/new/battle_controller.gd`.

## Important files

- `scripts/run/run_state.gd` — run autoload (gold, inventory, decks, pending modifiers, leveling).
- `scripts/run/run_config.gd` — deck caps, XP, gold, and overlevel constants.
- `scripts/run/battle_balance.gd` — level curves and the damage core.
- `scenes/ui/main_menu.tscn` — project entry scene.
- `scenes/exploration/exploration_scene.tscn` — exploration map, opened by New Game.
- `scenes/run/inventory_screen.tscn` — inventory UI.
- `scenes/battle/level_battle.tscn` — battle scene the map loads.
- `scripts/battle/new/battle_controller.gd` — input and redraw.
- `scripts/battle/new/battle_session.gd` — rules for one fight.
- `scripts/battle/new/battle_flow.gd` — phase gate.
- `scripts/battle/new/battle_setup.gd` — builds the session from `RunState`.
- `scripts/battle/ui_scene/battle_io.gd` — switches between Chanting and
  Casting and emits UI input signals.
- `scripts/battle/systems/spell_matcher.gd` — board-pattern and requirement matching.
- `scripts/battle/systems/spell_resolver.gd` — player spell and basic-attack resolution.
- `scripts/battle/systems/skill_resolver.gd` — enemy skill resolution.
- `scripts/battle/data/battle_config.gd` — centralized balance, turn-order,
  Backlash, deadlock, and art configuration.
- `battle.md` — current battle mechanics.
- `docs/battle_balance_model.md` — level curves and TTK targets.
- `scripts/shared/elements.gd` — shared element metadata and tile texture access.
- `scripts/shared/asset_lookup.gd` — character-art texture access.

## Development notes

Map encounters are built at runtime by `ZoneEncounters` from the pending
fields on `RunState`. Spell, enemy, and item libraries are code, not a
campaign database. When changing battle behavior, run the project in Godot and
exercise a normal round, targeted casting, a status interaction, a deadlock
choice, and both the victory and defeat paths back to the map.

There is no automated build or release pipeline in the repository.
`scripts/debug/balance_harness.gd` checks combat numbers inside the engine.
Automated tests are still pending.
