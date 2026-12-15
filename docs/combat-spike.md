# Grey-box combat spike

Status: implemented with third-person camera, jump, toggle tuck/crouch, and 2/3 crouch movement speed. Auto-duel, ground crouch, plain jump, air tuck, tuck cancel, landing auto-crouch, and crouch speed were tested with headless processes on loopback. A two-machine LAN combat test is still needed.

## What works

- Two character packages are loaded through [game/character_data.gd](../game/character_data.gd):
  - Host: `placeholder_striker`
  - Client: `placeholder_warden`
- Move speed and max health come from the character data.
- Slot-1 basic attack comes from the character data:
  - Striker: `slash` (melee sweep, 12 damage, 2.2 range, 90° arc)
  - Warden: `heavy_sweep` (18 damage, 2.4 range, 110° arc)
- Host-authoritative attack timing uses `startup`, `active`, and `recovery` from the data.
- Hit detection checks range and facing arc on the host.
- Health bars, scores, round number, and round result are in the HUD.
- First to two rounds wins. Health and positions reset between rounds.
- `R` requests a rematch after match end; the host performs the reset.
- Client movement and facing are interpolated from host snapshots.
- Third-person camera follows the controlled character (the host follows itself, the client follows its own capsule).
- Mouse movement rotates the camera yaw/pitch; character facing and attack direction follow camera yaw.
- `WASD` is camera-relative.
- `LMB` attacks. `SPACE` jumps (jump height = 1/2 of standing character height; 0.90 for 1.8-tall characters).
- `SHIFT` is a toggle, not a hold.
- Grounded `SHIFT`: toggles crouch. Crouch moves the upper bound down by 1/2 of standing height (0.90 for a 1.8-tall character); feet remain at 0.00. Crouched movement speed is 2/3 of standing speed.
- Airborne `SHIFT`: toggles leg tuck. Tuck moves the lower bound up by 1/3 of standing height (0.60 for a 1.8-tall character); the upper bound stays at 1.80. Press Shift again in the air to cancel tuck.
- A jump does not automatically tuck. If tuck is still active at landing, it automatically becomes crouch. If tuck was cancelled in the air, landing returns to standing.
- Jumping from a crouch clears crouch; you are standing in the air unless you press Shift there.
- Jump, crouch, and tuck state are host-authoritative and replicated in snapshots.
- `ESC` toggles mouse capture so the player can click **Leave**.

## Not in this spike

- Guard / defense modules.
- Skill slots 2 and 3.
- Passive effects.
- Knockback, stun, hitstop, camera shake, hit VFX/SFX, or hit reactions.
- Client prediction or rollback.
- Camera collision/occlusion or wall clipping prevention.
- Jumping collision with arena obstacles; vertical physics only.
- Crouch-specific hurtboxes.
- Physics collision with arena obstacles.
- Final character models, animations, arena art, or music.

## Controls

- `WASD` — move relative to the camera
- Mouse — rotate the third-person camera
- Left mouse button — basic attack
- `SPACE` — jump (half standing height)
- `SHIFT` — toggle crouch on the ground; toggle leg tuck while airborne
- `R` — rematch after a match ends
- `ESC` — release / recapture the mouse

## Manual test

In the Godot editor, run the project and use the Host / Join panel. The host and client each spawn a capsule.

For two instances from a terminal:

```text
# Host
godot --path . -- --host --port=7780

# Client
godot --path . -- --join=127.0.0.1 --port=7780
```

Both sides use `WASD`; press `SPACE` to attack. The host's HUD and the client's HUD should show the same health, round, and score.

## Automated duel test

Both processes run toward each other and attack automatically:

```text
# Host
godot --path . -- --host --port=7780 --auto-duel --auto-quit=40 --net-log

# Client
godot --path . -- --join=127.0.0.1 --port=7780 --auto-duel --auto-quit=38 --net-log
```

To test the client's rematch request after a match ends, add `--auto-rematch` to the client. The host should reset round 1 and score 0-0.

## Smoke-test evidence (2026-12-15)

Two headless processes over loopback:

- Host loaded `placeholder_striker`; client loaded `placeholder_warden`.
- Host observed hits of 12 and 18 damage.
- Health dropped to zero and rounds ended.
- Round 2 reset health and positions.
- The match ended at `Host 0 - 2 Client`.
- Client snapshots showed the same health, round, and score transitions as the host.
- With `--auto-rematch` on the client, the host reset to round 1 and score 0-0 after the match ended.
- `--test-crouch`: host saw the client height change from 1.80 to 0.90 (bounds `0.00..0.90`, crouch true).
- `--test-jump`: host logged `jump height=0.90`; the airborne snapshot kept standing bounds `0.00..1.80`, proving a normal jump does not auto-tuck.
- `--test-tuck`: host logged a mid-air stance toggle (`tuck=true`), then saw bounds `0.60..1.80`; after landing it saw bounds `0.00..0.90`, proving landing auto-crouch. A second mid-air toggle with `--test-tuck-cancel` returned bounds to `0.00..1.80` and landing returned to standing.
- Crouch speed: host logs advanced at about 3.67 units/s for the 5.5-speed Striker, matching 2/3 of standing speed.
- No script or RPC errors were printed.

Protocol version is `5` for the toggle stance revision. Game version is `0.5.0`.

## Next step

Run the same flow between two physical machines on a LAN, then add hit feedback and the remaining skills.
