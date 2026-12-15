# Roadmap

## North star

An open-source 3D arena framework where characters, maps, and leagues are community-driven. Official infrastructure stays small and transparent; unofficial play and community leagues do not need official approval.

## First eight weeks: 1v1 vertical slice

Assumption: 2-3 people working at high intensity. Part-time work roughly doubles the timeline.

| Week | Goal | Main work | Gate |
|---|---|---|---|
| 1 | Foundation | Repo, license, character data shape, grey-box network spike, base rig | Two clients can connect and move |
| 2 | Grey-box 1v1 | One placeholder character, basic attack/hit/health/rounds, rematch, version check, direct connect | **Gate 1:** two machines complete three rounds. No art before this passes. |
| 3 | Second character | Second character data, three skills per character, skill modules, stats, validator, character select | A third character can be added through data only |
| 4 | Playtest | Grey-box hit feedback, latency/disconnect tests, five external testers, bug fixing | **Gate 2:** external testers find the core loop worth playing again |
| 5 | Art pass | One map, two visual variants on one rig, VFX/SFX, one music loop, UI | 60 fps target; feedback is readable |
| 6 | Build and docs | Menus, room UI, results, settings, Windows build, README, known issues, asset ledger | **Gate 3:** clean Windows build, feature freeze |
| 7 | Release candidate | Ten-plus matches, network tests, blocker fixes, real gameplay capture, launch post draft | **Gate 4:** no release blockers |
| 8 | Public developer preview | GitHub Release, 45-60 second trailer, launch post, Discord/QQ, first public playtest | 5-10 external players complete a match; useful issues collected |

## Do not cut

- Two characters, one map, 1v1 room, version check.
- Hit feedback.
- Data-driven character path.
- Windows build, README, license, connection instructions.
- Real gameplay capture.

## Can cut if the schedule slips

- Second map, third character.
- Full soundtrack (one loop is enough).
- Extra VFX, skins, story, tutorial levels.
- Website, accounts, automatic matchmaking, ranked, character editor, community ratings.

## Later, only after the vertical slice

1. Character package sharing and a validator for community creators.
2. Community-run leagues, initially organized through GitHub/Discord/QQ with direct connection.
3. A minimal community hub page (not a full platform).
4. Optional official showcase/ranked pool with a small curated roster, if the community asks for it.

## Launch definition

A successful first launch is not a large view count. It is:

- 5-10 external players complete a real 1v1 match;
- at least two people outside the team can host and join;
- useful issues and at least one contributor or character creator show up.

The first public build is a developer preview, not a finished game.
