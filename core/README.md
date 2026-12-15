# core/

Planned home for the character-agnostic combat and session logic:

- movement and input application;
- hit detection and damage;
- rounds and match state;
- data-driven skill module interfaces.

**No code yet.** The first grey-box implementation will start here or be split with `net/` once the 1v1 network spike is understood.

Rule: no character-specific branches. If a behavior only applies to one character, it belongs in that character's data or in a reusable module.
