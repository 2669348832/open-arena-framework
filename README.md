# Open Arena Framework

An open-source, data-driven 3D arena framework built with Godot 4. The long-term goal is a community-driven platform where characters, maps, and leagues live in the community, while official infrastructure stays small and transparent.

> **Status: combat spike.** The repository contains a Godot shell, CharacterData v0.1, and a LAN 1v1 grey-box spike with two capsule characters, a procedural sword for the blue host, third-person mouse camera, basic attacks, jump, toggle leg-tuck/crouch, health, rounds, and rematch. There is no final art or character editor yet.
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

- `blue_warrior`: the host's blue sword fighter. Its slot-1 module is a data-driven `blade_combo` with a three-hit ground combo and an airborne spin.
- `placeholder_warden`: the red client placeholder, still awaiting its final moveset.

Validate them with:

```text
python tools/validate_characters.py
```

Neither package has final model, animation, VFX, or SFX assets yet. Blue Warrior's sword mesh and swing motion are generated from primitive data; the moveset data is documented in [docs/blue-warrior.md](docs/blue-warrior.md).

## Combat and network spike

The current build includes a LAN 1v1 grey-box combat spike: Host / Join, direct IP + port, protocol and game version handshake, host-authoritative movement and attacks, third-person mouse camera, jump, toggle air leg-tuck / grounded crouch (crouch speed 2/3), health, first-to-two rounds, and rematch. The blue host also has a three-hit sword combo and a tucked airborne spin slash.

The two characters come from CharacterData packages (`blue_warrior` and `placeholder_warden`). Only each character's slot-1 basic attack is wired in so far.

Controls: `WASD` camera-relative movement, mouse look, left mouse button attack, `SPACE` jump, `SHIFT` toggle crouch on ground / toggle leg-tuck in air, `R` rematch, `ESC` release mouse. For Blue Warrior, repeated LMB chains the three ground stages; LMB while tucked in mid-air performs the spin slash.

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

The repository currently contains the Godot 4.8 project shell, CharacterData v0.1, and the LAN 1v1 grey-box combat spike. Blue Warrior's sword combo is the current combat showcase. Hit feedback, the remaining skills, and the final red character are next.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) and [docs/architecture.md](docs/architecture.md) first.

Short version: keep the first milestone small, keep characters data-driven, do not submit copyrighted or unlicensed content, and include a license record for every asset.

## Roadmap

See [docs/roadmap.md](docs/roadmap.md). The first eight weeks are focused on one thing: proving that two players can fight 1v1 with two data-driven characters.

## 中文

见 [README.zh-CN.md](README.zh-CN.md)。
