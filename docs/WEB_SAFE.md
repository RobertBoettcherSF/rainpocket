# Web-safe checklist (core: software/src)

From the ada-bot-brain template. Applies to `Rainpocket.*` core units only; the simulator and smoke test are native runners.

- [x] No tasking
- [x] No heap, allocators, or unbounded containers
- [x] No exception handlers
- [x] No `Text_IO` or other OS/file units
- [x] Fixed-size records only
- [x] No access types, no `Unchecked_Conversion`
- [x] Contracts and ranged subtypes on quantities
- [x] Functions have no side effects; state passed in (`Step (S, I, C)`)
- [x] Integer only in the core (no floating point)
- [x] English identifiers
