# Web-safe checklist (core: software/src)

From the ada-bot-brain template. Applies to `Rainpocket.*` core units only (v0.2 adds `Drive`, `Field`, `Autonomy`, `Api`; v0.3 adds the `Aligning` and `Ready` phases and two `rp_get` keys — all checked; the WebAssembly build uses `-gnatp` and imports only `__gnat_put_exception`); the simulator and smoke test are native runners.

- [x] No tasking
- [x] No heap, allocators, or unbounded containers
- [x] No exception handlers
- [x] No `Text_IO` or other OS/file units
- [x] Fixed-size records only
- [x] No access types, no `Unchecked_Conversion`
- [x] Contracts and ranged subtypes on quantities
- [x] Functions have no side effects; state passed in (`Step (S, I, C)`)
- [x] Integer only in the core (no floating point); integer-only host ABI (`rp_*` exports, D-004)
- [x] No elaboration needed in the browser: `rp_init` sets every state explicitly (no binder in the wasm link)
- [x] English identifiers
