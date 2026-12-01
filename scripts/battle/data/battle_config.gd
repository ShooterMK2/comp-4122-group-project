class_name BattleConfig
extends RefCounted
# ALL balance numbers live here. Tweak freely.

const E := Elements.Element
const BOARD_SIZE := Vector2i(10, 10)

# ---------- General ----------
const HAND_SIZE := 4                    # fragments drawn at the start of each turn
const BASIC_DAMAGE_PER_TILE := 0.25     # damage per tile left on the board when you Cast
const DOT_IGNORES_SHIELD := true        # Burn / Decay / Detonate bypass shield if true
const CONFIRM_ENEMY_ACTIONS := false    # Require confirmation before enemy actions
const OTHER_MULTIPLIER_DEFAULT := 1.0
# Enemy-targeted spells with no authored base still deal this, so every element
# can hit and weakness, strength, and Break apply.
const ELEMENTAL_CHIP_BASE := 1
# Terrain Primary/Secondary kits only.
const TERRAIN_MULT_LOW := 0.10
const TERRAIN_MULT_MEDIUM := 0.25
const TERRAIN_MULT_HIGH := 0.45
# Legacy factor retained for explain/debug; live spells use BattleBalance role coefs.
const SPELL_ATTACK_FACTOR := 0.40
const DAMAGE_RANDOM_MIN := 0.90
const DAMAGE_RANDOM_MAX := 1.15
const ELEMENTAL_MULTIPLIER_DEFAULT := 1.0
const ELEMENTAL_MULTIPLIER_COUNTERED := 1.75
const ELEMENTAL_MULTIPLIER_COUNTERING := 0.65
const DEFENCE_MULTIPLIER_BASE := 100.0
const DEFENCE_REFERENCE_ATTACK := 100.0
const BREAK_MINOR_HITS_MIN := 3
const BREAK_MINOR_HITS_MAX := 5
const BREAK_ELITE_HITS_MIN := 6
const BREAK_ELITE_HITS_MAX := 9
const BREAK_DAMAGE_BONUS := 1.45        # Broken all-damage multiplier = 2.45x
const BREAK_TURNS := 2
const SPECIAL_TILE_APPEAR_CHANCE := 0.25
const SPECIAL_TILE_LIFETIME := 5       # player turns on the board, including the turn it appears
const SPECIAL_TILE_STAT_MULTIPLIER := 0.60
const SPECIAL_TILE_HEAL_FRACTION := 0.10
const SPECIAL_TILE_EFFECT_TURNS := 3
const CHARGE_GAUGE_MAX := 150.0
const CHARGE_LEVEL_1 := 5.0
const CHARGE_LEVEL_2 := 8.0
const CHARGE_LEVEL_3 := 15.0
const CHARGE_BASIC_ATTACK := 3.0
const CHARGE_SPECIAL_TILE := 6.0
const CHARGE_BREAK := 20.0
const ULTIMATE_MIN_MULTIPLIER := 2.75
const ULTIMATE_MAX_MULTIPLIER := 3.50

# ---------- Fire (L1 anchors; runtime scales with P(L)) ----------
const BURN_DAMAGE_PER_STACK := 2        # end of turn: stacks * scaled(this)
const BURN_LOSS_PER_TURN := 1           # stacks lost after each tick
const DETONATE_THRESHOLD := 8           # Burn stacks that auto-detonate
const DETONATE_FIXED_DAMAGE := 20       # L1 auto-detonation damage

# ---------- Ice ----------
const CHILL_SPEED_REDUCTION_PER_STACK := 0.25 # -25% Speed per Chill stack (to discuss)
const CHILL_MIN_SPEED_FRACTION := 0.50        # Speed never drops below 50% of base
const CHILL_LOSS_PER_TURN := 1          # lost at end of the chilled unit's turn
const FREEZE_THRESHOLD := 3             # Chill consumed per conversion
const FREEZE_STACKS_PER_CONVERSION := 1
const FREEZE_LOSS_PER_SKIP := 1         # Freeze stacks lost each skipped turn
const SHATTER_DAMAGE_PER_STACK := 12    # L1 bonus per Freeze stack consumed
const SHATTER_ELEMENTS := [E.FIRE, E.EARTH, E.WIND]   # spells that can Shatter

# ---------- Earth ----------
# Fortify amount and Smite cost / per-point damage are set per spell in DemoSpellLibrary.

# ---------- Wind ----------
const TAILWIND_DAMAGE_PER_STACK := 3    # L1 bonus = scaled(this) * stacks
const TAILWIND_STACKS_CONSUMED := 1     # stacks used by the next spell
const TAILWIND_ELEMENTS := [E.FIRE, E.ICE, E.EARTH, E.WIND]  # "core" elements

# ---------- Lightning ----------
const CONDUCTIVE_DAMAGE_PER_STACK := 4  # L1 bonus = scaled(this) * stacks
const CONDUCTIVE_STACKS_CONSUMED := 1
const CONDUCTIVE_SPLASH_RATIO := 0.5    # adjacent enemies take this share of the hit

# ---------- Dark ----------
const DECAY_DAMAGE_PER_STACK := 2       # L1 end of turn: stacks * scaled(this)
const DECAY_LOSS_PER_TURN := 0          # 0 = Decay persists until converted
const CORRUPTION_THRESHOLD := 4         # Decay consumed per conversion
const CORRUPTION_DAMAGE_PER_STACK := 6  # L1 before the enemy acts: stacks * scaled(this)
const CORRUPTION_STACKS_CONSUMED := 1   # stacks lost after triggering
const CORRUPTION_LIFESTEAL_PER_STACK := 3  # L1 HP restored to the player per stack

# ---------- Deadlock: Backlash / Fizzle ----------
const BACKLASH_BASE_FRACTION := 0.10        # HP cost = this * max HP ...
const BACKLASH_PROGRESSION_FRACTION := 0.05 # ... + this * max HP per earlier Backlash this battle
const BACKLASH_MIN_HP_AFTER := 1            # Backlash is refused if it would leave you below this

# ---------- Speed / turn order ----------
const DUMMY_HEAL_PER_TURN := 10    # Legacy Mend anchor; live enemy heals use ENEMY_HEAL_MAX_HP_FRACTION
const ENEMY_HEAL_MAX_HP_FRACTION := 0.10
const SHIELD_DAMAGE_REDUCTION := 0.40 # Shield reduces one incoming attack by 40%

# ---------- Enemy skill attack tiers (legacy ints; live damage uses BattleBalance coefs) ----------
const SKILL_ATTACK_POWER_VERY_LIGHT := 1
const SKILL_ATTACK_POWER_LIGHT := 2
const SKILL_ATTACK_POWER_MEDIUM := 4
const SKILL_ATTACK_POWER_HEAVY := 7
const SKILL_ATTACK_POWER_VERY_HEAVY := 10

# ---------- Enemy ailments (not StatusTypes); durations stack on re-apply ----------
const AILMENT_POISON_DAMAGE := 4          # L1 anchor; scales with P(L)
const AILMENT_POISON_DEFAULT_TURNS := 3
const AILMENT_SHOCK_CHANCE := 0.20
const AILMENT_SHOCK_DEFAULT_TURNS := 3
const AILMENT_WEAKEN_MULTIPLIER := 0.70   # outgoing damage while Weakened
const AILMENT_WEAKEN_DEFAULT_TURNS := 3
const AILMENT_SLOW_MULTIPLIER := 0.70     # effective Speed while Slowed
const AILMENT_SLOW_DEFAULT_TURNS := 3
const AILMENT_EXPOSE_MULTIPLIER := 1.30   # incoming damage while Exposed
const AILMENT_EXPOSE_DEFAULT_TURNS := 3
const AILMENT_SCORCH_MAX_HP_FRACTION := 0.05  # Scorch: % max HP (does not use P(L))
const AILMENT_SCORCH_DEFAULT_TURNS := 3
const SKILL_STAT_MOD_TURNS_DEFAULT := 3
## Minors cannot re-cast the same buff/debuff/ailment effect sooner than this many turns.
const MINOR_EFFECT_RECAST_COOLDOWN := 6

# ---------- Elite / Boss intervals (own action counts) ----------
const KNIGHT_ULT_INTERVAL := 8
const SOLDIER_HEAL_INTERVAL := 10
const SOLDIER_HEAL_KNIGHT_FRACTION := 0.05
const KNIGHT_ULT_MISSING_SOLDIER_PENALTY := 0.25
const BOSS_ULT_INTERVAL := 13
const BOSS_TERRAIN_INTERVAL := 9
const BOSS_HP_PHASE_INTERVAL := 6
const BOSS_HP_PHASE_THRESHOLD := 0.25
const BOSS_BOARD_LOCK_COUNT := 2
const BOSS_TERRAIN_PLAYER_HEAL_FRACTION := 0.10
