# SURGE-S7 handoff (src/pl-atom.c class A, 10 rows)

Branch wip/surge-s7 off origin/main 6ef672048. Edit-only: nothing was run. Piece 1 (code) is committed; the manifest rows, the test file,
the architecture rows and the boot-image pin are NOT done: the first agent hit the context cap. The next piece is a new agent.

## Ported (code, committed in piece 1)
- src/pl-atom.jl (appended at the end, header NOT PORTED comment updated): `ATOM_REF_COUNT_MASK`, `ATOM_REF_COUNT` (pl-incl.h),
  `sizeof_atom` (ORIGINAL, 48), `_c_strcmp` (ORIGINAL helper, strcmp over byte vectors), `tracking(a, t_tracking)` (t_tracking is an
  argument: DIVERGES), `is_volatile_atom(atoms, a)`, `atom_space(atoms)::Int`, `struct Match` (C `struct match`; `match` is Base.match),
  `stringMatch`, `compareMatch(m1, m2)::Int`.
- src/os/pl-text.jl: `is_identifier_text(txt::PL_chars_t)::Bool` (header gained `UPSTREAM: ... src/pl-atom.c`; ENC_ISO_LATIN_1 and ENC_WCHAR, other -> false).
  It lives there because PL_chars_t is defined after pl-atom.jl and pl-fli.jl in the include order.
- src/pl-fli.jl (before `PL_predicates_from_atom`): `atom_references(ld, A1, A2)::Bool` (the `$atom_references/2` body), `pl_atom_references2_va`,
  `pl_atom_hashstat(ld, idx, n)::foreign_t` (FRG `$atom_hashstat/2`); `PL_predicates_from_atom` gained `$atom_references/2` after `blob/2`.
- src/pl-ext.jl: `foreigns` gained `PL_extension("\$atom_hashstat", 2, pl_atom_hashstat, 0x00)` before `$garbage_collect/1` (pl-ext.c:167).

## Already exists
- none of the rows (git log -S over all refs for each name: no earlier marker). `$atom_references/2` was once "refused by name" (d2f126fcb), the refusal is gone on main.

## Blocked on (not ported, listed in the pl-atom.jl header)
- `AGC_wanted`: `GD->atoms.non_garbage` and the per-type `unregistered`, `non_garbage`, `gc_margin` (atoms_t and PL_blob_t / blob_registration have none).
- `PL_agc_hook`: `GD->atoms.gc_hook` field and the `PL_agc_hook_t` type.
- `releaseReservedAtoms`: `LD->atoms.reserved` and the batch `reserveAtom` (owner ATOM1; `reserveAtom` here takes one slot at a time).
- `track_atom/2` (`$track_atom`, O_DEBUG_ATOMGC) and `atomLogFd`: not in the row list; only `tracking` is ported.

## TO DO (next piece, in this order)
1. test/static_analysis_manifest.jl rows. Non-T block next to `(LK.lockAtoms, Tuple{LK.atoms_t}, true)` (~line 6156):
   `(LK.ATOM_REF_COUNT, Tuple{UInt32}, true)`, `(LK._c_strcmp, Tuple{Vector{UInt8}, Vector{UInt8}}, false)`,
   `(LK.tracking, Tuple{LK.atom, Vector{UInt8}}, false)`, `(LK.is_volatile_atom, Tuple{LK.atoms_t, UInt64}, true)`,
   `(LK.atom_space, Tuple{LK.atoms_t}, false)`, `(LK.stringMatch, Tuple{LK.Match}, false)`, `(LK.compareMatch, Tuple{LK.Match, LK.Match}, false)`,
   `(LK.is_identifier_text, Tuple{LK.PL_chars_t}, false)` (next to `(LK.PL_canonicalise_text, Tuple{LK.PL_chars_t}, false)`, ~6167).
   T block (LD = PL_local_data{T}) after `(LK.pl_garbage_collect_atoms0, Tuple{LD}, false)` (~2931), comment `SURGE-S7`:
   `(LK.atom_references, Tuple{LD, Int64, Int64}, false)`, `(LK.pl_atom_references2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false)`,
   `(LK.pl_atom_hashstat, Tuple{LD, Int64, Int64}, false)`. `Match` has no constructor row (as `atom`).
2. docs/architecture.md: pl-atom.jl row (line ~799): add "since SURGE-S7 `is_volatile_atom`, `atom_space`, `compareMatch`, `tracking`; AGC_wanted, PL_agc_hook,
   releaseReservedAtoms blocked on new atom-table fields"; pl-fli.jl row: `$atom_references/2`, `$atom_hashstat/2`; pl-text.jl row: `is_identifier_text`, and add
   `src/pl-atom.c` to its upstream cell; pl-ext row if one lists the FRG entries.
3. test/db/test_boot_image_swipl.jl: `$atom_references/2` and `$atom_hashstat/2` are swipl boot-image foreign rows of `system` (docs/r2_upstream.tsv lines 12-13), so
   registering them lowers `_BI_KERNEL_MISSING_FOREIGN` (line 221, now 187) by 2 to 185, DERIVED, NOT RUN (add a dated comment line as the file's earlier ones).
   Check `_BI_KERNEL_COLUMNS`: the two rows now enter `common`; their flag columns must equal the oracle's (FRG flags 0; `$atom_references` PRED_DEF flags 0 with VARARGS as the
   other PRED_DEF rows; compare with how `blob/2` and `dwim_match/3` stand in the file: no entry for them means the same rule holds). If unsure, say so in the hand-back for the gate.
4. Test file test/core_lang/test_atom_class_a_swipl.jl, header `# ORIGINAL: SURGE-S7's gate ...` and `# TERM TYPES PER CHUNK: ALL — src/pl-atom.jl, src/pl-fli.jl, src/os/pl-text.jl`;
   follow ~/code/lk-surge-s7 `git show wip/port-q8:test/core_text/test_write_class_a_swipl.jl` (helpers `_q8_engine`, `_q8_formal`, `_q8_is_error`, copy as `_s7_*`).
   Rows (hand-written; nothing can be run so swipl was not asked; say so in the header, and where swipl can answer, the gate's operator may add the oracle):
   - `LK.atom_references`: built-in atom `true` -> 0 (registerBuiltinAtoms sets VALID|RESERVED, count 0); a fresh atom (`_rs("s7fresh_atom")`, via `_q8_engine`'s putSlotValue!) -> 1; integer 1 -> false and
     `type_error(atom, 1)`; unbound -> `instantiation_error`; blob atom handled (optional). Result read with `lk_value(lk_answer(ld, t+1))`. Registration after `blob/2` in `LK.PL_predicates_from_atom`.
   - `LK.pl_atom_hashstat`: bucket sums over `0:buckets-1` equal the number of unique atoms chained (`statistics_atoms` minus non-unique; use the table's chained count as test_atom_table.jl `_at_chained`),
     index -1 and index `buckets` fail, a non-integer fails; registered in `LK.foreigns` before `$garbage_collect`/1.
   - `LK.is_volatile_atom` on a table `LK.do_init_atoms!(LK.atoms_t())`: a builtin word false; a new atom (references 1) false; after `a.references = 0` on a new atom true.
   - `LK.atom_space`: equals `(2 << MSB(highest)) * 48 + buckets*8 + sum(length of valid atoms)` computed independently in the test over the table; grows by `length` after a new atom (when no block is added).
   - `LK.compareMatch` on `LK.Match(atomValue(t, w1), n)`: sign agrees with `cmp` of the texts (abc < abd, "a" < "ab", equal 0, a name with trailing NUL padding); `LK.tracking(a, bytes)` true for the text atom of that name, false for a different text and for a non-text blob type.
   - `LK.is_identifier_text` on `LK.PL_chars_t(bytes, n, LK.ENC_ISO_LATIN_1, true)` and ENC_WCHAR (`reinterpret(UInt8, UInt32[...])`): "abc" true, "a1_" true, "Abc" false, "_x" false, "" false, "a b" false, "é" (Latin-1 0xE9) true, "日本" wide true, "a.b" false, 1-char "a" true.
5. Then: `tools/warm.sh fmt`, `check`, the test file on three term types, test_type_discipline, `julia --project=. tools/port_check.jl --write-inventory`, `tools/pkgtest_way.sh test/core_lang/test_atom_class_a_swipl.jl`, pubscan 0/0/0 over origin/main..HEAD.

## First-run risks
- No struct of the atom table changed (`atoms_t`, `atom`, `blob_registration` untouched): no daemon restart for those; a new struct `Match` is added (a new type: harmless).
- `foreigns` gained an entry: the generated `_fcall_det` tree and the boot-image test (item 3) read it; a test that counts `foreigns` was not found (git grep for `LK.foreigns` in test: none).
- `PL_extension(... pl_atom_hashstat, 0x00)` follows the other FRG rows (`pl_dwim_match`), whose functions take `(ld, t1, t2, ...)`.
- `is_identifier_text` is in pl-text.jl, calls `f_is_prolog_atom_start` (pl-read.jl, later load: resolved at run time, as the neighbours do).
- `ATOM_REF_COUNT_MASK = ~ATOM_STATE_MASK` is a UInt32 const; lint_globals reads module-level constants only for mutable state.
- the statistics key `atom_space` (src/pl-prims.jl ~4463) still answers 0; wiring it to `atom_space(ld.atoms)` changes a statistics answer and was left for the gate's decision (a test may pin 0).
