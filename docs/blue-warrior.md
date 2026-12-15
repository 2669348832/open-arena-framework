# Blue Warrior sword prototype

Status: implemented on 2026-12-15 in game version `0.6.0` (protocol `6`). The host plays the blue `blue_warrior` package. The client still uses the red `placeholder_warden` package; the final red character is not defined yet.

## Moveset

Conventions used by the data:

- Azimuth `0` points forward; positive azimuth is the character's right; elevation `0` is horizontal and positive elevation is up.
- Ground stages rotate around the standing character midpoint (`0.9` m for a `1.8` m character). The grip sits `attack_grip_radius` (`0.42` m) from that center and the `0.7` m blade extends outward.
- The blade is a single procedural box. There is no arm, hand, or body animation yet.

The table shows elevations in degrees with the azimuth in parentheses where it changes.

| Move | Swing | Startup | Active | Damage | Range | Hit arc | After the swing |
|---|---|---|---|---|---|---|---|
| Ground 1 | right-low (`-35`, `+60`) → left-high (`+35`, `-60`) | 0.06 s | 0.16 s | 10 | 2.00 m | 120° | 0.5 s hold, then sheathe |
| Ground 2 | right-high (`+35`, `+60`) → left-low (`-35`, `-60`) | 0.06 s | 0.16 s | 10 | 2.00 m | 120° | 0.5 s hold, then sheathe |
| Ground 3 | forward-low (`-30`, `0`) → up (`+70`, `0`) | 0.07 s | 0.20 s | 16 | 2.05 m | 100° | sheathe |
| Aerial spin | 360° around the character at `+10` elevation | 0.06 s | 0.36 s | 14 | 2.10 m | 360° | 0.16 s recovery |

Ground 1 blends from the idle pose into its start pose during startup. Ground 2 and Ground 3 snap ("teleport") to their start pose. The sheathe animation takes `0.15` s and blends back to the right-hand idle pose.

### Combo and air rules

- Grounded LMB starts Ground 1. LMB during startup or active buffers the next stage; that stage starts immediately when the current active window ends.
- If there is no buffered input, Ground 1 and Ground 2 enter a `0.5` s hold at the end pose. LMB during the hold advances immediately. If the hold expires, the sword sheathes.
- Ground 3 has no hold: it sheathes as soon as its active window ends.
- LMB while airborne is rejected unless the character is tucked. With a tucked airborne character it starts the air spin instead.
- Jumping cancels an in-progress ground combo and returns the sword to idle.
- Crouched ground attacks are still allowed. The swing plane remains at the standing midpoint so the sword does not clip into the ground.
- Practice swings work while hosting alone; a target is not required to start the animation.
- The air spin continues to completion even if the character lands during it. Landing while still tucked still switches to crouch through the normal stance rule.

Each stage/action can hit once per opponent. Hit detection is still the host-authoritative flat range + facing-arc check; it does not trace the sword mesh vertically. Hit arc, range, damage, and timings above are provisional balance values.

## Data

The package is [content/characters/blue_warrior/character.json](../content/characters/blue_warrior/character.json). Slot 1 points at module `warrior_sword` with `"kind": "blade_combo"`.

The combat code reads these free-form `params` keys:

- `weapon`: procedural box descriptor (`shape`, `length`, `width`, `thickness`, `color`, `metallic`, `roughness`, `grip`).
  - `attack_grip_radius`: distance of the grip from the rotation center while swinging.
  - `idle.azimuth_degrees`, `idle.elevation_degrees`: resting pose at the right side.
- `combo_window`: seconds the end pose is held while waiting for input (the user-facing 0.5 s window).
- `sheathe_duration`: seconds used to return from the end pose to idle.
- `stages`: array of ground stages. Each stage has `startup`, `active`, `damage`, `range`, `hit_arc_degrees`, `start`, and `end`.
- `aerial`: air-spin parameters (`startup`, `active`, `recovery`, `damage`, `range`, `hit_arc_degrees`, `start`, `spin_degrees`).

`start` and `end` objects contain `azimuth_degrees` and `elevation_degrees`. Another character using the same `blade_combo` kind can be added with different numbers or a different box sword without changing game code.

Character package validation still uses the v0.1 envelope:

```text
python tools/validate_characters.py
```

The validator checks the package envelope, not the free-form blade parameters.

## Network behavior

Snapshots include an `attack_anim` object for each player: `mode`, `action`, `stage`, `phase`, `elapsed`, and `duration`. The client plays the blade animation locally from that state and the same character data, so the phase changes are not tied to the 20 Hz packet rate for smoothness. This is why protocol `6` is required.

## Test scenarios

These flags are for the host. A client must join before a `--test-blue` scenario starts. `--net-log` prints `BLADE ...` transition logs with timestamps.

```text
# Host
godot --headless --path . -- --host --port=7780 --test-blue=combo --net-log --auto-quit=4

# Client
godot --headless --path . -- --join=127.0.0.1 --port=7780 --auto-quit=3.5
```

| Scenario | What it drives |
|---|---|
| `--test-blue=combo` | Three chained ground stages, then sheathe. |
| `--test-blue=timeout` | One stage, a 0.5 s hold, then automatic sheathe. |
| `--test-blue=air-block` | Jump and click without tucking; no attack may start. |
| `--test-blue=air-spin` | Jump, tuck, click; one air spin. |
| `--test-blue=jump-cancel` | Jump during a held ground combo; the action is cancelled. |

`--auto-duel` also drives the blue combo through actual hits, rounds, and rematch. The earlier stance tests (`--test-jump`, `--test-tuck`, `--test-tuck-cancel`, `--test-crouch`) remain valid.

## Current limits

- Capsule body, floating box sword, no arm/hand/body animation, no sword trail or VFX, no SFX.
- Only slot 1 is wired. The guard module in the package is data only.
- Red is still the old placeholder capsule. It has no final weapon or moveset.
- No vertical sword-trace hit detection and no per-stage crowd-control effects.
- Two-machine LAN testing with protocol `6` is still pending.
