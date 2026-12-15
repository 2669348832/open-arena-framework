# Grey-box combat spike

Status: implemented with third-person camera, jump, toggle tuck/crouch, Blue Warrior's sword combo/air spin, and Red Mage's staff cast/orb/backstep. Attack rooting, status effects (stun, knock-up), the blue 1 m first-stage lunge, the 3 m mage backstep, projectile reflection, and combat feedback (hit flash, hit-stop, camera shake, hit VFX/SFX, and status prompts) are in. Loopback tests pass for the current build. A two-machine LAN combat test with protocol `9` is still needed.

## What works

- Two character packages are loaded through [game/character_data.gd](../game/character_data.gd):
  - Host: `blue_warrior` (blue sword fighter; HP 100, move speed 5.5).
  - Client: `red_mage` (red staff mage; HP 130, move speed 4.5; stats inherited from the former red placeholder and still provisional).
- Slot-1 attacks come from character data:
  - Blue: `warrior_sword`, kind `blade_combo` (three ground stages plus an air spin; strike damage 10 / 10 / 16, spin 14; timings in [blue-warrior.md](blue-warrior.md)).
  - Red: `mage_staff`, kind `staff_cast` (a cast that fires an orb, plus a jump-key backward dash follow-up; details in [red-mage.md](red-mage.md)).
- Host-authoritative attack timing. Blue uses phase timing with startup → active → hold/sheathe/recovery; the mage uses cast startup → active → hold/lower, plus a dash phase.
- Attack root: while any attack phase is active, normal movement input is ignored and new jumps are blocked. An already-running jump continues (for example during the airborne spin), and forced movement inside the attack (blue's lunge, mage's backdash) still moves the character.
- Hit detection checks range and facing arc on the host for melee; projectiles use sphere-versus-capsule checks. Blue uses per-stage `damage`, `range`, and `hit_arc_degrees`; the spin uses a 360° arc.
- Health bars, scores, round number, and round result are in the HUD.
- First to two rounds wins. Health and positions reset between rounds.
- `R` requests a rematch after match end; the host performs the reset.
- Client movement and facing are interpolated from host snapshots. Attack phase state, status timers, and projectiles also ride in snapshots; clients animate weapons locally and extrapolate projectile visuals between 20 Hz updates.
- Combat feedback: landed hits trigger a victim flash/recoil, impact VFX and a procedural SFX, a short hit-stop, and camera shake. Stun and knock-up targets show a colored countdown label above the head. Details are below.
- Third-person camera follows the controlled character. Mouse movement rotates yaw/pitch; character facing and attack direction follow camera yaw.
- `WASD` is camera-relative.
- `LMB` attacks. `SPACE` normally jumps (half standing height, 0.90 for a 1.8 m character). For the mage, `SPACE` during the post-cast window triggers the backstep instead.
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
- Stage 1 performs a forced 1.0 m forward lunge during its active window. Its direction is captured at active start and the end point is clamped to the arena. The sword animation remains the 120° Ground-1 swing; there is no player-vs-player collision, so the lunge can overlap or pass through a target.
- Ground stages 1 and 2 end at their final pose and wait 0.5 s. LMB in that window (or buffered during startup/active) chains the next stage; otherwise the sword holds its end pose for up to 0.5 s and sheathes over 0.15 s. Stage 3 sheathes immediately after its active window.
- Stage 3 applies a 0.5 s **knock-up** status on hit: the target's current action is cancelled, its stance is forced to standing, all modules and control (movement, facing, jump, stance, attack) are disabled, and it is launched airborne for 0.5 s. It lands standing. Re-hitting refreshes the arc.
- Normal attacks cannot start while airborne. A click while airborne and tucked starts the 360° air spin instead. Jump input during a ground combo is ignored; the combo can no longer be jump-cancelled. Once the sequence returns to idle, jump works normally.
- The air spin's active phase reflects any projectile it touches whose owner is not Blue Warrior. Velocity is reversed exactly, ownership switches to Blue Warrior, and its age is reset. This includes the Red Mage's orb; a reflected orb can stun the mage. The detection is a capture sphere around the spinning character (`reflect_radius` plus the projectile radius), not a blade ray trace.
- Practice swings are allowed while hosting alone; hit checks simply have no target. Attacks remain disabled after a round or match ends.
- Crouched attacks remain enabled; the swing plane stays at the standing midpoint so the sword does not clip through the ground. The melee hit arc is a flat facing sector; the sword's exact vertical angle is visual only.
- Full data shape, tuning values, and test scenarios are in [blue-warrior.md](blue-warrior.md).

### Red Mage specifics

- The 1.0 m staff box is vertical at the right side, with its bottom resting on the ground while idle.
- Ground LMB starts a cast: the staff rises 0.3 m during startup; when active begins, an orb launches from the raised staff's midpoint toward the facing direction. The staff stays raised through the follow-up window.
- After active, there is a 0.5 s follow-up window. Pressing jump in that window performs a 3.0 m backward dash over 0.15 s (20 m/s before arena clamping). Jump pressed during startup/active is buffered and starts the dash when active ends.
- If no jump is taken, the staff lowers over 0.15 s and the cast ends. Movement is rooted during the whole cast; jump during lowering or the dash is ignored. Only after the sequence returns to idle does Space perform a normal jump. LMB is ignored until the sequence returns to idle.
- Casting is blocked while airborne. Crouched casting is allowed. The dash clears crouch/tuck and locks movement/facing and jump/stance input for its duration.
- On hit, the orb deals damage and applies a 0.5 s **stun** status: the target's current action is cancelled, its stance is forced to standing, and all modules/control (movement, facing, jump, stance, attack) are disabled for the duration. It does not force an airborne target to the ground. A new stun refreshes the timer.
- Stun and knock-up timers can coexist; a target stays locked until both end.
- Details and data are in [red-mage.md](red-mage.md).

### Combat feedback

- Every landed hit is presented independently on both machines. The host triggers feedback directly from its melee and projectile hit paths; the client infers hits from health decreases in consecutive snapshots. No extra snapshot field or RPC is used, so the snapshot layout is unchanged.
- Victim feedback: the capsule flashes white for 0.14 s and recoils 0.16 m / tilts 6° away from the impact over 0.2 s. An additive expanding flash, emissive particle sparks, and a brief point light appear at body height. A short impact sound plays from a three-voice pool; the audio is synthesized at runtime and no audio file is shipped.
- Camera feedback: the local player's camera receives a light 0.20 s shake when that player lands a hit and a stronger shake when that player takes one.
- Hit-stop: the host freezes authoritative simulation for 0.06 s after a hit while continuing to broadcast snapshots. A client freezes position interpolation, attack animation, and projectile extrapolation for 0.06 s when its damage detection triggers. Both sides use a local timer, so start times can differ by snapshot latency.
- Status prompts: stun and knock-up display a colored billboard label above the target with the remaining time; both active statuses use separate lines. The label hides when the timers end.
- Round changes, rematch, leave, and round resets clear transient hit effects, feedback timers, and status labels.

## Not in this spike

- Guard / defense modules.
- Skill slots 2 and 3 and passive effects.
- A full HUD panel for status effects; only the in-world countdown label and control lock exist.
- Weapon trails, attack-specific VFX/SFX beyond the generic hit feedback, or body/arm animation.
- Client prediction or rollback.
- Camera collision/occlusion or wall clipping prevention.
- Projectile-vs-projectile collision, terrain/wall collision, or projectile gravity.
- Player-vs-player body collision; Blue's 1 m first-stage lunge can overlap or pass through the opponent.
- Arena obstacle collision; jump is vertical physics only.
- Crouch-specific hurtboxes.
- Final character models, arena art, or music.

## Controls

- `WASD` — move relative to the camera
- Mouse — rotate the third-person camera
- Left mouse button — attack (blue: ground combo; while tucked in the air: spin; red: raise staff / fire orb)
- Attack root — while an attack is running, normal movement and new jumps are ignored; an already-running jump continues
- `SPACE` — jump; for the mage, during the post-cast window it performs the backward dash instead
- `SHIFT` — toggle crouch on the ground; toggle leg tuck while airborne
- `R` — rematch after a match ends
- `ESC` — release / recapture the mouse (LMB only attacks while captured)

## Manual test

Use two game instances; the host is Blue Warrior and the joining client is Red Mage.

```text
# Host
godot --path . -- --host --port=7780

# Client
godot --path . -- --join=127.0.0.1 --port=7780
```

Both sides use `WASD`; LMB attacks. As the blue host, click once to start stage 1 (it lunges 1 m forward), click again during the swing or the hold window to chain, and let the hold expire after the first or second stage to see the sword sheathe. Movement and jump input are ignored during the combo. Jump, press `SHIFT` while airborne to tuck, then LMB to see the aerial spin (the ongoing jump continues). The third stage knocks the mage up; an active air spin can reflect an incoming orb. As the red client, click LMB to cast and aim the orb by facing the host with the mouse; press `SPACE` during the 0.5 s follow-up window to dash backward 3 m, and let the window expire to see the staff lower. Movement is rooted during the cast and jump is ignored outside the follow-up inputs.

## Automated duel test

Both processes run toward each other and attack automatically:

```text
# Host
godot --headless --path . -- --host --port=7780 --auto-duel --auto-quit=45 --net-log

# Client
godot --headless --path . -- --join=127.0.0.1 --port=7780 --auto-duel --auto-rematch --auto-quit=44 --net-log
```

`--auto-rematch` makes the client request a rematch after the match ends. The host should reset round 1 and score 0-0. With the current mage and hit-stop, allow around 45 seconds; this run completed the match, the rematch reset, and a second full match. The winning side can vary.

## Blue sword scenarios

Host-only test flags; a client must join before the scenario starts. `--net-log` prints timestamped `BLADE`, `STAFF`, `PROJECTILE`, and `MATCH` lines.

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
| `--test-blue=jump-block` | Pressing jump during the hold is ignored and the combo continues (no jump) |
| `--test-blue=lunge` | One first-stage attack; final position is 1 m forward |
| `--test-blue=root` | Hold movement input and press jump during the hold; movement delta stays 0 and no jump starts |
| `--test-blue=knockup` | Blue moves into range, lands the combo, and injects remote attack/jump/stance inputs during the knock-up (ignored) |
| `--test-blue=reflect` | Blue spins while a paired client fires an orb; pair with client `--test-red=reflect-shot` |

## Red mage scenarios

Client-only test flags. Host can be passive or running a paired test.

```text
# Host
godot --headless --path . -- --host --port=7780 --net-log --auto-quit=4

# Client
godot --headless --path . -- --join=127.0.0.1 --port=7780 --test-red=orb --net-log --auto-quit=3.5
```

| Flag | Checks |
|---|---|
| `--test-red=orb` | Aim at the host, fire one orb, hit and stun the host |
| `--test-red=dash` | Jump during the 0.5 s window; 3 m backward dash |
| `--test-red=dash-buffer` | Jump during startup; dash starts at active end |
| `--test-red=late-jump` | Jump after the full sequence returns to idle; normal jump instead of a dash |
| `--test-red=air-cast` | Jump and try to cast in the air; cast rejected |
| `--test-red=move-lock` | Hold movement input during the cast; client position does not change |
| `--test-red=reflect-shot` | Fire one orb for host `--test-blue=reflect` |

Existing stance flags remain available: `--test-crouch`, `--test-jump`, `--test-tuck`, `--test-tuck-cancel`, plus `--test-input=<x>,<z>`, `--test-protocol=<n>`, and `--test-version=<s>`. `--net-log` prints network, hit, stance, status, projectile, and weapon logs.

## Smoke-test evidence (2026-12-15, protocol 9 / game 0.9.0)

Two headless processes over loopback unless noted:

- `tools/validate_characters.py`: both packages pass (`blue_warrior` budget 80/100, `red_mage` 80/100).
- `--headless --editor --quit` loads the project without script errors.
- Blue scenarios pass: combo, 0.5 s timeout/sheathe, airborne normal-attack block, tuck spin, jump-block, lunge, root, knockup, and reflect. The client logs all blade phase changes.
- Attack root: during a held blue combo, movement input produced delta `(0.00, 0.00, 0.00)` and jump produced no `MATCH jump`; the combo continued through hold and sheathe. The mage's cast test likewise reported movement delta `(0.00, 0.00, 0.00)`. During the blue air spin, the host logged `y = 0.60`, `ground = false`, `tuck = true` mid-spin, showing the jump was not interrupted.
- `--test-blue=lunge`: the first-stage active log reports `lunge=1.00m`; the host ends at `(-2.00, 0.00, -1.00)` from the initial `(-2.00, 0.00, 0.00)` position.
- `--test-blue=jump-block`: no jump occurred during the attack; the combo still reached hold and sheathe.
- `--test-blue=knockup`: the three stages land; stage 3 logs `knockup` 0.5 s. The client state shows the mage at `y = 0.61`, grounded false, standing bounds. While remote attack/jump/stance inputs were injected during the lock, no attack, jump, or stance log appeared; the lock ended and the target landed standing.
- `--test-blue=reflect` + `--test-red=reflect-shot`: the orb spawns from the staff, is reflected by the active spin, reverses ownership, hits the mage for 12, and stuns the mage for 0.5 s. The client receives the projectile and status snapshots.
- `--test-red=orb` with a passive host: orb spawns at height 0.80, hits, applies 12 damage and a 0.5 s stun.
- `--test-red=dash` and `--test-red=dash-buffer`: the mage ends 3.00 m behind its starting point; client summary shows `pos=(2.00, 0.00, 3.00)` for the initial-facing test. The staff cast phases and dash replicate to the client.
- `--test-red=late-jump`: after the full sequence returns to idle, Space produces a normal jump rather than a dash.
- `--test-red=air-cast`: the airborne cast request is rejected.
- Combat feedback: `--test-blue=knockup` produced three host `MATCH feedback` / `MATCH hitstop_end` pairs and three client pairs. `--test-red=orb` and the paired reflect test each produced hit feedback and hit-stop on both machines. The client logged `MATCH status_prompt ... visible=true text=STUNNED 0.5s` followed by the hide transition. stderr was empty.
- `--auto-duel` with a client: a complete match ended Host 2-0, the client auto-rematch reset round 1/score 0-0, and a second full match completed (Host 2-0). stderr was empty on both processes (no ENet MTU warning, no exit leak warning, no script errors). The winning side can vary; this is not a balance claim.
- Stance regression: jump height 0.90, air tuck bounds `0.60..1.80`, landing bounds `0.00..0.90` with crouch true.
- Version checks: a client advertising protocol `8` was rejected as `host has protocol 9 / game 0.9.0`; a client advertising game `0.8.0` was rejected similarly.

Earlier tests of crouch bounds/speed, protocol rejection, and plain stance toggles remain in the project history. No two-machine LAN combat test has been recorded yet for protocols 5 through 9. The new hit feedback has not been visually or aurally checked on a rendered window yet.

## Next step

Run the two-machine LAN test with protocol `9`, visually check the new feedback, then add the remaining skill slots.
