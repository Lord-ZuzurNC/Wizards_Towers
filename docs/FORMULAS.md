# Formulas — Wizards Towers

Every number the game computes rather than authors lives here, written once.
Other documents state the rule in words and point here for the arithmetic.

- [Formulas — Wizards Towers](#formulas--wizards-towers)
  - [How to read this document](#how-to-read-this-document)
  - [World and Monolith](#world-and-monolith)
  - [Wizard progression](#wizard-progression)
  - [Combat](#combat)
  - [Magic](#magic)
  - [Enemies](#enemies)
  - [World bosses](#world-bosses)
  - [Dungeons](#dungeons)
  - [Cards](#cards)
  - [Economy](#economy)
  - [Flags](#flags)
  - [Score and reincarnation points](#score-and-reincarnation-points)
  - [Endings](#endings)
  - [Missing formulas](#missing-formulas)

## How to read this document

Each formula gives its inputs, its result, and the document holding the rule it serves.
Names in `code` are the identifiers from `GLOSSARY.md`.
A ⬜ marks a formula the design needs but nobody has written yet; they are gathered in the last section.

**Integers by default.**
A result shown to the player, or compared to a threshold, is rounded down unless the formula says otherwise.

## World and Monolith

**Floors.**

```text
floor_count = current_wizards - 1
```

Source: `GLOSSARY.md`, Monolith.
A floor exists only once the population reaches it, and disappears from play if the population falls.

**Artifacts dealt at generation.**

```text
artifacts_on_floor(f) = 2   if f in {10, 20, 30, 40}
                        1   otherwise,  for f in 1..49
artifacts_per_world   = 49 + 4 = 53
```

Source: `ARTIFACTS.md`.
Every possible floor receives its Artifacts at generation; a floor not yet unlocked holds them dormant.

**World queue.**

```text
wizards_required(t) = max(10, 20 - max(0, t - 5))      t in whole minutes since the queue opened
```

Source: `GLOSSARY.md`, queue.

## Wizard progression

**Target level.**

```text
a wizard who plays the whole run reaches about wizard_level 30, on average
```

There is no level cap; the XP curve is built so this target holds, and the curve itself becomes the ceiling.
Thirty levels give about thirty card choices over eight days, about one per hour of play; see `CARDS.md`.
Dungeon level ranges, up to 25 – 32, are set against it.

**Stat growth.**

```text
health        = 100 + 10 × (wizard_level - 1)
power         =  10 +  1 × (wizard_level - 1)
magic_defence =  10 +  1 × (wizard_level - 1)
luck          =   5 + floor((wizard_level - 1) / 4)
speed         = 100                                      never grows with level
```

This is the automatic part of a level-up; the card chosen at each level-up comes on top.
Growth is linear, a starting point to tune once fights can be measured.
Cards, weapons, flags and Artifacts stack on top of these base values.

**Base mana pool.**

```text
base_mana_pool = round(100 + 4 × (wizard_level - 1) + 84 × ln(wizard_level) / ln(30))
mana_pool      = base_mana_pool + tower income
```

A logarithmic curve on top of four points per level: every level adds a felt amount, the early ones the most, from +21 at level 2 down to about +5 from level 15 on.
It triples from 100 at level 1 to 300 at the level-30 target, and keeps rising beyond.
Spell costs, corruption drains and mana income are sized against this scale.

**Weight limit.**

```text
weight_limit = 31 + (wizard_level - 1)
```

The size of the weight bar, a stat of its own, separate from the mana pool since 2026-11-07.
The heaviest possible spell weighs 52, five legendary runes at the top weight of each attribute, so the limit fits 60 % of it at level 1 and all of it at level 22.
Tomes add headroom on top.

**Grimoire positions.**

```text
grimoire_positions = min(10, 1 + floor((wizard_level - 1) / 3))
```

Source: `GLOSSARY.md`, Grimoire position.
One position every three levels, each beyond the first costing one mana-stone to unlock.
Ten is the cap, reached at level 28; the key casting each is in `TECH_STACK.md`, section *Controls*.

| `wizard_level` | health | power | magic defence | Share of a hit blocked | luck | Base mana pool | Weight limit | Grimoire positions |
| -------------: | -----: | ----: | ------------: | ---------------------: | ---: | -------------: | -----------: | -----------------: |
|              1 |    100 |    10 |            10 |                   14 % |    5 |            100 |           31 |                  1 |
|              4 |    130 |    13 |            13 |                   18 % |    5 |            146 |           34 |                  2 |
|              7 |    160 |    16 |            16 |                   21 % |    6 |            172 |           37 |                  3 |
|             10 |    190 |    19 |            19 |                   24 % |    7 |            193 |           40 |                  4 |
|             16 |    250 |    25 |            25 |                   29 % |    8 |            228 |           46 |                  6 |
|             22 |    310 |    31 |            31 |                   34 % |   10 |            260 |           52 |                  8 |
|             28 |    370 |    37 |            37 |                   38 % |   11 |            290 |           58 |                 10 |
|             30 |    390 |    39 |            39 |                   39 % |   12 |            300 |           60 |                 10 |

A wizard at level 10 roughly matches a veteran enemy, and at the level-30 target blocks about what a champion blocks, before any card.

**XP curve.**

```text
xp_to_level_up(L) = 100 × L      XP needed to go from wizard_level L to L + 1, for L in 1..29
xp_cumulative(L)  = 100 × L × (L - 1) / 2
```

Source: `GLOSSARY.md`, wizard level; `CARDS.md`.
Linear per level, so the climb never jumps: level 1 → 2 costs 100 XP, level 29 → 30 costs 2 900 XP, and the level-30 target costs 43 500 XP across the whole run.
Against `xp(kill) = health / 2`, that is about 1 088 common kills, spread across combat, quests and mazes — the mixed diet that gives the **30** card choices their 'about one per hour of play' pace over the roughly 30 hours of active play an 8-day run expects from a tester.

## Combat

**Damage is multiplicative.**

```text
damage = max(1, raw_damage × K / (K + effective_magic_defence))   K = 60, rounded down
effective_magic_defence = magic_defence × (1 - penetration)      penetration in [0, 1]
```

Defence never brings a hit to zero, and each point of `magic_defence` adds the same amount of survival.
Rounding down alone would break that promise for small hits, so a hit that lands always deals at least 1.
`K` is the defence that halves a hit: at 60, a champion's 40 `magic_defence` blocks 40 % of a hit.
Penetration is how Stone ignores a portion of defence and Rust ignores all of it.

**Raw damage.**

```text
raw_damage        = element_magnitude × power / 10
element_magnitude = base_magnitude(element) × magnitude_multiplier(rarity)      see RUNES.md, Element
```

Source: `RUNES.md`, Element.
Magnitude lives on the Element rune alone: Element already decides what the damage *is*, so it also decides how much of it there is, before Shape, Duration and Effect reshape its delivery.
Dividing by 10 anchors the scale to the level-1 baseline: at `power` 10, `raw_damage` equals `element_magnitude` exactly, and it grows with `power` from there — about ×2 by level 11, ×3.9 at the level-30 target.

**Hazards.**

```text
hazard_raw_damage = 6                                   so 5 to a level-1 wizard
hazard_damage     = max(1, hazard_raw_damage × K / (K + effective_magic_defence))
hazard_interval   = 3 s, so 90 simulation ticks
```

Dealt at each hazard hit to every combatant standing on the ground, with the rune's side effect, which runs its usual time after the combatant steps off.
Ember on a rift bank in summer, Rime on the glacier in winter.
Source: `WORLD_MAP.md`, section *Hazards*.

A level-1 wizard standing still on a hazard dies in a minute: the ground is a pressure to move, not a trap.
The side effect never lapses between two hits while the combatant stands there.
The `element_magnitude` of a common Ember or Rime (12, see `RUNES.md`), twice a second, was dropped: it killed a level-1 wizard in five seconds.
A hazard never scales with `power`, since nobody casts it.

**Ember's burn.**

```text
burn_duration = 3 simulation seconds after the last hit
burn_tick     = every 0.5 s for a spell's burn; on the hazard's own beat for a hazard's
burn_damage   = round(0.3 × raw_damage) per tick, through the same defence formula as the hit that applied it
```

**Rime's slow.**

```text
slow_duration = 2 simulation seconds after the last hit
slow_amount   = 30 % of speed
```

Source: `WORLD_MAP.md`, Hazards; `RUNES.md`, Ember and Rime.
A hazard's burn therefore hits once after the combatant steps off.

**Luck.**

```text
crit_chance      = 1 % × luck
better_drop      = 0.2 % × luck      chance that a drop comes one rarity higher
```

⬜ What a crit multiplies damage by.
Proposed: `1.5 + 0.02 × luck`, so ×1.6 at level 1 and ×1.74 at level 30.
The alternative, +10 % per point of `luck`, grows on both sides at once: at 30 `luck`, three hits in ten would deal four times their damage.

## Magic

**Rune rarity.**

| Rarity        | Magnitude | Weight |
| ------------- | --------: | -----: |
| **common**    |      ×1.0 |   ×1.0 |
| **rare**      |      ×1.6 |   ×1.4 |
| **legendary** |      ×2.5 |   ×2.0 |

```text
rune_magnitude = common_magnitude × magnitude_multiplier(rarity)
rune_weight    = common_weight    × weight_multiplier(rarity)
```

Source: `RUNES.md`.
Magnitude grows faster than weight, so a rarer rune is always worth its extra weight.

**Weight bar.**

```text
spell_weight   = Σ rune_weight over the spell's runes
weight_bar_max = weight_limit + headroom granted by a tome
headroom       = weight_bar_max - spell_weight
```

Source: `GLOSSARY.md`, weight bar.
The bar runs from 1 to the wizard's weight limit, not their mana pool, and no figure is ever shown to the player.

**Mana cost.**

```text
mana_cost = max(1, round(0.6 × spell_weight ^ 1.3))
```

Source: `RUNES.md`.
A convex curve: weight is cheap to add in small amounts and expensive in large ones, so a cheap two-rune spell stays cheap and the heaviest five-rune builds cost real mana even on a full pool.
The lightest legal spell, `Bolt` + an Element + `Instant` at weight 4, costs about 4 mana; the heaviest possible spell, weight 52, costs about 102 — a third of a level-30 wizard's 300-mana pool.

**Cooldown.**

```text
cooldown = base_cooldown(duration) × cooldown_multiplier(element)      seconds
```

| Duration      | `base_cooldown` |
| ------------- | --------------: |
| **Instant**   |            1.0s |
| **Brief**     |            1.5s |
| **Delayed**   |            1.5s |
| **Sustained** |            1.0s |
| **Lingering** |            2.5s |
| **Echoing**   |            3.0s |
| **Eternal**   |            5.0s |

| Element weight | `cooldown_multiplier` | Elements                            |
| -------------: | --------------------: | ----------------------------------- |
|              2 |                  ×1.0 | Ember, Rime, Spark, Gale            |
|              3 |                 ×1.15 | Stone, Verdure, Brine, Gloom, Toxin |
|              4 |                  ×1.3 | Radiance, Ichor                     |
|              5 |                  ×1.5 | Null, Unmaking                      |
|              5 |                  ×1.8 | Rust                                |

Source: `RUNES.md`, Duration and Element.
Rust is split out of the weight-5 row on its own: it already ignores magic defence entirely, and `RUNES.md` already names it the longest cooldown of any element.
`Sustained` keeps a short base cooldown because its own cost is paid per tick while held, not at the cast; see `GLOSSARY.md`, spell slot.

## Enemies

**Tier baselines.**

| Tier         | health | power | magic defence | speed | luck |
| ------------ | -----: | ----: | ------------: | ----: | ---: |
| **critter**  |     30 |     4 |             2 |   110 |    1 |
| **common**   |     80 |     9 |             5 |   100 |    2 |
| **veteran**  |    200 |    18 |            12 |   100 |    3 |
| **elite**    |    450 |    34 |            22 |   105 |    5 |
| **champion** |    900 |    60 |            40 |   100 |    8 |

```text
enemy_stat ∈ [0.75 × tier_baseline, 1.25 × tier_baseline]
```

Source: `ENNEMIES.md`.
Guardians use the same baselines and the same band, see `SPIRITS_GUARDIANS.md`.

**Seasonal enemies.**

```text
weak season    : every stat × 0.8
strong season  : every stat × 1.2
appears/present: every stat × 1.0
```

Source: `ENNEMIES.md`, Scaling across the four seasons.

Enemies never grow with the run: no enemy gains anything for surviving a season.

**Kill rewards.**

```text
xp(kill)   = health / 2
gold(kill) = health / 20
```

Provisional: health is the one number every enemy already has, and it measures the effort a kill takes.
A champion is worth 450 XP and 45 gold; a full dungeon, from about 675 XP for The Hollow Crypts to about 1 960 XP for The Sunken Abbey.

## World bosses

**Season scaling.**

```text
boss_stat = table_stat × 1.25 ^ seasons_survived
```

Applies to `health`, `power`, `magic_defence`, `mana_pool` and `luck`; `speed` never scales.
Season-locked bosses are exempt, since they never cross a season boundary.

```text
rootbound_stat = table_stat × (1.25 × 1.15) ^ seasons_survived = table_stat × 1.4375 ^ seasons_survived
```

Source: `WORLD_BOSSES.md`, Season scaling.

**Contribution tickets.**

```text
contribution(w) = a × part(damage_dealt, w) + b × part(healing_done, w) + c × part(damage_taken, w)
part(x, w)      = x(w) / Σ x over every wizard who fought        0 when nobody did any x
a = 1.0, b = 0.9, c = 1.1
tickets(w)      = contribution(w)
```

```text
share(w)      = tickets(w) / Σ tickets over every wizard who fought
gold(w)       = gold_pool × share(w)
xp(w)         = xp_pool   × share(w)
rune winners  = the three wizards with the most tickets
```

```text
P(w wins a stone) = tickets(w) / Σ tickets over the wizards who chose Want
```

Source: `WORLD_BOSSES.md`, Rewards and the kill.
A wizard who has not answered when the stone draw closes counts as Want.

Each term is the wizard's share of the group's total, not a raw amount: a group deals the boss's whole health in damage but heals far less, so raw amounts would bury healing under damage.
`damage_taken` counts every hit the wizard takes from the boss itself, whoever the boss was aiming at, so drawing its attention counts; damage from anything else in the fight does not.
Standing in harm's way on purpose does earn tickets, and that is accepted: a hit one wizard takes is a hit another does not.
Tickets add up across the run and feed the score, see below; a world boss grants no RP directly.

**Reward pools.**

```text
xp_pool   = health_at_death × 2.5
gold_pool = health_at_death / 4
```

Provisional: five times the rate of an ordinary kill, the premium for a fight no wizard wins alone.
`health_at_death` includes season scaling, so a boss left to grow pays more.
In a group of ten, an average wizard takes about what a full mid-level dungeon gives, and the top contributor about twice that, plus a rune.
The pool never grows with the number of wizards: a crowd shares the same pool, so wizards in a fight have reason to thin out their rivals before the boss dies.

## Dungeons

**Gilded Hoard, Gold Wraiths.**

```text
gold_rank = the wizard's rank by carried gold among living wizards of the world, frozen on entry
```

| `gold_rank` | Gold Wraiths gain  |
| ----------- | ------------------ |
| 1 – 4       | ×2 `power`         |
| 5 – 8       | ×2 `magic_defence` |
| 9 – 14      | ×2 `health`        |
| 15 and over | nothing            |

Source: `DUNGEONS.md`, The Gilded Hoard.
The Wraith count per room is fixed; only the rank scales them.

**Dungeon draw.**

```text
dungeons_per_run = 20, distinct, drawn at generation
open(d)          = whole run           ordinary dungeon
                   its own season only season-gated dungeon
```

Source: `DUNGEONS.md`, What a dungeon is.
The catalogue holds 30, so a world draws two dungeons in three.

```text
votes(d) = 1 + dungeon cards for d in the decks of every wizard in the world's queue
P(d)     ∝ votes(d), drawn without replacement until 20 are drawn
```

The same vote applies to mazes, with maze cards, each time a season replaces its solved mazes.
Source: `CARDS.md`, Special cards.

**Completions and rest.**

```text
completions(wizard, dungeon) ≤ 1                       so at most 20 dungeons per wizard per run
ordinary dungeon : closed to everyone for 1 h after each completion, then reopens for the others
season-gated     : closed for the rest of the run after its first completion
```

**Mazes.**

```text
open mazes at the start of each season = 10
completions(maze)                      = 1, then it closes for good
at each new season                     : every solved maze is replaced elsewhere, with a new puzzle
```

At most 40 mazes are solved over a run, one wizard each.

**Stones.**

```text
season-gated dungeon : mana-stone and life-stone, guaranteed to its single completer
ordinary dungeon     : P(mana-stone) = 15 %, P(life-stone) = 8 %      proposed
```

Every completion rolls, and since a wizard completes each dungeon once, a wizard doing all 20 expects about 3 mana-stones and 1.6 life-stones from dungeons.

## Cards

**Lock price.**

```text
lock_price(n) = base_lock_price × lock_multiplier ^ n      n = locks already bought this run
```

Source: `CARDS.md`.
A reroll costs one mana-stone and an extra pick one life-stone, always.

**Card rarity.**

```text
rarity rolled when a Stat or Mana card is drawn: common 85 %, rare 10 %, legendary 5 %
stat and mana cards only : bonus × 1.0 common, × 1.5 rare, × 2.0 legendary
```

⬜ `base_lock_price` and `lock_multiplier`.

## Economy

**Escalating price.**

```text
price(type, n) = base_price(type) × multiplier(type) ^ n
```

`n` counts every purchase of that type this run, including holdings since sold or lost, and never resets.
Source: `GLOSSARY.md`, escalating price.

⬜ `base_price` and `multiplier` for each purchase type, set once combat and dungeon gold is known: easy early, steep fast, so that a wizard holding seven or eight villages is very wealthy.
⬜ Whether tower upgrades count per tower or per wizard, see `UPGRADES_TOWER.md`.

## Flags

```text
flag_end = min(raised_at + 24 h, end of the current season, the wizard's death)
```

| Flag           | Bonus while flown                  |
| -------------- | ---------------------------------- |
| **truce flag** | +10 % `magic_defence` and `health` |
| **war flag**   | +10 % `power` and `speed`          |

Source: `GLOSSARY.md`, flag.


## Score and reincarnation points

Nothing grants RP directly.
Dungeons, mazes, world bosses, floors and kills raise the **score**, and the score converts into RP once, when it is banked at the wizard's death or at the end of the run.

```text
score = Σ weight(i) × component(i)
RP    = conversion(score)
```

| Component            | Counted as                                          |
| -------------------- | --------------------------------------------------- |
| Contribution tickets | Total accumulated over the run.                     |
| Villages             | Villages owned, plus their upgrades.                |
| Towers               | Towers owned, plus their upgrades.                  |
| Floors               | Floors held, counted once per season each was held. |
| Dungeons and mazes   | Completions.                                        |
| `wizard_level`       | At banking.                                         |
| Raids                | Floors taken from another wizard.                   |
| Kills                | Wizards killed.                                     |
| Gold rank            | At banking.                                         |

```text
score_gain = gain × 0.25      while the world is in overtime
             gain             otherwise
```

Source: `GLOSSARY.md`, overtime and score.

⬜ `weight(i)` for each component, and which components go through a ratio.
⬜ `conversion`, from score to RP.
The winner's bonus is tied to taking the ROOF.
⬜ The size of that bonus.

## Endings

**Sudden death.**

```text
minimap_size(m) = original_size × (1 - 0.10 × (m - 5))      for 5 ≤ m ≤ 15
                  original_size                             for m < 5
```

`m` is whole minutes since the ROOF fight began; the minimap reaches zero at minute 15.
The minimap is the ROOF's arena, a rectangle of 120 × 60 tiles to begin with, shrinking toward its centre on both axes alike.
Source: `GLOSSARY.md`, sudden death.

## Missing formulas

Gathered here so they can be answered in one pass, roughly in the order the game needs them.

| Formula                                         | Needed by                     | Blocks                   |
| ----------------------------------------------- | ----------------------------- | ------------------------ |
| Crit damage, from `luck`                        | every fight                   | Spark, crits             |
| `base_price` and `multiplier` per purchase type | `UPGRADES_*.md`, `WEAPONS.md` | the whole economy        |
| Score weights and RP conversion                 | `GLOSSARY.md`                 | meta-progression         |
| Stone drop chances                              | `DUNGEONS.md`                 | Grimoire pace            |
| `base_lock_price` and `lock_multiplier`         | `CARDS.md`                    | the card choice          |
