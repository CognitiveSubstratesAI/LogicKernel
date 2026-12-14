# GAP-W2 on S03 (wip/s03-comp-wam): freeVarDefs, make_atom_reachable (pl-comp.c), VMH (pl-vmi.c)

Unit: C names at pin 18168e62. Edit-only (one comment block in src/pl-wam.jl): no Julia was run.

| name | result | where | gate owes |
|---|---|---|---|
| freeVarDefs (pl-comp.c:631) | 2, ruled divergence already written: the only caller is `freePrologLocalData` (pl-setup.c:1774), which frees `ld->comp.vardefs` (heap-allocated `vardef`s and the array); `vardefs` here is a `Dict` owned by the `compileInfo`, collected with it | src/pl-comp.jl:292 DIVERGES on `compileInfo` (names freeVarDefs, the pl-setup.c call, the reason) | a row that pins what Julia does is owed: two clauses compiled one after the other on one `ld` give the same code as each compiled alone (no `vardefs` state survives a compile). Not written: needs the test file's compile helper, not read in this piece |
| make_atom_reachable (pl-comp.c:2317) | 2, ruled divergence already written: compiled only under `#if SIZEOF_CODE < SIZEOF_WORD` (pl-comp.c:2253 call, :2288-2340 bodies); `SIZEOF_CODE` = `SIZEOF_VOIDP` (pl-incl.h:884) and `SIZEOF_WORD` = 8, so on LP64 the test is `8 < 8`, false | src/pl-comp.jl:6922 DIVERGES (also names `make_atoms_reachable`) | the row is `code` and `word` being both `UInt64` (src/pl-incl.jl): a one-line `@test` on `LK.code_t`/`LK.word_t` equal size, owed with the names of those types read from src/pl-incl.jl |
| VMH (pl-vmi.c:195, #define pl-wam.c:3454) | 2: a macro that declares a helper label; each helper is an `@label` of the run loop under its own `# PORT: pl-vmi.c <helper>` marker (274 such markers in src/pl-wam.jl), each `VMH_GOTO` site an assignment plus `@goto` | src/pl-wam.jl, comment block before `# PORT: pl-vmi.c wakeup` (this commit) | nothing: the VM inventory's `declared` column already follows the helper markers (tools/port_check.jl `VM-INVENTORY-DRIFT`) |

Struct additions: none. Daemon: none needed. S03 is the owner of the three names (STACKPLAN S03: pl-comp.c 31, pl-vmi.c 8).
