# GAP-W2 on S03 (wip/s03-comp-wam): freeVarDefs, make_atom_reachable (pl-comp.c), VMH (pl-vmi.c)

Unit: C names at pin 18168e62. Edit-only (one comment block in src/pl-wam.jl): no Julia was run.

| name | result | where | gate owes |
|---|---|---|---|
| freeVarDefs (pl-comp.c:631) | 2, ruled divergence already written: the only caller is `freePrologLocalData` (pl-setup.c:1774), which frees `ld->comp.vardefs` (heap-allocated `vardef`s and the array); `vardefs` here is a `Dict` owned by the `compileInfo`, collected with it | src/pl-comp.jl:292 DIVERGES on `compileInfo` (names freeVarDefs, the pl-setup.c call, the reason) | a row that pins what Julia does is owed: two clauses compiled one after the other on one `ld` give the same code as each compiled alone (no `vardefs` state survives a compile). Not written: needs the test file's compile helper, not read in this piece |
| make_atom_reachable (pl-comp.c:2317) | 2, ruled divergence already written: compiled only under `#if SIZEOF_CODE < SIZEOF_WORD` (pl-comp.c:2253 call, :2288-2340 bodies); `SIZEOF_CODE` = `SIZEOF_VOIDP` (pl-incl.h:884) and `SIZEOF_WORD` = 8, so on LP64 the test is `8 < 8`, false | src/pl-comp.jl:6922 DIVERGES (also names `make_atoms_reachable`) | the row is `code` and `word` being both `UInt64` (src/pl-incl.jl): a one-line `@test` on `LK.code_t`/`LK.word_t` equal size, owed with the names of those types read from src/pl-incl.jl |
| VMH (pl-vmi.c:195, #define pl-wam.c:3454) | 2: a macro that declares a helper label; each helper is an `@label` of the run loop under its own `# PORT: pl-vmi.c <helper>` marker (274 such markers in src/pl-wam.jl), each `VMH_GOTO` site an assignment plus `@goto` | src/pl-wam.jl, comment block before `# PORT: pl-vmi.c wakeup` (this commit) | nothing: the VM inventory's `declared` column already follows the helper markers (tools/port_check.jl `VM-INVENTORY-DRIFT`) |

Struct additions: none. Daemon: none needed. S03 is the owner of the three names (STACKPLAN S03: pl-comp.c 31, pl-vmi.c 8).

# GAP-W2 on S14 (wip/s14-trie-sup-bag): allocate_indirect_block (pl-indirect.c)

Unit: C names at pin 18168e62. Edit-only (three comment lines in src/pl-trie.jl): no Julia was run.

| name | result | where | gate owes |
|---|---|---|---|
| allocate_indirect_block (pl-indirect.c:243) | 2: static helper of `reserve_indirect` (call at :296): under `tab->mutex`, makes the zeroed block `1<<idx` of the table's dynamic array of blocks when it is NULL; the kernel's table is one `Vector` that `push!` grows (src/pl-trie.jl `reserve_indirect` -> `create_indirect`), so there is no block and no lock | src/pl-trie.jl, the DIVERGES block of `reserve_indirect` (names it already; this commit adds pl-indirect.c:243-257, :296 and what Julia does) | the row is test/core_lang/test_indgap1.jl:376 (testset "reserve_indirect and create_indirect: the next slot": slots are handed out one past the last, handles 1-based). No new row: the testset asserts handles 1, 2, 3, `length(tab.values) == 3` and the stored values read back (read at :376-392, not run), which a growth that did not push would fail |

The decision is result 2 and not 3: a block layout (a mutex-guarded array of power-of-two blocks) has no purpose over a `Vector`, and the table's own DIVERGES ruling (no holes, no compare-and-swap) already stands. Struct additions: none. Daemon: none needed.
# GAP-W2 on S09 (wip/s09-proc-srcfile): gcClauseRefs, release_clause (pl-proc.c)

Unit: C names at pin 18168e62. Edit-only (one comment block in src/pl-incl.jl): no Julia was run.

| name | result | where | gate owes |
|---|---|---|---|
| release_clause (pl-proc.c:1207) | 2 as a DECLARED DIVERGENCE (audit D-1447 item 1, Q2, option B accepted: separate count, never "no marker"): `struct clause` has no `references` (src/pl-incl.jl `clause` DIVERGES, "no `references`"), so no count is released | src/pl-incl.jl, block "DECLARED DIVERGENCE" after that DIVERGES (this commit); also src/pl-proc.jl:3349 (`erased_size` kept per definition), src/pl-transaction.jl:19, :32, src/pl-event.jl:527 | the test row that pins what Julia does exists on stack S14 (test/core_lang/test_misc4.jl `t_ref_held`, `t_ref_live`, wip/misc4), not on S09: when S09 and S14 meet at the merge the row stands; until then the Q2 row is on S14's tree. The row was read by name only, not run |
| gcClauseRefs (pl-proc.c:1282) | 2, same block: no `GD->clauses.lingering` list exists (a lingering reference is dropped, src/pl-index.jl lingerClauseRef comments); src/pl-proc.jl:4136 `cleanupProcedures!` DIVERGES already says "`gcClauseRefs` is not called" | same | same |

Also in the block, without a name of its own on the gap list: acquire_clause (:1202), freeClauseRef, lingerClauseRef (same Q2 ruling, not in this step's 14).

No PORT marker is added: there is no function of the name to put one over (a function that keeps a count no reader looks at would be a second, unread state). Struct additions: none. Daemon: none needed.
