# SURGE-S8 handoff (pl-tabling.c / pl-variant.c / pl-termset.c class A rows)

Branch wip/surge-s8 off origin/main 6ef672048. Edit-only: nothing was run (no Julia, no warm.sh, no push).
Commits: piece 1 (code + manifest + docs) is the ADDED: commit on the branch; piece 2 (test file + this handoff) the TEST: commit after it.

## Ported
- src/pl-termset.jl (NEW file, `# UPSTREAM:` header, included in src/LogicKernel.jl after pl-variant.jl): TermNode, TermNodeChunk, term_set,
  keyval, alloc_node, skew, `split` as `termset_split` (name forced: `Base.split`), insert_node (returns `(root, inserted)`), contains_node,
  new_term_set, term_set_destroy, term_set_insert, term_set_contains. Key = the term reference (`valTermRef(t)` is injective and ordered by t here).
- src/pl-variant.jl: `init_agenda(a::vt_pairs)`, `univ(ld, t::word) -> (definition, first-argument position)`, `reset_terms(ld, r::vt_node)`:
  named functions the cells walk (`isomorphic_cells`, `variant_cells`, `is_variant_ptr_cells`) now calls (it inlined them before; behaviour unchanged).
- src/pl-tabling.jl: `idg_flag_name(flags)::String`, `put_delay_info(ld, t, tr, nid)` (both O_DEBUG upstream; nothing calls them but the test).
- Manifest rows: test/static_analysis_manifest.jl (T block next to `is_variant_ptr_cells` and `unify_delay_info`; the term-type independent rows
  before the `# G1-GC G1-A` comment of `_DISPATCH_MANIFEST_TUPLE`). docs/architecture.md: pl-variant row extended, pl-termset row added.

## Already exists
- `TNOT` / `UNTNOT` (pl-tabling.c macros): the field `is_tnot` of the dependency (src/pl-incl.jl:3138-3145, pl-tabling.jl:1075 `IS_TNOT` DIVERGES).
- `collect_orphan_dynamic_table`: the closure inside `sweep_orphan_dynamic_tables` (src/pl-tabling.jl:3850, DIVERGES comment names it).
- `pair_hash`: replaced by `pair_map`'s `index` Dict (src/pl-incl.jl:3677-3690, DIVERGES names `pair_hash`); `pair_map_get` at pl-tabling.jl:7647.
- `tbl_is_predicate_attribute`: `_tbl_is_predicate_attribute` (src/pl-proc.jl:3209-3211, `Upstream:` comment).
- pl-variant.c `=@=` / `\=@=`: `pl_variant2_va`, `pl_not_variant2_va` (src/pl-variant.jl:399-420); `Node`: `ld.vt_nodes[i]` of `vt_node` (src/pl-global.jl:402).

## Test: test/core_lang/test_variant_termset_swipl.jl (TERM TYPES PER CHUNK: ALL)
Rows: term_set (insert/contains/AA invariants on 1000 ascending, descending and a permutation of 1008; chunk counts [232,256,256,256]; destroy;
new; alloc_node, skew, termset_split by hand; keys as term references), 23 `=@=` rows on cells with swipl 10.1.20's answers (probed 2026-12-05;
`\=@=` printed the negation on all), among them 7 rows on a shared compound cell (the `isomorphic`/`univ` path), the vt_nodes/vt_ids/agenda left
empty after each case (reset_terms), init_agenda/univ/reset_terms directly, idg_flag_name for 0..8, put_delay_info (`true` / `undefined`).

## First-run risks
- `LK.PL_cons_functor(ld, t, LK._err_functor(ld, name, n), args...)` and `ld.slots[t + 1]` holding a global compound word (the `mk` helper of the
  univ testset) follow test_term.jl / pl-cont.jl; `LK._is_gcompound(wf1)` is asserted first.
- `alloc_node` preallocates 256 `TermNode`s per chunk (as upstream's chunk holds them); the manifest rows are `must_not_allocate=false`.
- A `Union{Nothing, TermNode}` argument in the manifest rows (skew, termset_split, insert_node, contains_node): the gate may want concrete types.
- `put_delay_info`: `LK.insert_child(tr, 1, key)` and `LK.trie_serial!` as test_tabling_a1_guard.jl uses them.
- `univ` returns `Tuple{word, Int}`: the isomorphic walk is hot; check the alloc bench / `isomorphic_cells` row stays allocation-neutral.
- Not run: fmt, check, the file on three term types, test_type_discipline, port_check --write-inventory (generated inventory rows), pkgtest_way.
- No struct changed (a new file, new structs TermNode/TermNodeChunk/term_set only): no daemon restart needed for existing structs.
