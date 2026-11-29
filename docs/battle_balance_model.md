# Battle Balance Model

Zone 1 demo content uses levels **1–20**. All combat math is parameterized by level \(L\) (and pack/rank) so later zones reuse the same model.

## Locked decisions

| Topic | Decision |
|---|---|
| Power unit | Expected on-level **medium hit** \(P(L)\) |
| Enemy curve | Mild superlinear, exponent **1.1**, calibrated to former L1/L20 anchors |
| TTK targets | Minor **2–4** rounds; elite **5–8**; boss **8–12** |
| Safety \(\mathrm{TTL}/\mathrm{TTK}\) | Minor **≥1.3**; elite **~1.2**; boss **~1.1** |
| Power budget | Level **60%** / gear **25%** / consumables **15%** |
| Status scaling | Most DoTs/flat bonuses scale with \(P(L)\); **Scorch stays % max HP** |
| Pack difficulty \(D\) | \(D = L \cdot M_{\mathrm{rank}} \cdot \sqrt{N} \cdot T\); pack ATK uses \(\sqrt{N_{\mathrm{ref}}/N}\) |
| Overlevel | Harsh gap **18**; endpoints retuned from TTK pressure |
| Harness | In-engine `BalanceHarness` (+ debug button); sheet optional later |

## Reference power \(P(L)\)

\[
P(L) = P_1 \cdot \left(\frac{L + o}{1 + o}\right)^{k}
\]

- \(P_1 = 10\) (medium-hit unit at L1)
- \(o = 10\), \(k = 1.1\)
- Zone 1 samples \(L \in [1,20]\); formula is valid through L120

Role coefficients (same unit):

| Role | \(C\) |
|---|---:|
| Spell 3-cell | 0.60 |
| Spell 5-cell (medium) | 1.00 |
| Spell 8-cell | 1.60 |
| Skill Very Light | 0.25 |
| Skill Light | 0.50 |
| Skill Medium | 1.00 |
| Skill Heavy | 1.75 |
| Skill Very Heavy | 2.50 |

Outgoing core (before defence / element / random / break):

\[
\mathrm{base} = C \cdot P(L_{\mathrm{attacker}}) \cdot \frac{\mathrm{ATK}}{\mathrm{ATK}_{\mathrm{ref}}(L)}
\]

Player spells still apply terrain, ultimate, element-spell mults, then the shared multiplier path. Enemy skills use the same \(C \cdot P\) core with the shared defence/overlevel path.

`BattleConfig` L1 anchors for Burn, Decay, Shatter, etc. scale as:

\[
\mathrm{amount}(L) = \mathrm{ceil}\left(\mathrm{anchor}_{L1} \cdot \frac{P(L)}{P(1)}\right)
\]

## Enemy / player stat curves

Enemy baseline (before kind bias × spawn jitter × pack ATK scale):

- HP: \(50 + 170 \cdot u(L)^{1.1}\)
- ATK: \(3 + 25 \cdot u(L)^{1.1}\)
- DEF: \(1 + 13 \cdot u(L)^{1.1}\)
- SPD: \(2 + 4 \cdot u(L)^{1.1}\)

where \(u(L) = (L-1)/19\) for the Zone 1 calibration span (continues for \(L>20\)).

Player expected combat stats (level share of budget) grow from base (100 HP / 5 ATK / 3 DEF / 4 SPD) toward band-appropriate power; level-up grants are derived from curve deltas × 60% budget.

## Pack difficulty

\[
D = L \cdot M_{\mathrm{rank}} \cdot \sqrt{N} \cdot T
\]

- Minor \(M=1.0\), Elite \(M=1.8\), Boss \(M=2.5\)
- Reference pack size \(N_{\mathrm{ref}}=2\)
- Per-actor ATK scale: \(\sqrt{N_{\mathrm{ref}}/N}\) so larger packs do not get free total EDPR linear in \(N\)

## XP / overlevel

XP and level-up totals are tuned so Zone 1 exit level tracks terrain bands (Desert ~12–16, boss ~16–20). Overlevel ease-in \(t=(g/18)^2\) remains; harsh endpoints favor TTK pressure without hard walls.

## Code map

| Concern | Primary file |
|---|---|
| \(P(L)\), curves, \(D\), grants | `scripts/run/battle_balance.gd` |
| XP / overlevel / level-up picks | `scripts/run/level_progression.gd`, `scripts/run/run_config.gd` |
| Role coefs / L1 status anchors | `scripts/battle/data/battle_config.gd` |
| Spell / skill damage | `damage_calculator.gd`, `skill_resolver.gd` |
| Status ticks | `turn_resolver.gd`, `spell_resolver.gd`, `ailment_system.gd`, `status_system.gd` |
| Pack build | `scripts/content/encounters/zone_encounters.gd` |
| EV dump | `scripts/debug/balance_harness.gd` |
