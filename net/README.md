# net/

Networking for the 1v1 spike.

## Implemented

[network_session.gd](network_session.gd) handles:

- ENet host/join over direct IP + UDP port;
- protocol and game version handshake;
- client input (camera-relative move, yaw), jump, stance-toggle, attack, and rematch requests;
- host snapshot broadcasts (position, facing, health, score, round state, airborne/crouch/tuck flags);
- peer connect/disconnect events and rejection messages.

The host is authoritative. Current protocol version is 5 (`game_version` comes from `project.godot`). The current spike does not include prediction, relay/NAT traversal, matchmaking, accounts, or a dedicated server.

See [docs/network-spike.md](../docs/network-spike.md) for manual and automated test instructions.

## Not implemented yet

- relay / NAT traversal;
- client prediction / rollback;
- authentication and anti-cheat;
- automatic matchmaking or lobby discovery;
- dedicated server process.
