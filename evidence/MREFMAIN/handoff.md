# MREF-MAIN handoff (edit-only re-fit of 17 mutant lists on main 0e318890; branch wip/mref-main)

Nothing was compiled or run: no Julia, no warm.sh, no daemon, no push. Only `python3 -I`, git. Model: evidence/MREF/handoff.md (MREF-S02).

## The extractor (one for every count)
`runpy.run_path("tools/mutants/<LIST>.py")["MUTANTS"]` over ALL lists, then `open(m["file"]).read().count(m["old"])` per row (text mode, as
`tools/mutate_ci.py one` reads it); a row is good at count 1. Also checked: `old` non-empty, `new` present, `old != new`.
The script is not committed (scratch only); it is the 20 lines above.

## Before (main 0e318890): 259 lists with MUTANTS, 8799 rows, 33 bad rows; 0 rows with an empty `old`, a missing `new`, or old == new
The S02 scan counted 283 lists / 10046 rows (another tree); on this tree the set of bad rows differs from the brief in TWO ways:
(a) LB2c LB2-22 is bad too (count 2) and is NOT in the brief: re-fitted here (LB2c has 81 rows);
(b) TB5-O5 is bad (count 0) and is not in the brief: it is MREF-S02's row (re-fitted on wip/mref-s02: 16 -> 8 spaces); left alone here so
    that the two branches do not conflict. After both land it matches. This branch's scan ends with exactly that one row bad.

## After (tip of wip/mref-main): 8799 rows, 1 bad (TB5-O5, S02's); `plan` count = rows in every list below; `tools/test_mutate_ci.py`: 25 tests OK
All target files of the 17 lists exist. No row was voided: rows before = applied in every list.

| list | rows (before = applied) | re-fitted rows |
|---|---|---|
| ARGINL | 27 | D3 |
| AV5 | 12 | V3 |
| AV6 | 38 | C1, C2, T4 |
| BLOB | 14 | M8 |
| DICT | 25 | D1, D2 |
| ENG3d | 11 | ENG3-3, ENG3-5 |
| FRAMEWATCH | 27 | FW-A2, A3, A4, A5 |
| G1C | 24 | P1 |
| LB2B | 47 | E4 |
| LB2c | 81 | LB2-22 (extra) |
| LB7 | 105 | A24, A25, C1, C2, C3, C9, C11 |
| P1 | 39 | A9 |
| Q10C | 48 | Q10-39, Q10-43, Q10-48 |
| RDDICT | 53 | O1 |
| S1 | 62 | S1-65 |
| THREAD-EXIT | 11 | TE-M9 |
| V9g | 56 | CT4 |

## What each re-fit did (anchor by behaviour, D-0238)
- ARGINL-D3: B_ARG_CF's `consInt(i)` line of the decompiler (the A_INTEGER line has the same expression); `+ 1` on it.
- AV5-V3: `unvisit_cells`' branch, with the next lines (`unvisit_marked_cells` has the same `if`); `isAttVar(w)` dropped.
- AV6-C1: the attvar branch of `can_share_cells` is `elseif false` (an attvar falls through to "true": shared as ground).
  C2: `must_copy_attvar` (now three arguments) starts with `if false`: never walks the attributes. T4: `TrailCyclic(ld, f)` before
  `ld.gstack[f] = consPtr(attr, ...)` removed (a function call now, not `push!(ld.cp_lstack, f)`; the `old` takes in the line below to be unique).
- BLOB-M8: `_atom_payload`'s `if is_blob(p)` at function level -> `if false && is_blob(p)`.
- DICT-D1/D2: dict_pairs/3 sorts through `pl_dict_sort_indexes` (`cmp_dict_index`) via `pl_for_dict`; D1 `lt=(a, b) -> a < b` (pairs stay in storage
  order), D2 `> 0`. Also reached by every other caller of PL_FOR_DICT_SORTED (more kills, not fewer).
- RDDICT-O1: `dict_order_term_refs` sorts with `sortperm(indexes[1:count]; lt=compare_term_refs...)`; `new` is `ord = collect(1:count)` (3 lines -> 1).
- ENG3-3/5: `_check_foreign_environment(ld, "PL_new_term_ref")` is also in `PL_new_nil_ref`; `old` runs on to `return PL_new_term_ref(ld)`.
- FW-A2..A5: `Symbol("true")`/`Symbol("false")` instead of `:true`/`:false` in the `top`, `skipped`, `hidden`, `has_alternatives` keys; same inversion.
- G1C-P1: the interrupt test is on two lines (`is_signalled_unblocked(sl)`); `old` takes both lines, `new` `if false`.
- LB2B-E4: `sort_expand` is `sort(files; lt=...compareBagEntries...)`; `new` `return files`.
- LB2-22: whole `highSourceFileIndex(...) = length(gd.files_array) + 1` line (another `+ 1` is in pl-srcfile.jl:37).
- LB7: `cleanupOptListP(o.scriptFiles|o.goals)` -> `nothing` (A24, A25); `opt_append(o.<list>, argv0[k])` for C1, C2, C3, C9, C11 (not `push!(..., String(...))`).
- P1-A9: `old` begins with compound_name_arity/3's own `ensureGlobalSpace(... :compound_name_arity3)` line (the functor line occurs 4 times).
- Q10-39: `old` runs to `txt = PL_get_text(...)` (put_token; put_quoted has the same lookup). Q10-43: current_blob's `return PL_unify_atom(ld, type, ...)` one level deeper,
  `new` `return FTRUE`. Q10-48: same fault, today's indentation.
- S1-65: `setFileNameStream_unlocked(gd, s, ...)` in openStream. TE-M9: the main thread record's `name = mk_sym(T, :main)` -> `:other`
  (thread_self answers the alias). CT4: `can_share_cells(ld, a, flags)`.

## Compiles by inspection (no `new` was compiled)
Every `new` is the old text with a condition replaced by `false`/dropped, a statement replaced by `nothing`, a literal or an `<`/`>` swapped, or a
list field swapped for another `Vector{String}` (LB7 C1/C2/C3). The two that need a look: DICT-D1's `lt=(a, b) -> a < b` on a `Vector{Int}` (fine), AV6-C1's `elseif false`
followed by the old `return ...` body (dead code, no warning is an error).

## Risks
- A NO VERDICT (does not load) or BADMATCH in the CI table is a re-fit gone wrong: read those rows first.
- AV6-C1 is now "the attvar branch never taken": it is stronger than the old row where COPY_MARKED is set (attvar with clear marks was already shared there); a kill by ct05f stays likely.
- V9g CT4 keeps its narrow target (test_copyterm_swipl.jl only); `can_share_cells` is also reached by test_attvar_wakeup.jl (AV6's target). Widen it if CT4 survives.
- LB7-A24/A25: `cleanupOptListP` is the reset; the old rows said `empty!`; if the helper is ever inlined the row needs a re-fit again.

## What the gate must do
Run the 17 lists in the CI battery (none run locally). Read BADMATCH and NO VERDICT rows first, then survivors of the re-fitted rows above.
Merge with wip/mref-s02: disjoint lists, except that S02 edits TB5.py (not touched here). The scan after both: 0 bad rows expected.
