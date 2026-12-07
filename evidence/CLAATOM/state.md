# CLAATOM state (class-A rows of pl-atom.c, D-1304 (2)c / D-1305). Branch wip/cla-atom, worktree ~/code/lk-cla-atom.
Pin 18168e62. Edit-only: NOTHING RUN.

## Row decisions (queue class A, 10 rows)
- `$atom_references`: port (pl-fli.jl, FRG-less PRED_IMPL in PL_predicates_from_atom) -- piece 3.
- `AGC_wanted`: BLOCKED on `GD->atoms.non_garbage`, `type->gc_margin`/`unregistered`/`non_garbage` (PL_blob_t is an immutable Julia value without them; atoms_t has no `non_garbage`, see pl-atom.jl atoms_t comment).
- `PL_agc_hook`: BLOCKED on `GD->atoms.gc_hook` field and `PL_agc_hook_t` type.
- `atom_space`: port (pl-atom.jl) -- piece 1; wiring into swi_statistics = piece 5 (separate commit).
- `compareMatch`: BLOCKED on `struct match`/`Match` (atom-completion's, with `$atom_completions`, B) and on a strcmp over atom names.
- `is_identifier_text`: port (src/os/pl-text.jl: needs PL_chars_t, loaded after pl-atom.jl) -- piece 4.
- `is_volatile_atom`: port (pl-atom.jl) -- piece 1.
- `pl_atom_hashstat`: port (pl-fli.jl + `$atom_hashstat/2` in `foreigns`, pl-ext.c:167) -- piece 2.
- `releaseReservedAtoms`: BLOCKED on `LD->atoms.reserved` (per-thread batch slot reservation, ATOM_RESERVE_BATCH, owner ATOM1: reserveAtom here reserves one slot at a time).
- `tracking`: NEEDS A RULING: compiled only under O_DEBUG_ATOMGC (cmake Debug builds: BuildType.cmake:135; the release reference swipl has none), and needs `t_tracking`, `atomLogFd` and `track_atom/2` (B) which do not exist.

## Progress (commits on wip/cla-atom, LOCAL, nothing pushed, NOTHING RUN)
- piece 1 5c1800341: is_volatile_atom, atom_space (ORIGINAL constants ATOM_STRUCT_SIZE=48, ATOM_POINTER_SIZE=8), ATOM_REF_COUNT(_MASK); manifest rows. pl-atom.jl.
- piece 2 2d0ff6483: pl_atom_hashstat (pl-fli.jl) + `$atom_hashstat/2` in `foreigns` (pl-ext.jl) + manifest row (Tuple{LD,Int,Int}).
- piece 3 12655fbbc: pl_atom_references2_va (`$atom_references/2`, pl-fli.jl, PL_predicates_from_atom) + manifest row.
- piece 4 NOT DONE (context cap hit before the edit landed): is_identifier_text in src/os/pl-text.jl (before the "T1 (R2)" section comment, after textToAtom): `function is_identifier_text(txt::PL_chars_t)::Bool`, Latin-1 branch over txt.text bytes (1-based, length bytes), WCHAR branch with `_wchar_at(txt, i)` (0-based), f_is_prolog_atom_start(first) then f_is_prolog_identifier_continue(rest), length 0 -> false, else `@assert false`; marker `# PORT: pl-atom.c is_identifier_text` + DIVERGES (placed after PL_chars_t). Manifest row after textToAtom: `(LK.is_identifier_text, Tuple{LK.PL_chars_t}, false)`.
- piece 5 NOT DONE: wire atom_space into swi_statistics (src/pl-prims.jl ~4463: `v.i = 0` -> `v.i = atom_space(ld.atoms)`; the DIVERGES text above it says atom_space is 0 -- edit that sentence). Separate commit (droppable). test_sys_swipl compares by type only.
- TESTS NOT WRITTEN (all of them), to go in test/core_lang/test_atom_table.jl (existing group file), pattern there: `atoms = _at_table()`, `LK.PL_global_data{LK.DefaultTerm}()`, `ld = LK.PL_local_data{T}(gd)`, `LK.PL_open_foreign_frame(ld)`, `t = LK.PL_new_term_refs(ld, 2)`, `LK.PL_put_atom(ld, t, mk_sym(T, :foo))`, `ctx = LK.foreign_context{T}(LK.FRG_FIRST_CALL, UInt(0), nothing)` (test_attvar_store.jl:448); read back with `LK.PL_get_integer(ld, t + 1)`. Rows wanted:
  * ATOM_REF_COUNT: masks the state bits: `ATOM_REF_COUNT(UInt32(1)|ATOM_VALID_REFERENCE|ATOM_RESERVED_REFERENCE) == 1`; built-in atom 0, looked-up atom 1.
  * is_volatile_atom: built-in (index < atoms.builtin) false; a fresh looked-up atom false (references != 0); after `fetchAtomArray(atoms, i).references = 0` for a non-built-in index true; index >= builtin only.
  * atom_space: equals `2<<MSB(highest) * 48 + buckets*8 + sum(a.length for valid atoms)` computed independently in the test; grows by exactly length(name) after one new lookupAtom (when no block/rehash boundary crossed: pick a name, compare before/after with `highest` unchanged power of two) ; a swipl value is not comparable (C layout over a different atom set): comment why.
  * pl_atom_hashstat: `$atom_hashstat(I, N)` over all i in 0:buckets-1: sum of N == atoms.statistics_atoms (unique atoms are chained; builtin all unique) and each N equals the chain length counted from atoms.table.table[i+1]; i = -1 and i = buckets fail (FFALSE); a non-integer fails. swipl: `'$atom_hashstat'(0, N)` integer only (bucket layout differs).
  * `$atom_references`: `'$atom_references'(foo, N)` N == 1 (kernel, no register_atom: DIVERGES, swipl differs: comment) ; for a built-in atom (`text`) 0; non-atom (`f(x)`) raises type_error(atom, f(x)) -- swipl: `catch('$atom_references'(f(x),_),error(E,_),true)` gives type_error(atom,f(x)); ask swipl for that one.
  * is_identifier_text: PL_chars_t Latin-1 "abc_1" true, "Abc" false (upper start), "" false, "a b" false, "1a" false; WCHAR text with UInt32 code points (e.g. 0x61,0x101 true); expected values from swipl: `atom_codes` + `char_type(X, csymf)` / `current_op`-free check is not available: pin by f_is_prolog_atom_start on the same chars (documented in the test).
  * registration: `$atom_hashstat/2` and `$atom_references/2` are system procedures with P_FOREIGN (look at test/foreign/test_builtins_swipl.jl:280-300 for the checks of the `registered as upstream registers them` testset; its `_B_FIRST` list names entries by arity, not edited).
- To RUN (queue for the warm slot): `tools/warm.sh file test/core_lang/test_atom_table.jl` on the three term types; `tools/warm.sh check`; test/test_type_discipline.jl; then the Pkg.test-way run of any changed test file.

## Declared divergences (D-1303 (3) sentences)
- atom_space (MEMORY): reports the C layout's byte counts (48-byte struct atom, 8-byte pointer, the texts' lengths) from the table's own counts, not Julia's heap; second thread: reads the table with no lock as upstream does (single-threaded kernel, nothing replaces the table under it); GC: Julia's GC owns the atoms and their names, the figure is notional and counts exactly the atoms the table holds.
- `$atom_references` (GC): count is the `references` word the table keeps (1 looked-up, 0 built-in) because register_atom/unregister_atom bookkeeping is left out; second thread: a plain read of one word; GC: nothing is ever freed, so the word never falls to 0 for a live atom.
- `$atom_hashstat`: acquire_atom_table is a plain read; second thread: none (no rehash concurrent with the walk in the single-threaded kernel); GC: none.
- is_volatile_atom: plain reads; no thread/GC divergence beyond the kernel header's (nothing is collected).
