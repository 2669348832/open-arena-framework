# Red Mage staff prototype

Status: implemented on 2026-12-15 in game version `0.9.0` (protocol `9`). The client plays the red `red_mage` package. The host is [Blue Warrior](blue-warrior.md).

## Weapon and cast

- The staff is a 1.0 m box held vertically at the character's right side, with its bottom on the ground. Its pivot is at the staff center, so the package's idle position `[0.44, 0.5, 0.0]` puts the bottom at `y = 0`.
- LMB on the ground starts a staff cast. During startup the staff rises by 0.3 m. When active begins, one orb is launched from the raised staff's midpoint. The staff stays raised through the follow-up window.
- The orb spawns at the staff's local position plus a small forward offset, uses the caster's facing direction, and keeps a constant height. It does not use gravity.
- If no follow-up is taken, the cast holds for 0.5 s after active, then lowers the staff for 0.15 s and returns to idle.
- The 0.5 s follow-up window starts when the active phase ends. Space pressed during startup or active is buffered and starts the dash when active ends. Space during the window starts it immediately.
- Every attack phase roots normal movement and blocks normal jumps. The jump key remains the stage-2 input during startup/active/hold; during lowering and dash it is ignored. Once the whole attack sequence has returned to idle, Space is a normal jump again.

## Timing and projectile

All values below are provisional unless the user specified them (0.3 m raise, 0.5 s jump window, 3 m backward move).

| Item | Value |
|---|---|
| Cast startup / active | 0.20 s / 0.10 s |
| Follow-up window | 0.50 s after active |
| Staff lower | 0.15 s |
| Backward dash | 3.00 m in 0.15 s (20 m/s before arena clamping) |
| Orb speed / radius / lifetime | 14 m/s / 0.12 m / 2.0 s |
| Orb damage / stun | 12 / 0.5 s |
| Character health / move speed | 130 / 4.5 (inherited from the former red placeholder, provisional) |

### Backward dash (stage 2)

- Space is the stage-2 input, not LMB. If pressed during the follow-up window, the mage moves backward 3.0 m relative to the facing direction at that moment. The motion is host-authoritative and clamped to the arena bounds, so a dash against the boundary may move less than 3.0 m.
- The dash ignores movement input and locks facing for its 0.15 s. It clears crouch/leg-tuck. Jump and Shift inputs during the dash are ignored.
- Space during lowering or dash is ignored. After the sequence returns to idle, Space performs a normal jump.
- LMB is ignored while the cast, follow-up, lowering, or dash is in progress. A new cast can start after the sequence returns to idle.
- Casting is blocked while airborne, matching the default normal-attack rule. Crouched casts are allowed.

### Orb hit and stun

- The orb is owned by its caster. It collides with the owner's opponent only. Projectile-vs-body collision uses a sphere against the target's current capsule bounds (radius 0.4 m).
- On hit the orb deals damage and applies its configured `on_hit` status. For the mage orb this is `stun` for 0.5 s.
- Stun cancels the target's current action (including a sword combo, staff cast, or dash), forces its stance to standing, and discards its jump/stance/attack/movement/facing input for the duration. All skill modules are unavailable. It does not itself move an airborne target to the ground; normal gravity continues.
- If the target is already stunned, a new stun refreshes the timer rather than extending it by stacking. Stun and knock-up timers can coexist; the target stays locked until both end.

### Reflection by Blue Warrior

- Blue Warrior's active air spin can return any projectile whose owner is not Blue Warrior when it enters the spin's reflection radius (see [blue-warrior.md](blue-warrior.md)).
- The orb keeps its damage and stun, reverses velocity exactly, changes owner, and resets its lifetime. It can therefore hit and stun the mage.

## Data

The package is [content/characters/red_mage/character.json](../content/characters/red_mage/character.json). Slot 1 points at module `mage_staff` with `"kind": "staff_cast"`.

Free-form `params` keys read by the combat code:

- `weapon`: box descriptor for the staff. `"pivot": "center"` centers the mesh on the pivot. `idle.position` is a local `[x, y, z]` staff-center position; for this package it is `[0.44, 0.5, 0.0]`. `idle.azimuth_degrees` / `elevation_degrees` give the vertical resting orientation (`90` elevation).
- `cast`: `startup`, `active`, `raise`, `lower_duration`, and `projectile`.
  - `projectile`: `speed`, `radius`, `damage`, `lifetime`, `color`, `emission_energy`, and `on_hit: {status, duration}`.
- `followup`: `window`, `dash_distance`, and `dash_duration`.

The orb's current height is derived from the staff's raised center (idle center y + `raise`), so changing the weapon or raise height changes the launch height. The launch horizontal position is the staff's local x/z plus a 0.2 m forward offset, transformed by the caster's facing.

Validation uses the v0.1 package envelope; the validator does not inspect these free-form `staff_cast` parameters.

## Test scenarios

The red tests run on the joining client. `--net-log` prints timestamped `STAFF ...`, `PROJECTILE ...`, and status lines.

```text
# Host
godot --headless --path . -- --host --port=7780 --net-log --auto-quit=4

# Client
godot --headless --path . -- --join=127.0.0.1 --port=7780 --test-red=orb --net-log --auto-quit=3.5
```

| Flag | What it drives |
|---|---|
| `--test-red=orb` | Aims at the passive host and fires one orb; the orb hits and applies stun. |
| `--test-red=dash` | Casts, then presses jump during the 0.5 s window; the mage moves 3 m backward. |
| `--test-red=dash-buffer` | Presses jump during startup; the dash starts when active ends. |
| `--test-red=late-jump` | Presses jump after the full cast sequence has returned to idle; the mage performs a normal jump instead of a dash. |
| `--test-red=move-lock` | Holds movement input during the cast; the client position does not change. |
| `--test-red=air-cast` | Jumps and tries to cast in the air; the cast is rejected. |
| `--test-red=reflect-shot` | Aims and fires once for use with host `--test-blue=reflect`. |

Blue-side tests are listed in [blue-warrior.md](blue-warrior.md). Existing stance flags remain valid.

## Current limits

- Capsule body with a box staff; no arm/hand animation, cast pose for the body, orb trail, or cast-specific SFX (generic hit VFX and a procedural hit sound exist).
- Stun/knock-up show an overhead countdown label, forced posture, and inaction; there is no further status HUD or unique status VFX yet.
- No local prediction for the client's own cast; animation comes from host snapshots.
- Orbs do not collide with other projectiles, walls, or terrain. They only respect arena bounds, lifetime, and opponent capsules.
- Only one attack skill is wired; the guard module in the package is data only.
- Two-machine LAN testing with protocol `9` is still pending.
