# Network spike: LAN 1v1

Status: accepted. User verified the LAN connection step on 2026-12-15. The network layer carries camera yaw, crouch state, jump requests, attack requests, attack phase state, projectiles, status timers, and rematch requests. See [combat-spike.md](combat-spike.md).

## What works

- Host / Join from the in-game panel.
- Direct ENet connection over UDP, IP + port.
- Protocol version and game version handshake.
- Host-authoritative movement: the host simulates both players; the client sends input.
- 20 Hz snapshots from host to client, with client-side interpolation.
- A blue host capsule with a procedural sword and a red mage capsule with a procedural staff and orb.
- Snapshots include per-player attack animation state (`attack_anim`: action, stage, phase, elapsed, duration), stun/knock-up timers, health, score, and stance. The active projectile list (id, owner, position, velocity, radius) is also in the snapshot; clients extrapolate visuals between 20 Hz updates.
- Clear rejection on version mismatch.
- Leave / disconnect cleanup.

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

- Protocol version: `8`
- Game version: read from `application/config/version` in `project.godot` (`0.8.0` for the attack-root, lunge, and 3 m backstep revision)

On mismatch, the host sends a rejection reason and does not spawn the client. A mismatch can be tested with:

```text
godot --path . -- --join=127.0.0.1 --port=7777 --test-protocol=2 --net-log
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

## Initial connection smoke-test evidence (earlier build; current protocol is `7`)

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

The Week 2 combat loop is implemented in [combat-spike.md](combat-spike.md), and both characters' attack state, projectiles, and status effects replicate. The remaining acceptance step is a two-machine LAN combat test with protocol `8`.
