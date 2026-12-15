# net/

Networking for the 1v1 spike.

## Implemented

[network_session.gd](network_session.gd) handles:

- ENet host/join over direct IP + UDP port;
- protocol and game version handshake;
- client input messages to the host;
- host snapshot broadcasts;
- peer connect/disconnect events and rejection messages.

The host is authoritative. The current spike does not include prediction, relay/NAT traversal, matchmaking, accounts, or a dedicated server.

See [docs/network-spike.md](../docs/network-spike.md) for manual and automated test instructions.

## Not implemented yet

- relay / NAT traversal;
- client prediction / rollback;
- authentication and anti-cheat;
- automatic matchmaking or lobby discovery;
- dedicated server process.
