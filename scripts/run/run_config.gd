class_name RunConfig
extends RefCounted

const STARTING_GOLD := 0
const FRAGMENT_DECK_SIZE := 12
const SPELL_DECK_SIZE := 30  # demo showcase: 5 per element (I/II mix + 1 easy III)
const HEALING_POTION_HEAL := 20
const GREATER_HEALING_POTION_HEAL := 50
const BARRIER_CHARM_SHIELD := 4
const PIECES_OF_HP_BONUS := 10
const PIECES_OF_ATK_BONUS := 1
const PIECES_OF_DEF_BONUS := 1
const PIECES_OF_SPD_BONUS := 1
const SHIELD_OF_HERO_BONUS := 3
const FIRE_BOOSTER_SPELL_BONUS := 0.20  # +20% fire spell damage
const ELEMENT_BOOSTER_SPELL_BONUS_PCT := 20  # use_amount percent for element boosters
const STRENGTH_TONIC_ATK := 3
const IRON_SKIN_ELIXIR_DEF := 3
const SWIFT_DRAFT_SPD := 2
const VITALITY_DRAFT_MAX_HP := 30
const GOLD_DUST_AMOUNT := 25
## Deprecated aliases kept for any stray references.
const MINOR_TONIC_HEAL := HEALING_POTION_HEAL
const BLESSED_SIGIL_MAX_HP_BONUS := PIECES_OF_HP_BONUS

# ---------- leveling ----------
const PLAYER_LEVEL_MIN := 1
const PLAYER_LEVEL_MAX := 120
const STAT_BAND_MAX := 500

# Power budget shares of the combat curve (level / gear / consumables).
const POWER_BUDGET_LEVEL := 0.60
const POWER_BUDGET_GEAR := 0.25
const POWER_BUDGET_CONSUMABLE := 0.15

# Fallback flat grants; live grants come from BattleBalance.level_up_grant_*.
const LEVEL_UP_HP := 5
const LEVEL_UP_ATTACK := 1
const LEVEL_UP_DEFENCE := 1
const LEVEL_UP_SPEED := 0.35

# XP tuned so Zone 1 band exit tracks terrain enemy levels.
const BATTLE_XP_BASE := 28
const BATTLE_XP_PER_ENEMY_LEVEL := 9
const MILESTONE_ZONE_EXIT_XP := 160
const MILESTONE_NODE_XP := 20

# Soft overlevel combat curve (gap = encounter_level - player_level)
# Harsh endpoints retuned toward TTK pressure (dealt down / taken up).
const OVERLEVEL_MILD_GAP := 5
const OVERLEVEL_HARSH_GAP := 18
const OVERLEVEL_PLAYER_DEALT_AT_HARSH := 0.45
const OVERLEVEL_DAMAGE_TAKEN_AT_HARSH := 1.85

const LEVEL_UP_GOLD_MIN := 15
const LEVEL_UP_GOLD_MAX := 40
const LEVEL_UP_HEAL_AMOUNT := 25

# Elite / boss victory gold
const ELITE_VICTORY_GOLD := 40
const BOSS_VICTORY_GOLD := 100
