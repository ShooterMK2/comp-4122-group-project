# Current Battle Mechanics

This describes the live fight (`scripts/battle/new/`, `level_battle.tscn`), not planned features. Tunables live in `scripts/battle/data/battle_config.gd`. Level curves and \(P(L)\) live in `scripts/run/battle_balance.gd` and `docs/battle_balance_model.md`.

## 1. Battle overview

| Item | Current implementation |
|---|---|
| Battle structure | Rounds; every living combatant acts once per round |
| Turn order | Highest effective Speed first |
| Speed ties | Lower actor id first: player, then enemy slot 0, 1, … |
| Reordering | Combatants who have not acted yet are re-sorted after every spell and every action. The actor currently taking a turn stays first |
| Victory | All enemies reach 0 HP |
| Defeat | Player reaches 0 HP |
| Minor encounters | 2 enemies (55%) or 3 (45%) from the primary-terrain pool. Repeats allowed. Level is one roll for the whole pack |
| Elite (`8_0` / event) | The Noble Knight + Soldiers I–III. Desert band, levels 12–16. +40 gold on win |
| Boss (`12_0`) | The Inferno Being alone. Volcano band, levels 16–20. +100 gold on win |
| Karma fight | 2–3 Human Bandits at the current primary terrain's level band |
| Player into the fight | `RunState.snapshot()`: gear, level bonuses, pending consumables, carried run HP. Unmodified bases are 100 HP, 5 ATK, 3 DEF, 4 SPD |
| Enemy stats | Level curve × kind bias × spawn jitter 0.95–1.05. Attack is also × \(\sqrt{2 / N}\) for pack size \(N\) |
| Player actions | Board spells via `SpellResolver`, one at a time during Casting |
| Enemy actions | Authored skills via `SkillResolver`. Enemies do not use the board |

Level bands: None 1–4, Snow 4–8, Forest 8–12, Desert 12–16, Volcano 16–20.

### Effective Speed

```text
Temporary Speed = ceil(Base Speed × temporary Speed multiplier)

Effective Speed =
    Temporary Speed
    × max(1 - Chill stacks × 0.25, 0.50)
    × (0.70 if Slow is active, else 1.00)
    × terrain Speed multiplier
```

Chill at 0 stacks does not change Speed. The terrain Speed term is 1.00 for enemies. Temporary Speed multipliers come from the shared ATK/DEF/SPD buff timers in section 8.

## 2. Round and turn flow

```text
Start round
  -> sort living combatants by effective Speed
  -> take the next actor's turn
  -> resolve that actor's actions and end-of-turn effects
  -> remove the actor from the pending list
  -> re-sort the actors who have not acted
  -> repeat until the list is empty
  -> start the next round
```

`CONFIRM_ENEMY_ACTIONS` is false. After the player's turn, each enemy acts on its own. The skill name is shown, the action resolves, and the plaque stays up for 2.8 seconds. There is no Continue prompt.

### Player turn

The turn has two phases. **Chanting** places fragments and builds a plan. **Cast** commits that plan and switches to **Casting**, where each queued spell is aimed separately. **End Turn** is what fires the basic attack and finishes the turn.

1. Clear the ultimate flag and set the player's damage-output multiplier back to the gear base (`base_damage_output_multiplier`).
2. Age special tiles. A tile is removed when this advance raises its age to 5.
3. Tick the player's ATK/DEF/SPD stacks. Each stack loses 1 turn and is removed at 0. Enemy stacks wait for that enemy's own turn.
4. If Shock is active, roll 20%. On a skip, the turn ends here: no draw, no new special tiles, and end-of-turn effects still run.
5. Otherwise draw `max(1, 4 - Overload debt)` fragments, then clear the debt.
6. If no fragment has been placed, the queue is empty, the hand is not empty, and no hand fragment fits the board in any rotation, open the deadlock choice (section 11) and stop.
7. **Chanting.** Place and rotate fragments. The board shows the auto plan. Press **Cast** to commit it.
8. **Casting.** Drag each queued spell onto a target, or select a card and double-click it. Each drop resolves that spell immediately. Spells still in the queue when you press **End Turn** are discarded and do not resolve.
9. **End Turn** deals one basic attack from tiles still on the board, logs the turn total, then runs end-of-turn effects.
10. End of the player's turn: Burn, Decay, Chill loss, then Poison, Scorch, and ailment-duration ticks.
11. Unspent hand fragments are discarded. The fragment deck reshuffles the discard pile when the draw pile is empty.

Weaken, Slow, Expose, Poison, and Scorch on the player still apply on a turn that is not skipped.

### Enemy turn

1. Tick that enemy's ATK/DEF/SPD stacks before the action. Each stack loses 1 turn and is removed at 0.
2. **Broken** — skip the action and spend 1 Break. No Corruption trigger.
3. Else **Frozen** — skip the action and spend 1 Freeze. No Corruption trigger.
4. Else **Shock** — 20% chance to skip the action. No Corruption trigger.
5. Else, if the enemy has Corruption, deal it and spend 1 stack, then resolve the chosen skill if the enemy is still alive.
6. If the action was skipped and this unit has a scripted behavior, its AI clock still advances.
7. End-of-turn Burn, Decay, Chill, Poison, Scorch, and ailment ticks.
8. If Corruption triggered, the player heals.

## 3. Fragments, board, and matching

| Rule | Behaviour |
|---|---|
| Board | 10 × 10 |
| Placement | Every cell of the fragment must be in bounds, empty, and unlocked |
| Rotation | Clockwise with `R` or right-click on the fragment |
| Locked cells | Block placement and are skipped by the matcher. Tiles on a locked cell do not count toward the basic attack. Boss ult locks 2 cells. Locks clear when that boss becomes Broken |
| Universal | Fills missing element counts. One Universal covers one missing required tile |
| Patterns | Every spell is tested at all 4 rotations |
| Auto plan | Non-overlapping matches. Rank is projected damage, then more cells, then higher base, then earlier in the deck |
| Disable | Right-click a highlighted auto match to reject it. Right-click again to restore it |
| Manual lock | Draw a shape and double-click. Tab or the mouse wheel cycles spells that fit that shape |
| Commit | **Cast** locks manual groups first, then the auto plan. Matched cells, including their special tiles, leave the board and enter the queue |
| Unmatched cells | Stay on the board across turns |
| Empty hand | Not a deadlock |

Overload triggers when the match is committed, not when the spell later hits. See section 10.

### Spell library

`DemoSpellLibrary.build()` is 54 spells, 9 per element. The player owns all of them. The starter deck is the 30 ids in `starter_ids()`.

Damage role is the authored **base**, not the pattern's cell count:

```text
C = base / 5
```

A base of 5 is one medium hit (\(C = 1\)). Charge still uses the pattern's cell count, not this base (section 7).

An enemy-targeted spell whose authored base is 0 still deals a chip of base `1` (`C = 0.20`). That chip uses the spell's element, so weakness, strength, and Break apply for every element. Self spells stay at 0 and do not hit an enemy. `other_multiplier` stays `1.00`.

Shapes are the row strings in `demo_spell_library.gd`. `F I E W L D` are required tiles of that element, `B` is Earth, `o` and `*` are fuel cells with no element requirement.

| Spell | Base | Effect | Target |
|---|---:|---|---|
| **Fire** | | | |
| Flicker | 4 | Burn 1 | enemy |
| Flame Lash | 0 | Burn 3 | enemy |
| Torch | 5 | Burn 1 | enemy |
| Brazier | 0 | Burn 4 | enemy |
| Fireball | 14 | Burn 2 | enemy |
| Firewall | 6 | Burn 6 | enemy |
| Backdraft | 0 | Detonate, 6 per Burn consumed | enemy |
| Phoenix Pyre | 20 | Burn 7, Self Burn 3 | enemy |
| Supernova | 0 | Detonate 12 per Burn, Self Burn 5 | enemy |
| **Ice** | | | |
| Hoarfrost | 2 | Chill 1 | enemy |
| Icicle | 5 | Chill 1 | enemy |
| Frost Ward | 0 | Shield 6, Chill 1 | enemy |
| Cold Snap | 0 | Chill 2 | enemy |
| Ice Lance | 8 | Chill 2 | enemy |
| Blizzard | 3 | Chill 3 | enemy |
| Glacial Dome | 0 | Shield 14, Chill 1 | enemy |
| Absolute Zero | 6 | Chill 6 | enemy |
| Frozen Citadel | 0 | Shield 20, Chill 3 | enemy |
| **Earth** | | | |
| Pebble | 0 | Shield 4 | self |
| Rampart | 0 | Shield 8 | self |
| Pillar | 4 | Shield 2, Smite spend 4 at 2 per point | enemy |
| Scree | 3 | Shield 3, Smite spend 5 at 2 per point | enemy |
| Bulwark | 0 | Shield 16, Smite spend 8 at 2 per point | enemy |
| Avalanche | 8 | Shield 4, Smite spend 8 at 3 per point | enemy |
| Obelisk | 6 | Shield 6, Smite spend 10 at 2 per point | enemy |
| Mountain | 0 | Shield 35, Smite spend 20 at 3 per point | enemy |
| Colossus | 10 | Shield 12, Smite spend 24 at 4 per point | enemy |
| **Wind** | | | |
| Breeze | 2 | Tailwind 1 | enemy |
| Gust | 3 | Tailwind 1 | enemy |
| Whirl | 5 | Tailwind 1 | enemy |
| Draft | 0 | none | enemy |
| Eddy | 0 | none | enemy |
| Squall | 6 | Tailwind 2 | enemy |
| Twister | 8 | Tailwind 2 | enemy |
| Jetstream | 0 | none | enemy |
| Eye of the Storm | 12 | Tailwind 5 | enemy |
| **Lightning** | | | |
| Spark | 3 | Conductive 1 | enemy |
| Static | 0 | Conductive 2 | enemy |
| Jolt | 4 | none | enemy |
| Surge | 2 | Overload: draw 1 now, −1 next turn | enemy |
| Chain Lightning | 8 | Conductive 1 | enemy |
| Thunderclap | 12 | Overload: draw 2 now, −2 next turn | enemy |
| Static Field | 0 | Conductive 2 | all living enemies |
| Thunderhead | 20 | Conductive 3, Overload draw 3 / −3 | all living enemies |
| Judgment Bolt | 30 | Overload: draw 3 now, −4 next turn | enemy |
| **Dark** | | | |
| Gloom | 2 | Decay 2 | enemy |
| Wither | 0 | Decay 3 | enemy |
| Leech | 1 | Decay 1, heal 3 | enemy |
| Shadow Claw | 4 | Decay 1 | enemy |
| Blight | 3 | Decay 4 | enemy |
| Hollow Maw | 6 | Decay 2, heal 6 | enemy |
| Waning Crescent | 3 | Decay 2 | enemy |
| Eclipse | 8 | Decay 8 | enemy |
| Abyssal Maw | 10 | Decay 5, heal 12 | enemy |

Shield amounts and heals on these spells are flat. They are not scaled by \(P(L)\). Detonate and Smite per-point numbers are L1 anchors and are scaled (section 5).

Heal and buff tiles apply once per spell, on the caster. A debuff tile applies once per enemy. A spell aimed at the player puts that debuff on the current enemy instead of the player. An all-enemy spell can debuff each living enemy without healing or buffing more than once.

### Cast order for one spell

```text
special tiles: heal and buff on the caster, debuff on the enemy
  -> Tailwind, Shatter, Conductive bonuses
  -> Detonate and Smite bonuses
  -> damage
  -> Conductive splash
  -> apply Burn, Chill, Fortify, Tailwind, Decay, Conductive, Heal, Self Burn
```

## 4. Damage

Player spells, the basic attack, and enemy Attack skills share \(P(L)\) and the defence curve. They do not share the rest of the multiplier list.

```text
P(L) = 10 × ((L + 10) / 11) ^ 1.1

core = C × P(L_attacker) × max(1, ATK) / ATK_ref(L_attacker)
```

`ATK_ref` is the on-level attack curve for that side (player curve or enemy curve), before gear and kind bias. DoT anchors scale as `ceil(anchor_L1 × P(L) / P(1))`. Scorch does not.

### Player spell

```text
scaled = core
       × ATK multiplier
       × terrain element ATK multiplier
       × damage-output multiplier
       × (1 + element-spell bonus for this element)

final = ceil(max(0,
    (scaled
      × other multiplier          # 1.00 on current spells
      × defence multiplier
      × elemental multiplier
      × random[0.90 .. 1.15]
      × Weaken multiplier
      × overlevel multiplier
      × damage-taken multiplier
      + flat bonus)
    × Broken multiplier))
```

Then `take_damage` (Expose, then Shield).

- Terrain ATK applies only when the player is the attacker, and only for the spell's element. The basic attack uses element `NONE`, so it uses the neutral-element terrain ATK factor.
- The element-spell bonus comes from pending consumables (`element_spell_damage_mult`).
- The damage-output multiplier is where Powerful Charge is applied. Each player turn starts by copying `base_damage_output_multiplier` back, so a gear damage-dealt bonus stays.
- Flat bonus is Tailwind + Shatter + Conductive + Detonate + Smite, already scaled by \(P(L)\), added after the multiplied core and before Broken.
- Broken is `2.45` while the defender is Broken, otherwise `1.00`.

### Defence multiplier

Used by player spells, the basic attack, and enemy Attack skills.

```text
effective ATK = max(1, ATK × ATK multiplier)
effective DEF = max(0, DEF × DEF multiplier)
                × terrain DEF multiplier     # only when the defender is the player

defence multiplier = 100 / (100 + effective DEF × 100 / effective ATK)
```

### Elemental multiplier (player spells and splash only)

| Target relationship | Multiplier |
|---|---:|
| Element is in the target's weaknesses | 1.75 |
| Else element is in the target's strengths | 0.65 |
| Otherwise, or element is NONE | 1.00 |

Weakness is tested first. Enemy Attack skills pass element `NONE`, so they always get 1.00 here.

### Overlevel

Gap is `max(0, strongest enemy level − player level)`. At gap 0 the multiplier is 1.00. \(t = (gap / 18)^2\), clamped so the result stays inside the endpoints below. Gap 18 and above uses the harsh endpoint.

| Side | At gap 18 |
|---|---:|
| Player damage dealt | 0.45 |
| Damage the player takes from enemies | 1.85 |

### Basic board attack

Resolved only when **End Turn** is pressed, against the current target, from occupied tiles that are not locked.

```text
C = tile count × 0.25 / 5
```

Same receive path as a spell, with element `NONE`, other multiplier `1.00`, and no flat status bonus. Ten leftover tiles are \(C = 0.50\) (a Light hit). Twenty are one medium hit.

### Enemy Attack skill

```text
C = 0.25 / 0.50 / 1.00 / 1.75 / 2.50
    for Very Light / Light / Medium / Heavy / Very Heavy

damage = ceil(
    core
    × ATK multiplier
    × power multiplier          # 1.00 except the knight ult
    × Weaken multiplier
    × defence multiplier
    × overlevel multiplier
    × random[0.90 .. 1.15])
```

No terrain ATK, no elemental table, no ultimate multiplier, no flat spell bonus, and no Broken multiplier. Shield and Expose still apply in `take_damage`. The integer powers 1 / 2 / 4 / 7 / 10 in `BattleConfig` are not used by this formula.

The intent plaque previews `ceil(core × ATK multiplier × power multiplier)` only. It does not include defence, Weaken, overlevel, or random.

### Damage received (`take_damage`)

Used by spells, the basic attack, enemy attacks, and Crowd Control.

```text
scaled = ceil(amount × Expose?)          # 1.30 if Expose, else 1.00
if Shield > 0:
    incoming = ceil(scaled × 0.60)        # 40% off this one hit; spend 1 Shield
else:
    incoming = scaled
HP lost = min(HP, incoming)
```

Shield has no max-HP cap. Extra Shield does not increase the reduction. It saves later hits. The battle log's "dealt" number is HP lost plus the amount Shield prevented.

### Direct status damage

Burn ticks, Decay ticks, the Burn-threshold detonation, Corruption, Poison, and Scorch use `StatusSystem.deal_direct`:

```text
amount = ceil(base × Broken?)             # 2.45 if Broken
amount = ceil(amount × Expose?)
```

With `DOT_IGNORES_SHIELD` true, this bypasses Shield. It also bypasses defence, element, random, overlevel, and the damage-taken multiplier.

## 5. Status effects

Statuses are stacks. Ailments are separate and are durations.

| Status | Behaviour |
|---|---|
| **Burn** | End of that unit's turn: `stacks × scale(2)` direct damage, then lose 1 stack |
| **Burn threshold** | When Burn is applied and stacks reach 8: consume all Burn and deal `scale(20)` once. This is not the Detonate spell effect |
| **Detonate (spell)** | Before the hit: consume all Burn on the target and add `stacks × scale(per-point)` to the flat bonus. Backdraft uses 6, Supernova uses 12 |
| **Chill** | −25% effective Speed per stack, floored at 50%. Lose 1 stack at end of that unit's turn |
| **Freeze** | Every 3 Chill becomes 1 Freeze. A Frozen enemy skips its action and loses 1 Freeze. Frozen Citadel does not add an extra Freeze |
| **Shatter** | A damaging Fire, Earth, or Wind spell consumes all Freeze on the target and adds `stacks × scale(12)` |
| **Fortify** | Adds the spell's Shield amount. No max-HP cap |
| **Smite** | If the caster has at least the spell's Shield cost, spend that many Shield and add `cost × scale(per-point)` |
| **Tailwind** | A damaging Fire, Ice, Earth, or Wind spell adds `stacks × scale(3)`, then consumes 1 stack |
| **Conductive** | A damaging Lightning spell adds `stacks × scale(4)`, then consumes 1 stack |
| **Conductive splash** | Each living enemy adjacent to the target takes a new Lightning hit whose base is `spell base × 0.50` and whose flat bonus is `bonus × 0.50`, then gains 1 Conductive. This is not half of the primary hit's final damage |
| **Decay** | End of that unit's turn: `stacks × scale(2)` direct damage. Stacks are not removed by the tick |
| **Corruption** | Every 4 Decay becomes 1 Corruption. Before an enemy acts: `stacks × scale(6)` direct damage, then lose 1 stack. Skipped actions do not trigger it |
| **Life steal** | If Corruption triggered, the player heals `triggered stacks × scale(3)` using the player's level |

`scale(n)` means `ceil(n × P(level) / P(1))`. Burn, Decay, and Corruption use the afflicted unit's level. Tailwind, Shatter, Conductive, Detonate, and Smite use the caster's level. Life steal uses the player's level.

A weakness hit is registered only when the spell's final damage is greater than 0. Enemy-targeted spells with authored base 0 use the chip, so they do register. A self spell does not.

## 6. Enemy skills and ailments

Units with an empty `behavior_id` are minors. On battle round \(T\) they use `skills[(T - 1) mod count]`. The same buff, debuff, or ailment cannot be cast again until 6 rounds have passed, and a non-attack cannot follow another non-attack. An Attack from the same list is used instead, or a generated Light strike if the list has no Attack.

| Skill kind | Behaviour |
|---|---|
| **Attack** | Section 4. Target is the player |
| **Heal** | `ceil(10% of the target's max HP)`, usually on self |
| **Support** | ATK, DEF, or SPD buff or debuff for a number of turns. Target is the player, self, or the living elite |
| **Status ailment** | Apply one ailment. Duration stacks on reapply. No attack damage |

Reapplying an ailment adds the new duration to the remaining duration. The same stat buff, or the same stat debuff, keeps one ±60% effect and adds the new turns onto the time left. A buff and a debuff on the same stat remove each other at once. Neither timer is kept, and the stat returns to ×1.00. A lone timer ticks at the start of that unit's turn. The multiplier does not drop below ×0.10.

| Ailment | Default turns | Rule |
|---|---:|---|
| **Poison** | 3 | End of that unit's turn: `scale(4)` direct damage, then duration ticks |
| **Shock** | 3 | Start of that unit's action: 20% chance to skip. The player's skip happens before the draw |
| **Weaken** | 3 | That unit's outgoing damage × 0.70 |
| **Slow** | 3 | Effective Speed × 0.70 |
| **Expose** | 3 | Incoming damage × 1.30 inside `take_damage` and `deal_direct` |
| **Scorch** | 3 | End of that unit's turn: `ceil(5% max HP)` direct damage (minimum 1), then duration ticks. The 5% is not scaled by \(P(L)\). Broken and Expose still multiply it |

Burn and Scorch can both be active. The UI labels them separately.

### Example minors

| Enemy | Pool | Weak | Strong | Cycle |
|---|---|---|---|---|
| Human Bandit | None, and karma | Fire, Lightning | — | Light attack, DEF debuff 3t, Light attack |
| Frost Hare | Snow | Fire, Earth | Ice | Light attack, Slow 3t, Light attack |
| Magma Beetle | Volcano | Ice, Wind, Lightning | Fire | Medium attack, Heavy attack, self DEF buff 3t |

Every enemy has more weaknesses than strengths. A listed strength is never also a weakness.

## 7. Break, charge, and ultimate

### Break

1. A damaging hit whose element is in the target's weaknesses increments that target's Break counter. Hits while already Broken do not.
2. A minor breaks after a random threshold of 3–5 weakness hits. Elite and boss use 6–9.
3. Broken lasts 2 skipped actions. Each skipped action spends 1 Break stack. The counter resets when the last stack is spent.
4. A Broken target takes ×2.45 from spells, the basic attack, splash, direct status damage, and Crowd Control. Enemy Attack skills do not use Broken.
5. Breaking the boss clears every locked board cell.

### Charge

Charge is not gained while an ultimate is active. Activating an ultimate during Chanting therefore grants no charge from the spells or the basic attack that follow in the same turn.

| Event | Charge |
|---|---:|
| Matched pattern under 5 cells | 5 |
| Matched pattern of 5–7 cells | 8 |
| Matched pattern of 8 or more cells | 15 |
| Each special tile consumed by that match | +6 |
| Break caused by the player | 20 |
| Gauge maximum | 150 |

Pattern size is the spell shape, not the authored damage base. A 4-cell Fireball still grants the 15-charge tier if its shape has 8 or more cells, and a small shape grants 5 even when its base is high.

### Ultimates

One ultimate is equipped on the run. The battle button works during **Chanting** only, at 100 or more charge. Activation sets the gauge to 0 and sets `ultimate_active`. The ratio is:

```text
ratio = clamp((spent charge - 100) / 50, 0, 1)
```

| Ultimate | Effect |
|---|---|
| **Powerful Charge** (starter) | For the rest of this player turn, damage-output multiplier = gear base × `lerp(2.75, 3.50, ratio)`. The next turn restores the gear base |
| **Emergency Aid** | Heal `lerp(15%, 30%, ratio)` of max HP and gain `round(lerp(1, 4, ratio))` Shield, clamped to 1–4 |
| **Fighting Spirit** | ATK, DEF, and SPD buff for `round(lerp(4, 7, ratio))` turns, clamped to 4–7 |
| **Crowd Control** | `20 + round(28 × ratio)` damage to each living enemy, then × overlevel and × Broken, then `take_damage`. No ATK, defence, or element scaling |

The next player turn clears `ultimate_active` and restores the damage-output multiplier to the gear base.

## 8. Terrain

Battle terrain is Primary · Secondary. Primary comes from the map layer. Secondary is chosen when the map is generated and stays on that node. Modifiers multiply as `(1 + delta)`.

All terrain modifiers apply to the player only. Enemy attacks ignore terrain ATK. Terrain DEF is included only when the player is the one being hit. Terrain SPD is included only in the player's effective Speed.

Tiers: Low ±10%, Medium ±25%, High ±45%.

### Primary kits

| Primary | Modifiers |
|---|---|
| **None** | Wind ATK +10%, DEF +10% |
| **Snow** | Ice ATK +25%, Wind ATK +10%, Fire ATK −25% |
| **Forest** | Wind ATK +10%, Earth ATK +25%, Fire ATK −10%, Ice ATK −10%, SPD +10% |
| **Desert** | Fire ATK +25%, Earth ATK +10%, Ice ATK −25%, Wind ATK −10% |
| **Volcano** | Fire ATK +45%, Wind ATK +10%, Ice ATK −25%, DEF −10% |

### Secondary kits

| Secondary | Modifiers |
|---|---|
| **Mountain** | Wind ATK +25%, DEF +10%, SPD +10%, Lightning ATK −10% |
| **Waterside** | Ice ATK +25%, Lightning ATK +10%, Fire ATK −25%, Earth ATK −10% |
| **Clearing** | Wind ATK +10%, Ice ATK +10%, Dark ATK −10% |
| **Ruins** | Dark ATK +25%, Earth ATK +10%, Wind ATK −10%, DEF −10% |
| **Cave** | Earth ATK +25%, Dark ATK +10%, DEF +10%, Wind ATK −25%, SPD −10% |
| **Indoor** | DEF +10%, Lightning ATK +10%, Wind ATK −25%, Fire ATK −10% |
| **City** | Lightning ATK +25%, Dark ATK +10%, DEF +10%, Earth ATK −10%, Wind ATK −10% |

Allowed secondaries:

| Primary | Secondaries |
|---|---|
| None | Clearing, Ruins, Indoor, Mountain, City |
| Snow | Mountain, Waterside, Cave, Clearing, Ruins, City |
| Forest | Mountain, Waterside, Clearing, Ruins, Cave |
| Desert | Mountain, Ruins, Indoor, Clearing, City |
| Volcano | Mountain, Cave, Ruins |

The Inferno Being's terrain ritual edits the live modifier list: up to two mods flip sign, change tier, or change element. After that the list must have at least 2 buffs, at least 1 debuff, more buffs than debuffs, and no two ATK mods on the same element. The player then heals 10% of max HP.

## 9. Special board tiles

At the start of a player turn, after tiles age, three independent 25% rolls can spawn a tile on a cell that does not already have a special. The cell may already hold a fragment. The three rolls are: one random-stat buff, one random-stat debuff, and one Heal. The stat is ATK, DEF, or SPD with equal chance.

A tile that is not matched stays for 5 player turns, including the turn it appeared, and is removed when the next turn's advance reaches age 5.

| Tile | On match |
|---|---|
| Heal | `ceil(caster max HP × 0.10)` restored to the caster |
| ATK/DEF/SPD buff | One stack of +60% on that stat for 3 turns, on the caster |
| ATK/DEF/SPD debuff | One stack of −60% on that stat for 3 turns, on the enemy. A player-targeted spell still puts this on the current enemy |

Each consumed special grants 6 charge. A second buff or debuff of the same stat does not raise the effect. It adds those turns onto the time left. One ATK buff is ×1.60. A buff and a debuff on that stat remove each other at once, with no turns left on either side. A lone timer ticks at the start of that unit's turn, before they act. The multiplier does not drop below ×0.10.

## 10. Overload

Committed when the match enters the queue.

| Spell | Draw now | Next hand |
|---|---:|---|
| Surge | 1 | `max(1, 4 − 1) = 3` |
| Thunderclap | 2 | `max(1, 4 − 2) = 2` |
| Thunderhead | 3 | 1 |
| Judgment Bolt | 3 | 1 (debt 4, still at least 1 card) |

Several Overload matches in one Cast add their debts. The debt is spent on the next player turn's draw and then cleared.

## 11. Deadlock

Shown at the start of the player turn, after the draw, when all of these are true:

```text
battle is not over
nothing was placed this turn
spell queue is empty
hand is not empty
no hand fragment fits anywhere, in any rotation
```

| Choice | Result |
|---|---|
| **Backlash** | Pay HP, clear the board, basic-attack with the cleared tile count, end the turn |
| **Fizzle** | Clear the board, no HP cost, no damage, end the turn |

```text
cost = max(1, ceil(max HP × (0.10 + 0.05 × earlier Backlash uses this battle)))
```

Backlash is refused when `current HP − cost < 1`. The HP cost is subtracted directly. Shield and Expose do not apply to it. There is no Reset button on the live battle UI.

## 12. Elite and boss AI

Scripted units (`behavior_id` set) use their own action count, not the battle round. Charge, ultimate, terrain shift, soldier heal, and the low-HP heavy hit do not advance the cycle index. A postponed cycle skill resolves on the action after the ult or the terrain shift. Break, Freeze, and Shock skips still advance this clock.

### The Noble Knight

Weak to Ice, Earth, Dark. Strong to Lightning. Kind bias HP ×1.20, ATK ×1.25, DEF ×1.30, SPD ×0.95.

Cycle: Light, Light, Light, Medium.

Every 8th action: Charge (no damage), then on the next action **Formation Strike** (Heavy). Power is `max(0.25, 1 − 0.25 × missing soldiers)`, where missing soldiers is `3 − living soldiers`.

### Soldiers I–III

Each is rank minor for Break (threshold 3–5) but uses scripted AI.

| Soldier | Weak | Strong | Opens the cycle with |
|---|---|---|---|
| I | Fire, Ice, Lightning | Wind | Very Light, then ATK buff on the knight, 3 turns |
| II | Ice, Earth, Lightning | Dark | Very Light, then DEF buff on the knight, 3 turns |
| III | Ice, Wind, Lightning | Earth | Very Light, then SPD buff on the knight, 3 turns |

Then Very Light ×2, then Light. Every 10th action heals the living elite for 5% of the knight's max HP and does not advance the cycle.

### The Inferno Being

Weak to Ice, Wind, and Earth. Strong to Fire and Dark. Kind bias HP ×4.2, ATK ×1.05, DEF ×1.20, SPD ×0.90. The HP bias is larger because it sits on the flatter shared curve; absolute HP stays near 350.

Cycle: Medium, Medium, Heavy, random self ATK/DEF/SPD buff for 3 turns, Medium, Medium, Scorch 3 turns.

Checked in this order on the next action count:

| Interval | Insert |
|---|---|
| Every 13 | Charge, then Very Heavy **Inferno Cataclysm**, and lock 2 board cells |
| Every 9 | Charge, then mutate terrain and heal the player 10% max HP |
| Every 6 while HP ≤ 25% | Heavy **Molten Surge**, no charge |

When two intervals land on the same count, the earlier row wins. The postponed cycle skill is played on the action after the ult or the terrain shift.

## 13. Controls

| Control | Action |
|---|---|
| Left-click a fragment | Select or deselect it |
| Drag a fragment onto the board | Place it |
| Left-click a board cell | Place the selected fragment at that anchor |
| `R` or right-click a fragment | Rotate clockwise |
| Right-click a highlighted match | Disable that auto match |
| Draw a shape, then double-click | Lock that selection |
| Tab or mouse wheel | Cycle spells that fit the manual selection |
| **Cast** | Commit the plan and enter Casting |
| Drag a spell card onto a target | Resolve that queued spell |
| Double-click a spell card | Resolve it on the current target, or on the player if it is self-cast |
| `Esc` | Deselect the current spell card |
| Left-click an enemy | Select the target. During Chanting this also re-ranks the plan |
| **End Turn** | Basic attack from leftover tiles, discard uncast spells, end the turn |
| **Return to Map** | Leave after victory or defeat |

## 14. Gaps in this implementation

These are present in the current scripts. They are not design promises.

- Draft, Eddy, and Jetstream deal only the elemental chip. They do not refund Wind tiles or grant extra Tailwind.
- Frozen Citadel does not grant an extra Freeze when the target is already Frozen. Waning Crescent does not grant Corruption except by stacking Decay to 4.
- `B` tiles are Earth. There is no Bedrock rule.
- Static Field and Thunderhead hit every living enemy. They are not limited to 3.
