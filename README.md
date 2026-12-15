# Open Arena Framework

An open-source, data-driven 3D arena framework built with Godot 4. The long-term goal is a community-driven platform where characters, maps, and leagues live in the community, while official infrastructure stays small and transparent.

> **Status: combat spike.** The repository contains a Godot shell, CharacterData v0.1, and a LAN 1v1 combat spike with two v2 characters: a dual-blade swordsman with a returning short sword, a cross-guard and a stacking wind passive, and a staff mage with a posture-based orb, crescent sweep, moon-mirror guard and moonlit-charge passive. It also has a third-person mouse camera, status effects, hit feedback, jump, dodge/stamina, toggle leg-tuck/crouch, health, rounds, and rematch. The v2 character and weapon models are displayed in-game through CharacterVisual with hand-mounted weapons, hip scabbards, and a static base pose; formal skeletal animation is still pending. There is no character editor yet.
>
> Current controls, test commands, known limitations, and next steps are recorded in [PROJECT_STATE.md](PROJECT_STATE.md).

## Why this project

- **Fully open development.** Code, data formats, and tooling are open. The community can inspect, fork, self-host, and run its own leagues.
- **Data-driven characters.** The goal is that adding a new character requires data and assets, not new game code.
- **Community content first.** The first version ships two official characters as proof of the framework. Community-created characters and maps come next.
- **No official gatekeeping for informal play.** Players can run custom rooms and community leagues with their own rules. An official ranked mode is a later, separate, and optional service.

## First playable scope

- One compact arena map.
- Two official characters sharing one humanoid rig.
- Three active skills and one passive per character.
- 1v1 rooms: host / join, direct connect, version check.
- Windows build first.
- **Not** in the first playable: accounts, automatic matchmaking, official ranked, character editor, website.

## Character data

Characters are data packages, not character-specific code. Schema v0.1 is documented in [docs/character-schema.md](docs/character-schema.md).

Two packages currently live under `content/characters/`, both using the shared humanoid rig in [content/rigs/humanoid_a.json](content/rigs/humanoid_a.json):

- `blue_warrior`: the host's blue dual-blade swordsman. Slot 1 is a data-driven `blade_combo` (three-hit ground combo with a 1 m first-stage lunge, plus an airborne spin); slot 2 (`Q`) is `boomerang_blade`; slot 3 (hold `E`) is a cross-guard with a perfect parry; the passive is `combo_momentum`.
- `red_mage`: the red client staff mage. Slot 1 is a data-driven `staff_cast` (posture-based orb and 3 m backward dash); slot 2 (`Q`) is `staff_sweep`; slot 3 (hold `E`) is a moon-mirror guard that reflects orbs on a perfect parry; the passive is `empowered_cast`.

Validate them with:

```text
python tools/validate_characters.py
```

Both packages include their v2 model files in `content/characters/<id>/models/`: a 50-bone character rig with finger bones, individual weapon GLBs, and Godot-extracted 2048 PBR textures. The game displays them through `CharacterVisual` with a static base pose, hand-mounted weapons/scabbards, and the 180-degree model-wrapper rotation; capsule and box-weapon visuals remain only as fallback. Attack, guard, and traversal skeletal animation clips are still to be authored. Movesets and their grey-box implementations are documented in [docs/movesets.md](docs/movesets.md), [docs/blue-warrior.md](docs/blue-warrior.md), and [docs/red-mage.md](docs/red-mage.md).

## Combat and network spike

The current build includes a LAN 1v1 grey-box combat spike: Host / Join, direct IP + port, protocol 11 / game 0.12.0 handshake, host-authoritative movement and attacks, third-person mouse camera, jump, right-click dodge with invulnerability and stamina, toggle air leg-tuck / grounded crouch (crouch speed 2/3), health, first-to-two rounds, and rematch. Blue has a three-hit sword combo (the first stage lunges 1 m, the third hit knocks the target up for 0.5 s), an airborne spin that reflects projectiles, a Q returning short-sword throw, an E cross-guard with a perfect parry, and the stacking Wind passive. Red fires a stunning orb on the ground or in the air with posture-based hit rules, can dash 3 m backward by pressing jump during the post-cast window, Q sweeps in a 150-degree arc with knockback, holds E for a moon-mirror guard that reflects orbs on a perfect parry, and charges the next orb after a completed backdash. Attacks no longer block ordinary movement; Blue can also jump during attacks (Red's cast still uses Space as its backstep input). Both characters have 6 stamina and regenerate 1/s; a dodge costs 3 and is invincible for 0.2 s (Blue 1.0 m, Red 2.0 m). Guards cost 1 stamina to start, drain while held, and break at 0.

The two characters come from CharacterData packages (`blue_warrior` and `red_mage`). All three active slots, their guards, and their passives are wired in; the v2 models are displayed with a static base pose, while formal skeletal animation is still pending.

Controls: `WASD` camera-relative movement, mouse look, left mouse button attack, `Q` slot 2, hold `E` to guard, right mouse button dodge in the held WASD direction (Blue 1.0 m / Red 2.0 m), `SPACE` jump, `SHIFT` toggle crouch on ground / toggle leg-tuck in air, `R` rematch, `ESC` release mouse. Blue chains three ground sword stages with LMB and uses LMB while tucked in mid-air for the spin slash. Red fires with LMB, on the ground or in the air; the orb's hit table depends on the caster's launch posture and the target's posture at impact (crouched targets only take crouch-cast orbs; tucked-air targets only take air-cast orbs). `SPACE` during startup/active/hold of a cast is the backstep input, and after the cast returns to idle it jumps normally. Attacks no longer block movement; Blue can jump during attacks. See [docs/movesets.md](docs/movesets.md) for guard, off-slot, and passive rules.

See [docs/combat-spike.md](docs/combat-spike.md) and [docs/network-spike.md](docs/network-spike.md) for controls, tests, and limitations.

## Open source

- **Code:** MIT. See [LICENSE](LICENSE).
- **Original content assets:** CC BY-SA 4.0 unless a specific asset says otherwise. See [ASSETS_LICENSE.md](ASSETS_LICENSE.md).
- **Third-party assets:** keep their own licenses; all must be recorded in the asset ledger.
- **Official services:** if the project later runs an official hub or league service, it is a separate service with its own published rules. The open-source project remains forkable and self-hostable.

This project is not affiliated with, or endorsed by, any existing game, franchise, or IP holder.

## Repository layout

```text
core/       engine-agnostic combat and session logic (planned)
content/    character packages, rigs, maps, data (in progress)
net/        session, host authority, version checks (in progress)
tools/       validators and content tooling (in progress)
game/       Godot project: grey-box combat spike (in progress)
docs/       architecture, roadmap, schema, decisions
```

The repository currently contains the Godot 4.8 project shell, CharacterData v0.1, and the LAN 1v1 combat spike. Both official prototypes are playable with three active slots, guards, and passives, plus basic hit feedback. The current focus is formal skeletal animation for the displayed v2 models; the grey-box rule set and remaining procedural effects are implemented in 0.12.0.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) and [docs/architecture.md](docs/architecture.md) first.

Short version: keep the first milestone small, keep characters data-driven, do not submit copyrighted or unlicensed content, and include a license record for every asset.

## Roadmap

See [docs/roadmap.md](docs/roadmap.md). The first eight weeks are focused on one thing: proving that two players can fight 1v1 with two data-driven characters.

## 中文

见 [README.zh-CN.md](README.zh-CN.md)。
