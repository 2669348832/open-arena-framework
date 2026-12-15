# Grey-box combat spike

Status: implemented with third-person camera, jump, toggle tuck/crouch, and Blue Warrior's data-driven sword combo plus aerial spin. Loopback tests pass for the current build. A two-machine LAN combat test with protocol `6` is still needed.

## What works

- Two character packages are loaded through [game/character_data.gd](../game/character_data.gd):
  - Host: `blue_warrior` (blue sword fighter; HP 100, move speed 5.5).
  - Client: `placeholder_warden` (red placeholder; HP 130, move speed 4.5).
- Slot-1 attacks come from the character data:
  - Blue: `warrior_sword`, kind `blade_combo` (three ground stages plus an air spin; strike damage 10 / 10 / 16, spin 14; timings in [blue-warrior.md](blue-warrior.md)).
  - Red placeholder: `heavy_sweep` (melee sweep, 18 damage, 2.4 range, 110° arc).
- Host-authoritative attack timing. Blue still uses per-phase timing, but its phases are startup → active → hold/sheathe/recovery.
- Hit detection checks range and facing arc on the host. Blue uses per-stage `damage`, `range`, and `hit_arc_degrees`; the spin uses a 360° arc.
- Health bars, scores, round number, and round result are in the HUD.
- First to two rounds wins. Health and positions reset between rounds.
- `R` requests a rematch after match end; the host performs the reset.
- Client movement and facing are interpolated from host snapshots. Blade phase state also rides in snapshots, and the client animates the sword locally between snapshots.
- Third-person camera follows the controlled character. Mouse movement rotates yaw/pitch; character facing and attack direction follow camera yaw.
- `WASD` is camera-relative.
- `LMB` attacks. `SPACE` jumps (half standing height, 0.90 for a 1.8 m character).
- `SHIFT` is a toggle, not a hold:
  - Grounded: toggles crouch. Upper bound drops by half (0.90); movement speed becomes 2/3.
  - Airborne: toggles leg tuck. Lower bound rises by one-third (0.60); the upper bound stays at 1.80. Press again in the air to cancel.
  - Jumping does not automatically tuck. If tuck is still active at landing it becomes crouch; otherwise landing returns to standing.
  - Jumping from a crouch clears crouch.
- Jump, crouch, and tuck state are host-authoritative and replicated in snapshots.
- `ESC` toggles mouse capture so the player can click **Leave**.

### Blue Warrior sword specifics

- While idle, the 0.7 m box sword hangs at the character's right side, angled slightly down.
- Ground LMB starts a three-stage combo:
  1. lower-right to upper-left, 120° around the character;
  2. snap to upper-right, then to lower-left, 120°;
  3. snap to a low forward position (30° below horizontal), then sweep up 100°.
- Ground stages 1 and 2 end at their final pose and wait 0.5 s. LMB in that window (or buffered during startup/active) chains the next stage; otherwise the sword holds its end pose for up to 0.5 s and sheathes over 0.15 s. Stage 3 sheathes immediately after its active window.
- Normal ground attacks cannot start while airborne. A click while airborne and tucked starts the 360° air spin.
- Jumping cancels a ground combo. Crouched attacks remain enabled; the swing plane stays at the standing midpoint so the sword does not clip through the ground.
- Practice swings are allowed while hosting alone; hit checks simply have no target. Attacks remain disabled after a round or match ends.
- The melee hit arc is a flat facing sector; the sword's exact vertical angle is visual only.
- Full data shape, tuning values, and the test scenarios are in [blue-warrior.md](blue-warrior.md).

## Not in this spike

- Final red character weapon/moveset; it is still the old placeholder capsule.
- Guard / defense modules.
- Skill slots 2 and 3.
- Passive effects.
- Knockback, stun, hitstop, camera shake, hit VFX/SFX, or hit reactions.
- Sword trails, weapon VFX, SFX, or body/arm animation.
- Client prediction or rollback.
- Camera collision/occlusion or wall clipping prevention.
- Arena obstacle collision; jump is vertical physics only.
- Crouch-specific hurtboxes.
- Final character models, arena art, or music.

## Controls

- `WASD` — move relative to the camera
- Mouse — rotate the third-person camera
- Left mouse button — attack (blue: ground combo; while tucked in the air: spin)
- `SPACE` — jump (half standing height)
- `SHIFT` — toggle crouch on the ground; toggle leg tuck while airborne
- `R` — rematch after a match ends
- `ESC` — release / recapture the mouse (LMB only attacks while captured)

## Manual test

Use two clients/instances; the host is Blue Warrior and the joining client is the red placeholder.

```text
# Host
godot --path . -- --host --port=7780

# Client
godot --path . -- --join=127.0.0.1 --port=7780
```

Both sides use `WASD`; LMB attacks. As the blue host, click once to start stage 1, click again during the swing or the hold window to chain, and let the hold expire after the first or second stage to see the sword sheathe. Jump, press `SHIFT` while airborne to tuck, then LMB to see the aerial spin. Red is the old placeholder and only has its existing single heavy attack.

## Automated duel test

Both processes run toward each other and attack automatically:

```text
# Host
godot --headless --path . -- --host --port=7780 --auto-duel --auto-quit=20 --net-log

# Client
godot --headless --path . -- --join=127.0.0.1 --port=7780 --auto-duel --auto-rematch --auto-quit=19 --net-log
```

`--auto-rematch` makes the client request a rematch after the match ends. The host should reset round 1 and score 0-0.

## Blue sword scenarios

Host-only test flags; a client must join before the scenario starts. `--net-log` prints timestamped `BLADE` and `MATCH` lines.

```text
# Host
godot --headless --path . -- --host --port=7780 --test-blue=combo --net-log --auto-quit=4

# Client
godot --headless --path . -- --join=127.0.0.1 --port=7780 --auto-quit=3.5
```

| Flag | Checks |
|---|---|
| `--test-blue=combo` | Three chained ground stages, then sheathe |
| `--test-blue=timeout` | One stage, 0.5 s hold, automatic sheathe |
| `--test-blue=air-block` | Airborne click without tuck is rejected |
| `--test-blue=air-spin` | Jump + tuck + click starts the 360° spin |
| `--test-blue=jump-cancel` | Jumping during the hold cancels the ground combo |

Existing stance flags remain available: `--test-crouch`, `--test-jump`, `--test-tuck`, `--test-tuck-cancel`, plus `--test-input=<x>,<z>`, `--test-protocol=<n>`, and `--test-version=<s>`. `--net-log` prints network, hit, stance, and blade logs.

## Smoke-test evidence (2026-12-15, protocol 6 / game 0.6.0)

Two headless processes over loopback unless noted:

- `tools/validate_characters.py`: both packages pass (`blue_warrior` budget 80/100, `placeholder_warden` 75/100).
- `--test-blue=combo`: host logs ground stages 1 → 2 → 3 and sheathe; client logs remote blade startup/active for all three stages.
- `--test-blue=timeout`: host logs hold `0.50 s`, then hold expiry 0.524 s later and `sheathe_done`.
- `--test-blue=air-block`: host logs the airborne normal-attack rejection and ends idle.
- `--test-blue=air-spin`: host logs jump, tuck, aerial startup, active, recovery, idle; client logs all aerial phases.
- `--test-blue=jump-cancel`: host logs the hold, then `MATCH cancel attack ... reason=jump`; ends idle.
- Single host without a client: auto-duel trigger still runs the complete ground combo animation and sheathe (practice swing).
- `--auto-duel` with a client: blue lands 10 / 10 / 16 stage hits; a full match ends and the client's rematch resets to round 1, score 0-0. The red placeholder won the automated match; this is not a balance claim.
- Tuck regression: jump height 0.90, air tuck bounds `0.60..1.80`, landing bounds `0.00..0.90` with crouch true.
- `--headless --editor --quit` loads the project without script errors.

Earlier tests of crouch bounds/speed, protocol rejection, and plain stance toggles remain in the project history. No two-machine LAN combat test has been recorded yet for either protocol 5 or protocol 6.

## Next step

Get the final red character definition, run the two-machine LAN test with protocol `6`, then add hit feedback and the remaining skill slots.
