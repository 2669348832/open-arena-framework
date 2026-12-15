# Network spike: LAN 1v1

Status: accepted. User verified the LAN connection step on 2026-12-15. The network layer carries camera yaw, crouch state, jump requests, attack requests, skill-2 requests, held guard input, dodge requests, attack/skill phase state, projectiles, stamina, status timers, and rematch requests. Current build: protocol `11` / game `0.12.0`. See [combat-spike.md](combat-spike.md).

## What works

- Host / Join from the in-game panel.
- Direct ENet connection over UDP, IP + port.
- Protocol version and game version handshake.
- Host-authoritative movement: the host simulates both players; the client sends input.
- 20 Hz snapshots from host to client, with client-side interpolation.
- A blue host capsule with procedural dual blades and a short sword, plus a red mage capsule with a procedural staff and orb.
- Snapshots include per-player attack animation state (`attack_anim`: action, stage, phase, elapsed, duration), stamina, stun/knock-up timers, health, score, and stance. The active projectile list (id, kind, owner, position, velocity, radius, empowered) is also in the snapshot; clients extrapolate visuals between 20 Hz updates. Optional false/zero player fields and default projectile fields (orb kind, 0.12 radius, non-empowered) are omitted and reconstructed from client defaults to keep multi-projectile showcase frames below the ENet MTU.
- A second 20 Hz unreliable-ordered packet (`_apply_skill_state`) carries per-player slot-2 `skill_anim`, cooldown, `weapon_away`, guard active/elapsed/hit/parry timers, and passive stacks/timer. Splitting this packet keeps the main snapshot below the ENet MTU.
- Clear rejection on version mismatch.
- Leave / disconnect cleanup.
- Hit feedback is presented on each machine without a new snapshot field or RPC: the host triggers it at the damage site, and the client derives hits from health decreases between snapshots. The host briefly freezes authoritative simulation on a hit while still broadcasting snapshots.
- Dodge requests are reliable and carry the held direction. The host owns stamina cost, per-character dodge distance (Blue 1.0 m, Red 2.0 m), invulnerability, and the 0.2 s dodge timer; clients receive positions and stamina in snapshots.
- Q/slot-2 requests are reliable RPCs. The hold-E guard state rides in the 60 Hz input packet; the host owns guard entry, stamina, front checks, parry timing, knockback, and projectile ownership changes. `Q` and `E` are available on both host and client.
- Air casting is just an attack request; the host accepts it for `staff_cast`. Orb posture hit checks are host-side. Protocol `11` adds the skill-state packet, the held guard input field, and the slot-2 request RPC. The game version is `0.12.0`.

## Not in this spike

- No prediction or rollback.
- No physics collision with arena obstacles.
- No matchmaking, lobby list, relay, or NAT traversal.
- No accounts or authentication.
- No dedicated server.
- No handshake timeout.

Attack, hit, health, rounds, and rematch are covered in [combat-spike.md](combat-spike.md).

## Manual test: one machine

Open the project and run two instances, or use the command line (Godot must be on PATH):

```text
# Instance A
godot --path . -- --host --port=7777

# Instance B
godot --path . -- --join=127.0.0.1 --port=7777
```

Move with `WASD` in each window. The host owns movement; the client's character follows host snapshots.

## Manual test: two machines on the same LAN

1. On the host machine, allow Godot through the Windows firewall for private networks if prompted.
2. Host clicks **Host**.
3. Find the host's LAN IPv4 address (for example with `ipconfig`).
4. Client enters that IP and the same port, then clicks **Join**.
5. Both players use `WASD`.

## Version check

- Protocol version: `11`
- Game version: read from `application/config/version` in `project.godot` (`0.12.0` for the slots 2-3, guard, and passive action revision)

On mismatch, the host sends a rejection reason and does not spawn the client. A mismatch can be tested with:

```text
godot --path . -- --join=127.0.0.1 --port=7777 --test-protocol=9 --net-log
```

## Test-only command-line flags

| Flag | Purpose |
|---|---|
| `--host` | Start hosting immediately |
| `--join=<ip>` | Join immediately |
| `--port=<port>` | Port override (default 7777) |
| `--auto-quit=<seconds>` | Quit after N seconds |
| `--test-input=<x>,<z>` | Use a fixed input vector instead of keyboard input |
| `--test-protocol=<n>` | Override the advertised protocol version for mismatch tests |
| `--test-version=<s>` | Override the advertised game version for mismatch tests |
| `--net-log` | Print network events and periodic positions |

Combat test flags (`--auto-duel`, `--auto-rematch`, `--test-blue=<scenario>`, `--test-red=<scenario>`, stance tests) are listed in [combat-spike.md](combat-spike.md).

## Initial connection smoke-test evidence (earlier build; current protocol is `11`)

Two headless processes, host on port 7777, client joining over loopback:

```text
Host:   NET[host] accepted peer ...
Host:   STATE role=host local=1 players=1(9.00,0.00), <client>(2.00,9.00)
Client: NET[client] welcome received; local id ...
Client: STATE role=client local=<id> players=1(9.00,0.00), <id>(2.00,9.00)
```

- Host input moved host to the arena boundary.
- Client input moved the client avatar and the host saw the same position.
- The same handshake was repeated using the LAN interface IP on one machine.
- A client advertising protocol `2` was rejected with a version-mismatch message.

## Next step

The Week 2 combat loop plus the 0.12.0 action modules are implemented in [combat-spike.md](combat-spike.md) and [movesets.md](movesets.md). Attack/skill state, projectiles, stamina, status effects, guard/passive state, and combat feedback replicate or derive correctly in loopback tests. The remaining acceptance step is a two-machine LAN combat test with protocol `11` / game `0.12.0`.
