# game/

The Godot project shell and 1v1 combat spike.

- [main.tscn](main.tscn) is the boot scene.
- [main.gd](main.gd) builds the arena, host/join UI, HUD (health, stamina, Q cooldown, passives, guard), combat feedback, and two v2 character visuals with hand-mounted weapon/scabbard GLBs and guard barriers. Capsule bodies and box weapons remain as fallback visuals.
- [character_visual.gd](character_visual.gd) loads a character model from `character.json`'s `visuals`, applies its attachments and static base pose, rotates the model wrapper 180°, and exposes the skeleton and attachments for the future animation layer.
- [character_data.gd](character_data.gd) loads CharacterData v0.1 packages for the host (`blue_warrior`) and client (`red_mage`).
- The `Network` child uses [network_session.gd](../net/network_session.gd).
- Still missing: skeletal/body animation clips, weapon trails, dodge/invulnerability VFX, and character-specific sound effects. Slots 2-3, hold-to-guard, and passives are implemented on the grey-box players. Hit effects and the hit sound are procedural.

Run from this directory:

```text
godot --path .
```

Controls:

- `WASD` — camera-relative movement
- Mouse — third-person camera
- Left mouse button — basic attack
- `Q` — slot 2 (Blue returning short sword / Red crescent sweep)
- Hold `E` — guard (front-facing, stamina-gated); release or dodge cancels
- Right mouse button — dodge in the held WASD direction (Blue 1.0 m / Red 2.0 m, 0.2 s invincible, 3 stamina)
- `SPACE` — jump
- `SHIFT` — toggle crouch on the ground; toggle leg tuck while airborne
- `R` — rematch after a match ends
- `ESC` — release / recapture the mouse

Red may cast while airborne; the orb hit rule depends on the caster's launch posture and the target's posture at contact (see the combat doc). Blue can throw the left short sword with Q and locks slots 1/3 while it is away; Red can sweep with Q and raise the moon-mirror guard with E. The host is authoritative for movement, jump, crouch, attacks, skills, guard, passives, dodge, stamina, hit detection, health, and rounds. See [docs/combat-spike.md](../docs/combat-spike.md) and [docs/movesets.md](../docs/movesets.md) for test instructions and limitations.

## Automated showcase

`--auto-showcase` runs both characters with a built-in demo controller that uses Q, hold-E guards, perfect-parry timing against projectiles, the two passives, and the mage's backdash follow-up. The local camera follows the opponent. Manual input is ignored and the mouse is not captured, so it is a good way to watch a full-kit match.

Add `--capsule-visuals` to either side to force the original capsule bodies and box weapons instead of the v2 models. This is useful for before/after capture and leaves the production `visuals` data untouched.

```text
# Visible host window (blue)
godot --path . -- --host --port=7777 --auto-showcase --auto-quit=180

# Headless client (red); requests continuous rematches
godot --headless --path . -- --join=127.0.0.1 --port=7777 --auto-showcase --auto-rematch --auto-quit=185
```

Capture example using the capsule visuals:

```text
godot --path . -- --host --port=7777 --auto-showcase --capsule-visuals --auto-quit=900
godot --headless --path . -- --join=127.0.0.1 --port=7777 --auto-showcase --auto-rematch --capsule-visuals --auto-quit=905
```
