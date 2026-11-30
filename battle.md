# Current Battle Mechanics

This is a reference for mechanics that currently function in
the playable Godot battle prototype. It describes the implementation, not planned features.

## 1. Battle overview

| Item | Current implementation |
|---|---|
| Battle structure | Rounds; every living combatant acts once per round |
| Turn order | Highest effective Speed first |
| Speed ties | Player first, then lower enemy slot |
| Reordering | Remaining actors are re-sorted after every spell/action |
| Victory | All enemies reach 0 HP |
| Defeat | Player reaches 0 HP |
| Minor encounters | 2–3 from primary-terrain pool (`MinorEnemyLibrary`); kind repeats allowed |
| Elite map (`8_0` / event) | **The Noble Knight** + Soldiers I–III (Desert band Lv 12–16); +40 gold on win |
| Boss map (`12_0`) | **The Inferno Being** alone (Volcano band Lv 16–20); +100 gold on win |
| Karma fight | 2–3 **Human Bandit** at current primary terrain level band |
| Player defaults | 100 HP, 5 ATK, 3 DEF, 4 SPD |
| Level-up | Guaranteed MAX HP + 2 distinct random ATK/DEF/SPD, then 1-of-3 non-stat offer |
| Enemy stats | Level curve × per-kind bias (HP/ATK/DEF/SPD) × spawn jitter ×0.95–1.05 (≤~10% apart) |
| Zone clear | Win final Boss node → battle XP + zone bonus + Zone Cleared screen |
| Player actions | Board **spells** via `SpellResolver` |
| Enemy actions | Authored **skills** via `SkillResolver` (no casting board) |

### Effective Speed

For each combatant:

```text
Temporary Speed =
    ceil(Base Speed × temporary Speed multiplier)

Effective Speed =
    Temporary Speed
    × max(1 - Chill stacks × 0.25, 0.50)
    × Slow multiplier (0.70 if Slow ailment is active, else 1.00)
    × terrain Speed multiplier
```

The Chill term applies only when the combatant has Chill. Slow is an enemy
ailment (duration-only). A Speed buff or debuff changes the order immediately
when the order is refreshed.

## 2. Round and turn flow

```text
Start round
  -> sort living combatants by effective Speed
  -> take the next actor's turn
  -> resolve that actor's actions and end-of-turn effects
  -> remove the actor from the pending list
  -> re-sort remaining actors
  -> repeat until the list is empty
  -> start the next round
```

### Player-turn sequence

1. Age special board tiles; a special tile expires after two player-turn
   advances if it has not been used.
2. Reduce temporary ATK/DEF/SPD tile-effect durations by one.
3. If **Shock** ailment is active: **40%** chance to skip the whole action
   (still run end-of-turn effects), then continue the round.
4. Draw a hand of **4 fragments**, reduced by any Overload debt.
5. Place and rotate fragments on the **10 × 10** board.
6. Match spell patterns and add matches to the spell queue.
7. Continue placing fragments or reorder the queue.
8. Press **Cast** to resolve queued spells, then one basic board attack if
   occupied tiles remain.
9. Apply end-of-turn Burn, Decay, Chill, then enemy-ailment ticks (Poison,
   Scorch, then ailment duration countdown).
10. Finish the player's action and continue the round.

## 3. Fragments, board, and spell matching

| Rule | Behaviour |
|---|---|
| Placement | A fragment must be fully inside the board; locked cells block place |
| Collision | A fragment cannot overlap an occupied cell |
| Rotation | Clockwise with `R` or right-click |
| Matching | Tests possible anchors and rotations; locked cells are skipped |
| Universal tile | Can satisfy elemental requirements under the matcher rules |
| Matched cells | Removed from the board and added to the spell queue |
| Board locks | Boss ult locks 2 cells; unlocks when the boss becomes Broken |
| Unmatched cells | Remain on the board between casts/turns |
| Queue order | Can be changed before casting |

### Current spell library

Each element has 3 patterns, using 3, 5, or 8 cells:

| Element | 3-cell spell | 5-cell spell | 8-cell spell |
|---|---|---|---|
| Fire | Ember | Blazing Nova | Hellfire |
| Ice | Chill Touch | Frost Nova | Absolute Zero |
| Earth | Stone Crash | Smite | Tectonic Break |
| Wind | Gust | Crosswind | Tempest |
| Lightning | Spark | Chain Bolt | Thunderhead |
| Dark | Wither | Plague | Eclipse |

The spell's base damage is its matched pattern size (`3`, `5`, or `8`).
When multiple valid matches exist, the player selects which spell and board
position to consume from a match menu. The menu is shown again after each
selection while another match remains.

### Cast sequence

When **Cast** is pressed:

```text
Queued spell 1 -> queued spell 2 -> ... -> queued spell N
                                      -> basic attack, if board tiles > 0
```

Each step selects a living enemy, except self-targeting spells. The last
target is remembered. The targeting prompt is skipped when only one enemy is
alive. Casting can be cancelled only before the first step resolves.

## 4. Damage and defence

Player board spells and enemy Attack skills use **different** outgoing
formulas. Both apply the same receive path for normal hits (`take_damage`).

### Player spell damage formula

The damage model separates the spell's base damage from effect bonuses:

- The spell base damage uses the full multiplicative formula.
- Tailwind, Shatter, Conductive, Detonate, and Smite bonuses are added as
  flat damage after the scaled base result.
- Weakness and Broken multipliers can combine with the other direct-damage
  modifiers. Broken affects every damage source, including direct status
  damage. Damage is intentionally uncapped for now; a final cap may be added
  later.

```text
Effective Spell ATK = max(1, ATK) × 0.40

Scaled base =
  spell base damage × Effective Spell ATK
  × ATK multiplier
  × terrain element ATK multiplier
  × ultimate damage multiplier

Defence multiplier =
  100 / (100 + effective DEF × 100 / effective ATK)

Final damage =
  ceil(max(0,
    (
      Scaled base
      × Other multiplier
      × Defence multiplier
      × Elemental multiplier
      × random multiplier
      × Weaken multiplier
      + flat effect bonus
    )
    × Broken multiplier))
```

Where:

- `effective ATK = max(1, ATK × ATK multiplier)`.
- `effective DEF = max(0, DEF × DEF multiplier)`, additionally multiplied by
  the terrain DEF modifier for the spell element.
- Broken multiplies every damage source by `2.45`, including direct spells,
  basic attacks, Conductive splash, Burn, Decay, Detonate, and Corruption.
- `Broken multiplier` is `2.45` while Broken, otherwise `1.00`. It is applied
  after flat bonuses so all damage sources receive the same Broken increase.
- `random multiplier` is uniformly selected from `0.90` to `1.15`.
- `Weaken multiplier` is `0.70` if the attacker has the Weaken ailment,
  otherwise `1.00`.
- The default `Other multiplier` is `1.00`. Defined tier values are Low
  `0.20`, Medium `0.45`, and High `0.90`.

### Player basic board attack

```text
Base = board tiles × 0.25 × effective ATK
       × terrain neutral-element ATK multiplier
       × ultimate damage multiplier
Final damage = ceil(Base × defence × elemental × random × Weaken
                    × Broken multiplier)
```

The basic attack uses element `NONE`, so it normally receives the default
elemental multiplier of `1.00`.

### Enemy Attack skill damage

Enemy Attack skills do **not** use spell base × 0.40, terrain, elemental
table, Ultimate, Broken, or flat spell bonuses. Tier powers:

| Tier | Power |
|---|---:|
| Very Light | 1 |
| Light | 2 |
| Medium | 4 |
| Heavy | 7 |
| Very Heavy | 10 |

```text
damage = ceil(
  tier_power
  × max(1, ATK)
  × ATK multiplier
  × Weaken multiplier
  × Defence multiplier   # same curve as player spells vs the target
  × random[0.90 .. 1.15]
)
```

Then `take_damage` (Expose + Shield). Example: Human Bandit **Bandit Slash**
(Medium, ATK 5, no mods) is `ceil(4 × 5 × …)` before DEF/random/Shield.

### Direct status / DoT damage

```text
Final =
  ceil(max(0, base × Broken? × Expose?))
```

Uses `StatusSystem.deal_direct`. With `DOT_IGNORES_SHIELD = true`, DoTs
bypass Shield. Applies to Burn, Decay, Detonate, Corruption, and Poison.

### Elemental multipliers (player spells only)

| Target relationship | Multiplier |
|---|---:|
| Target weakness (Countered) | 1.75× |
| Target strength (Countering) | 0.65× |
| No weakness/strength match | 1.00× |

### Damage received (`take_damage`)

Used by player spells, basic attacks, and enemy Attack skills:

```text
scaled = ceil(amount × Expose?)     # 1.30 if Expose, else 1.00
if Shield > 0:
  incoming = ceil(scaled × 0.60)    # 40% reduction; consume 1 Shield
else:
  incoming = scaled
HP lost = min(HP, incoming)
```

Shield has no max-HP cap. Burn, Decay, Detonate, Corruption, and Poison use
`deal_direct` and bypass Shield when configured.

## 5. Status effects

| Status/effect | Exact behaviour |
|---|---|
| **Burn** | End of affected unit's turn: `stacks × 2` direct damage; remove 1 stack |
| **Detonate threshold** | At 8 Burn stacks: consume all Burn and deal 20 direct damage |
| **Chill** | Reduce Speed by 25% per stack, capped at 50% of base; remove 1 at end of turn |
| **Freeze** | Every 3 Chill converts to 1 Freeze; Frozen enemy skips its action and loses 1 Freeze |
| **Shatter** | Fire, Earth, or Wind damaging spell consumes Freeze and adds `Freeze stacks × 12` bonus damage |
| **Fortify** | Adds the spell's configured Shield amount with no max-HP cap |
| **Smite** | Spend 4 Shield; if available, add `4 × 2 = 8` bonus damage |
| **Tailwind** | Eligible next core-element spell consumes 1 stack and adds `stacks × 3` damage |
| **Conductive** | Lightning hit consumes 1 stack and adds `stacks × 4` damage |
| **Conductive splash** | Adjacent living enemies receive an independently calculated hit using `50%` of the primary raw damage, then gain 1 Conductive |
| **Decay** | End of turn: `stacks × 2` direct damage; stacks persist |
| **Corruption conversion** | Every 4 Decay converts to 1 Corruption |
| **Corruption trigger** | Before an enemy acts: `stacks × 6` Dark damage; consume 1 Corruption |
| **Corruption life steal** | Player restores `triggered Corruption stacks × 3` HP |

### Spell-specific status effects

| Spell | Active additional effect |
|---|---|
| Hellfire | Applies 4 Burn to the target and 2 Self Burn to the player |
| Chain Bolt | Applies 2 Conductive and triggers Overload |
| Each Fire/Ice/Earth/Wind/Lightning/Dark spell | Applies its configured status, defensive, or utility effect |

## 5b. Enemy skills and ailments

Enemies do not use the casting board. Each `EnemyDefinition` authors
`level`, `rank`, `behavior_id`, and a `skills` list. Minors without a
behavior cycle `skills[(turn - 1) % size]`. Elite/boss use
`EnemyScriptedAi` on each unit’s **own action count** (Charge → Ult →
postponed cycle skill; Break/Freeze/Shock skips still advance the AI clock).

Attack tiers (ATK power): Very Light `1`, Light `2`, Medium `4`, Heavy `7`,
Very Heavy `10`.

| Skill kind | Behaviour |
|---|---|
| **Attack** | Tiered ATK formula; target HOSTILE (player) |
| **Heal** | Flat HP restore; usually SELF |
| **Support** | ATK / DEF / SPD buff or debuff; targets HOSTILE, SELF, or **ALLY_ELITE** |
| **Status Ailment** | Apply one enemy ailment with duration; no primary Attack damage |

### Elite pack — Noble Knight + Soldiers

| Enemy | Rank | Weak | Strong | Notes |
|---|---|---|---|---|
| The Noble Knight | ELITE | Ice, Earth, Dark | Lightning | Light×3 → Medium; every 8 actions Charge → Heavy ult (−25% per missing soldier, min 25%) |
| Soldier I / II / III | MINOR | see library | see library | Buff Knight (ATK/DEF/SPD) → Very Light×3 → Light; every 10 actions heal Knight 5% max HP |

### Boss — The Inferno Being

Cycle: Med → Med → Heavy → random self ATK/DEF/SPD buff (3t) → Med → Med → Scorch 3t.

| Interval (own actions) | Insert |
|---|---|
| Every **13** | Charge → Very Heavy + lock 2 board cells (cleared when Broken) |
| Every **9** | Charge → mutate terrain + heal player 10% max HP |
| Every **6** while HP ≤ 25% | Heavy (no charge; lower priority than ult/terrain) |

### Example minors

| Enemy | Pool | Weak | Strong | Skill cycle (summary) |
|---|---|---|---|---|
| Human Bandit | None + karma | Fire, Lightning | — | Med Attack → DEF debuff → Light Attack |
| Frost Hare | Snow | Fire | Ice | Light Attack → Slow → Light Attack |
| Magma Beetle | Volcano | Ice, Wind | Fire, Earth | Med Attack → Heavy Attack → self DEF buff |

Rule: if an enemy has any elemental strength, it must have at least one weakness.

### Enemy ailments (`AilmentTypes`)

Separate from player elemental `StatusTypes`. Re-apply **stacks** duration.
Minors wait **6 turns** before casting the same buff/debuff/ailment again
(cycle fills with an Attack meanwhile). Burn (status) and Scorch (ailment) can
coexist; UI labels Scorch distinctly.

| Ailment | Default turns | Rule |
|---|---:|---|
| **Poison** | 3 | End of turn: 4 fixed direct damage, then duration ticks |
| **Shock** | 3 | Start of turn: 40% chance to skip the action; duration still ticks |
| **Weaken** | 3 | Outgoing damage × 0.70 |
| **Slow** | 3 | Effective Speed × 0.70 |
| **Expose** | 3 | Incoming damage × 1.30 |
| **Scorch** | 3 | End of turn: 5% of max HP direct damage, then duration ticks |

## 6. Break, charge, and ultimate

### Break

1. A hit using an enemy weakness increments its Break-hit counter.
2. A minor enemy breaks after a random threshold from **3–5 hits**. Elite
   thresholds are configured as **6–9 hits**.
3. Breaking applies Broken for **2 turns**.
4. A Broken enemy skips its action (scripted AI still advances its action clock).
5. A Broken target takes `2.45×` damage from every damage source, including
   spells, basic attacks, Conductive splash, Burn, Decay, Detonate, and
   Corruption.
6. Breaking the **boss** clears all locked board cells.
7. After the Broken period ends, the hit counter resets when the Break status
   has cleared.

### Charge gain

| Event | Charge |
|---|---:|
| 3-cell matched spell | 5 |
| 5-cell matched spell | 8 |
| 8-cell matched spell | 15 |
| Each special tile included in a matched spell | `6` |
| Basic board attack | 3 |
| Successful Break from an elemental weakness | 20 |
| Gauge maximum | 150 |

Charge is not added while an ultimate is active.

### Ultimate

The player equips one ultimate from Inventory → Ultimates (default **Overdrive**).
The ultimate is available at **100 or more charge**. On activation the gauge
resets to `0` and the equipped skill resolves:

**Overdrive** (original damage burst):

```text
spent charge = current gauge
ratio = clamp((spent charge - 100) / 50, 0, 1)
damage multiplier = lerp(2.75, 3.50, ratio)
```

Other skills (Second Wind, Iron Ward, Bloodlust, Shockwave) use the same charge
spend / threshold but apply heal, shield, ATK buff, or AoE hit instead. See
`UltimateLibrary` / `UltimateResolver`.

## 7. Terrain

Battle terrain is **Primary · Secondary**. Primary comes from the map layer
(`None` / `Snow` / `Forest` / `Desert` / `Volcano`). Secondary is chosen when
the map is generated, stored on the node, and fixed for that node for the run.
Modifiers **compose** (multiply `1 + delta` factors). All terrain buffs and
debuffs apply to the **player only**. Inferno Being’s terrain ritual mutates
the live battle copy mid-fight (flip / retier / retarget, then enforce
≥2 buffs, ≥1 debuff, more buffs than debuffs, no ±ATK on the same element).

Terrain tiers (separate from spell Other multipliers): Low `±10%`, Medium
`±25%`, High `±45%`. ATK mods are element-scoped; DEF and SPD are flat.

### Primary kits

| Primary | Active modifiers |
|---|---|
| **None** | Wind ATK `+10%`; DEF `+10%` |
| **Snow** | Ice ATK `+25%`; Wind ATK `+10%`; Fire ATK `-25%` |
| **Forest** | Wind ATK `+10%`; Earth ATK `+25%`; Fire ATK `-10%`; Ice ATK `-10%`; SPD `+10%` |
| **Desert** | Fire ATK `+25%`; Earth ATK `+10%`; Ice ATK `-25%`; Wind ATK `-10%` |
| **Volcano** | Fire ATK `+45%`; Wind ATK `+10%`; Ice ATK `-25%`; DEF `-10%` |

### Secondary kits

| Secondary | Active modifiers |
|---|---|
| **Mountain** | Wind ATK `+25%`; DEF `+10%`; SPD `+10%`; Lightning ATK `-10%` |
| **Waterside** | Ice ATK `+25%`; Lightning ATK `+10%`; Fire ATK `-25%`; Earth ATK `-10%` |
| **Clearing** | Wind ATK `+10%`; Ice ATK `+10%`; Dark ATK `-10%` |
| **Ruins** | Dark ATK `+25%`; Earth ATK `+10%`; Wind ATK `-10%`; DEF `-10%` |
| **Cave** | Earth ATK `+25%`; Dark ATK `+10%`; DEF `+10%`; Wind ATK `-25%`; SPD `-10%` |
| **Indoor** | DEF `+10%`; Lightning ATK `+10%`; Wind ATK `-25%`; Fire ATK `-10%` |
| **City** | Lightning ATK `+25%`; Dark ATK `+10%`; DEF `+10%`; Earth ATK `-10%`; Wind ATK `-10%` |

Allowed secondaries are filtered per primary (e.g. City on None/Snow/Desert;
Indoor on None/Desert; no Waterside on Desert). The composed name and
description are shown above the battlefield.

## 8. Special board tiles

At the start of a player turn, each special-tile category has a **25%**
independent chance to spawn in an empty board cell. A tile remains for two
player-turn advances unless consumed by a match.

| Tile | Effect on match |
|---|---|
| Heal | Restores `ceil(player max HP × 0.10)` HP to the player |
| ATK/DEF/SPD buff | Increases the selected player stat by `60%` for 3 turns |
| ATK/DEF/SPD debuff | Decreases the selected target stat by `60%` for 3 turns |

Special tiles are consumed with the matched spell. Each one grants **6**
charge, regardless of the matched pattern's cell count.

## 9. Overload

When **Chain Bolt** is matched:

1. Draw **1 extra fragment immediately**.
2. Add **1 Overload debt**.
3. On the next player turn, draw `max(1, 4 - 1) = 3` fragments.
4. Clear the debt after that draw.

## 10. Deadlock: Backlash and Fizzle

A deadlock appears only when all of these conditions are true:

```text
not battle over
not currently casting
no fragment has been placed this turn
spell queue is empty
no hand fragment fits anywhere on the board in any rotation
```

| Choice | Result |
|---|---|
| **Backlash** | Pay HP, clear the board, deal a basic attack using the cleared tile count, then end the turn |
| **Fizzle** | Clear the board with no HP cost or damage, then end the turn |

Backlash cost is:

```text
cost = max(1, ceil(max HP × (0.10 + 0.05 × earlier Backlash uses)))
```

Backlash is refused if `current HP - cost < 1`.

## 11. Enemy resolution

Enemy intent is shown in the battlefield UI (skill name + kind). Resolution
uses `SkillResolver`, not `SpellResolver`.

Enemy turn order of checks:

1. **Broken** — skip action (Break turn processed)
2. Else **Frozen** — skip action; lose Freeze stacks
3. Else **Shock** — 40% chance to skip action
4. Else optional **Corruption** trigger on the enemy, then cast the selected
   skill on the player (or self for Heal)
5. End-of-turn Burn / Decay / Chill / ailment ticks
6. Corruption life steal to the player if Corruption triggered

The current configuration has enemy confirmation disabled:

```text
CONFIRM_ENEMY_ACTIONS = false
```

Therefore enemy skills proceed automatically after the player's turn.

## 12. Controls

| Control | Action |
|---|---|
| Left-click fragment | Select/deselect fragment |
| Drag fragment onto board | Preview and place fragment |
| Left-click board cell | Place selected fragment at that anchor |
| `R` / right-click fragment | Rotate clockwise |
| Left-click enemy | Select current target |
| `Enter` / `Space` | Confirm target or enemy prompt |
| `Esc` | Cancel targeting before the first player spell resolves |
| **Cast** | Resolve queued spells, then the board attack |
| **Reset** | Restore the current turn; after battle, reload the encounter |
| **Reroll hand** | Draw a replacement hand in the debug panel |
