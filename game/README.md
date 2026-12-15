# game/

The Godot project shell and 1v1 network spike.

- [main.tscn](main.tscn) is the boot scene.
- [main.gd](main.gd) builds the grey-box arena, host/join UI, and two capsule players.
- The `Network` child uses [network_session.gd](../net/network_session.gd).
- There is no attack, health, round, character art, or VFX yet.

Run from this directory:

```text
godot --path .
```

Use **Host** or **Join** in the on-screen panel, then move with `WASD`.

See [docs/network-spike.md](../docs/network-spike.md) for test instructions and limitations.
