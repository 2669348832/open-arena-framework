# net/

Networking for the 1v1 spike.

## Implemented

[network_session.gd](network_session.gd) handles:

- ENet host/join over direct IP + UDP port;
- protocol and game version handshake;
- client input (camera-relative move, yaw), jump, stance-toggle, attack, dodge, and rematch requests;
- host snapshot broadcasts (position, facing, health, stamina, score, round state, airborne/crouch/tuck flags, attack animation state, status timers, and projectiles);
- peer connect/disconnect events and rejection messages.

The host is authoritative. Current protocol version is 10 (`game_version` comes from `project.godot`, currently `0.11.0`). Hit feedback is local presentation derived from damage/snapshot data and adds no snapshot fields or RPCs; stamina is in each player's snapshot, and dodge requests use a reliable RPC with the held direction. Dodge distance comes from each character's data; the host applies it. Air casting and the orb posture hit rule require no new wire fields. The current spike does not include prediction, relay/NAT traversal, matchmaking, accounts, or a dedicated server.

See [docs/network-spike.md](../docs/network-spike.md) for manual and automated test instructions.

## Not implemented yet

- relay / NAT traversal;
- client prediction / rollback;
- authentication and anti-cheat;
- automatic matchmaking or lobby discovery;
- dedicated server process.
