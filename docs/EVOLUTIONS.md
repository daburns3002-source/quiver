# Card evolutions

Owner, 2026-12-05, after "what can make the game more fun": builds that feel
like discoveries. All eight proposals were picked, with the gold card dealt
face down. Then "card evolutions should also work with legendary cards" and
"as many as possible": sixteen more, so that **every Legendary the draft deals
evolves**. That makes **24** in all. The same day Second Wind was taken out
of the cards (`benched`; its revive stays in the code).

## The rule

- An evolved card names its pair in `Ability.evolvesFrom` (`Config/Abilities`).
  It is **ready** once the **first card is at its cap** and the **second is
  held at any level** (`Combat/Evolutions.pairHeld`). One-level cards (Phoenix
  Arrow, Black Hole, Gravity Well) are at their cap as soon as they are held.
- It is never dealt by rarity. While it is ready it takes the **middle slot of
  every hand**: level-ups, Valkyries, Endless floors and rerolls
  (`Loadout.rollOffer`), never an Angel's stat-or-heal. Skipping it does not
  lose it; it comes back next hand.
- Taking it **removes the pair** from the loadout. From then on it counts as
  **both at their cap** (`Evolutions.expand`, read by `AbilityEffects` on
  both sides and by the client's `UpgradeFx.level`), plus its own effect. The
  pair is never dealt again (`Evolutions.absorbedBy`). Since the partner is
  counted at its cap, taking an evolution early also maxes that card.
- Only drafted cards count toward a pair. A weapon's innate card or the
  class's own does not.

## The eight

| Class | Evolution | Pair (first at its cap) | What it adds |
|---|---|---|---|
| Ranger | Starburst Volley | Blast Arrows + Diagonal Arrows | diagonal arrows deal full damage; blasts 1.5× as wide; gold rays |
| Ranger | Sunfire Phoenix | Blaze + Phoenix Arrow | a phoenix every 4th volley (was 8th), 1.4× as big and white-gold; its fire 2.7 wide for 4 s |
| Arcanist | Event Horizon | Black Hole + Gravity Well | a black hole every 4th cast (was 7th); pulls from 16 studs (was 8); implodes within 7 for 3.6× (was 5, 2.4×) |
| Arcanist | Deep Freeze | Frost Orb + Root Hold | a chilled enemy hit again is frozen in ice for 1.5 s and takes +25%; once per 4 s; bosses are slowed instead |
| Warden | Steel Tempest | Whirlwind + Blade Storm | every spin throws three Blade Storm swords out in a star |
| Warden | Earthsplitter | Shockwave + Heavy Blade | the slam's wave is twice as wide; its crack erupts 0.55 s after the wave for 60% of the blow |
| Assassin | Hemorrhage | Bleed + Serrated Edge | a crit tears every bleed open: what it had left × 1.5, at once, in a red burst |
| Assassin | Blade Halo | Phantom Blades + Fan of Knives | twice the ghost daggers; the fan throws them as a 150° ghost fan, and they return 0.9 s later |

### The Legendary sixteen

| Class | Evolution | Pair (first at its cap) | What it adds |
|---|---|---|---|
| Ranger | Arrow Storm | Multishot + Rain of Arrows | a rain every 3rd volley (was 6th), 20 arrows (was 12) within 6.5 (was 4.5) |
| Ranger | Deadeye | Sniper Shot + Headhunter (Precision until 2026-12-05) | every 3rd shot is a guaranteed crit (was every 7th) |
| Ranger | Spectral Legion | Front Arrow + Ghost Quiver | two ghost archers, 2.8 studs either side of where the one stood |
| Arcanist | Twin Turrets | Twin Cast + Arcane Turret | a second crystal on the other side; each casts a pair of orbs |
| Arcanist | Storm Seeker | Chain Lightning + Tracking Eye | every hit arcs on 2 more times |
| Arcanist | Orbit Nova | Bigger Orbs + Orbiting Orb | twice the circling orbs |
| Arcanist | Stasis Field | Mana Flow + Time Dilation | kill fields 1.5× as wide, lasting twice as long |
| Arcanist | Prism Cascade | Split Orb + Prismatic Burst | twice the seeking shards |
| Arcanist, Assassin | Meteor Shower | Lightfoot + Starfall (Precision until 2026-12-05) | the falls come twice as often |
| Warden | War Frenzy | Quick Hands + Battle Cry | up to 10 stacks (was 5), lasting 6 s (was 4) |
| Warden | Mirror Guard | Parry + Riposte | every shot a swing knocks down is thrown back at its shooter (Riposte's throw) |
| Warden, Assassin | Guillotine | Sunder + Execute | a blow on an enemy under Execute's line kills it outright, bosses excepted |
| Warden, Assassin | Spirit Legion | Long Reach + Vengeful Spirit | a kill raises two swords; up to four at once (was two) |
| Warden, Assassin | Soul Reaper | Bloodthirst + Reaper's Harvest | a kill takes 90% off the next swing's wait and heals three times as much |
| Assassin | Assassinate | Backstab + Death Mark | the marked enemy takes Backstab from any side, and twice the mark |
| Every class | Soul Web | Vitality + Soul Chain | a hit links twice as many others |

No card is in two evolutions that one class can be dealt. Taking one
evolution removes its pair, so a shared card would quietly lock the other
evolution out. `tests/Evolutions.spec` checks this, and also checks that every
Legendary the draft deals is in an evolution.

Numbers: `Balance.Player.evolutions`. Server code: the evolution's flag on
`UpgradeStats` or `MeleeStats` (`AbilityEffects`), read where its pair already
acts: `ClassUpgrades` (phoenix, black hole, swords), `MeleeSystem` (wave,
crit), `ProjectileSystem` + `EnemyManager.freeze` (ice), `AssassinUpgrades`
(fan, ring), `Burning.rupture` (bleed).

## How it looks

- **In the draft** (`UI/Cards/DraftScreen`, `MythicReveal.buildEvolutionBack`)
  the card is dealt face down, like a Mythic. Its back is the gold crystal
  with the pair's two icons and a plus. It shakes, flips with a flash and gold
  rays, the panel deepens to gold, **EVOLUTION!** pops over it, and gold
  lightning runs round its face. The Legendary sound plays at the reveal.
- **The face** (`CardBuilder`) is the gold Legendary crystal with
  **EVOLUTION** where the rarity goes and a gold **EVOLVED!** sticker. The
  tile shows its own icon (all 24 drawn by Codex in the set's style with a gold
  glow, owner 2026-12-05: `assets/concepts/blocky/ui/cards/evolution_cards_prompts.py`,
  composed on the Legendary tile). Below the icon sit its pair's two icons on
  gold discs, with a plus between them.
- **In the fight** (`Fx/Upgrades/EvolutionFx`, `RangerBuildFx`, `WardenFx`,
  `AssassinFx`): gold starburst rays on every blast; a white-gold phoenix; a
  bigger black hole; enemies frozen in ice blocks that shatter; a steel ring
  as the swords leave; a glowing magma crack that erupts; a red burst; ghost
  daggers flung out and spiralling back. Most of the Legendary ones are drawn
  by their Legendary's own effect, just more of it: the server sends the
  bigger rain, the second ghost, the wider field and the extra shards. Twin
  Turrets raises a second crystal (`ArcanistBuildFx`, `TwinTurrets`), and
  Guillotine drops a blade of light on the enemy it finishes.

Rules pinned by `tests/Evolutions.spec`.
