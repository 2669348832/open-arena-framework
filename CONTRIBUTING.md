# Contributing

Thanks for helping. This project is early and intentionally small. The most useful contributions right now are testing, small engine/network prototypes, documentation, and eventually data-driven characters and maps.

## First, read the scope

- [README.md](README.md)
- [docs/architecture.md](docs/architecture.md)
- [docs/roadmap.md](docs/roadmap.md)

The first milestone is a 1v1 vertical slice: one map, two characters, direct-connect rooms, version check, Windows build. Do not add accounts, automatic matchmaking, official ranked, a website, or a full character editor to this milestone.

## How to contribute

1. Open an issue before a large change. Small fixes can go straight to a PR.
2. Keep PRs focused. One change per PR.
3. Include a test or a clear reproduction step when possible.
4. Update docs when behavior or scope changes.
5. Use clear commit messages.

Branch naming is flexible: `feat/...`, `fix/...`, `docs/...`, `content/...`.

## Code guidelines

- Godot 4.x and GDScript unless a specific module documents another choice.
- Keep combat logic independent from a specific character. Characters are data and resource references, not branches like `if character_id == "knight"`.
- A new character should require data/assets first. If it requires new code, that code should be a reusable module, not a one-off.
- The host is authoritative in the first 1v1 mode. Validate inputs and version hashes before entering a room.
- Do not commit secrets, tokens, or local path overrides.

## Content and asset contributions

Every asset must have a license record in [ASSETS_LICENSE.md](ASSETS_LICENSE.md):

- author and source;
- license and redistribution permission;
- whether commercial use is allowed;
- for AI-generated assets, the tool/model/version and the applicable terms.

Do not submit copyrighted characters, music, models, or other third-party IP. Do not use names, characters, or assets from existing franchises. This project is an original work.

Original content assets are intended to be CC BY-SA 4.0 unless a specific asset says otherwise. By submitting original content, you agree that it can be distributed under that license. If you do not have the right to license an asset, do not submit it.

## Code of conduct

Be respectful. Harassment, spam, doxxing, and intentionally disruptive content are not welcome. Maintainers may remove content or restrict participation to keep the project usable and safe.

## License

By submitting code, you agree that your contribution is licensed under the project's MIT license. By submitting original content assets, you agree to CC BY-SA 4.0 unless another license is explicitly recorded and approved.
