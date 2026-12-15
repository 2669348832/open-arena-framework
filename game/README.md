# game/

The Godot project shell and grey-box 1v1 combat spike.

- [main.tscn](main.tscn) is the boot scene.
- [main.gd](main.gd) builds the arena, host/join UI, HUD (health and stamina), combat feedback, and two capsule players.
- [character_data.gd](character_data.gd) loads CharacterData v0.1 packages for the host (`blue_warrior`) and client (`red_mage`).
- The `Network` child uses [network_session.gd](../net/network_session.gd).
- Still missing: final character models, body animations, weapon trails, dodge/invulnerability VFX, guard, and slots 2-3 skills. Hit effects and the hit sound are procedural.

Run from this directory:

```text
godot --path .
```

Controls:

- `WASD` — camera-relative movement
- Mouse — third-person camera
- Left mouse button — basic attack
- Right mouse button — dodge in the held WASD direction (Blue 1.0 m / Red 2.0 m, 0.2 s invincible, 3 stamina)
- `SPACE` — jump
- `SHIFT` — toggle crouch on the ground; toggle leg tuck while airborne
- `R` — rematch after a match ends
- `ESC` — release / recapture the mouse

Red may cast while airborne; the orb hit rule depends on the caster's launch posture and the target's posture at contact (see the combat doc). The host is authoritative for movement, jump, crouch, attacks, air casts, dodge, stamina, hit detection, health, and rounds. See [docs/combat-spike.md](../docs/combat-spike.md) for test instructions and limitations.
