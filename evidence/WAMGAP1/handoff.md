# WAMGAP1 handoff (edit-only; branch wip/wamgap1 from origin/main 90454472c)

Source list: /home/shivaji1012/code/lk-lane-prof1/evidence/GAPS1/real_gaps.tsv (class REAL-GAP, src/pl-wam.c, 15 rows).
Nothing was run: no julia, no fmt, no check, no tests, no push. All code below is UNCHECKED (it was not even loaded).

## The 15 names: what each is

| name | verdict | where |
|---|---|---|
| API_STUB | SKIP: a C macro (`API_STUB(type) (PL_x)(...) ( return PL_x(); )`, pl-wam.c:366 generates the exported wrapper functions of the API); no Julia meaning, the Julia API functions are plain functions | - |
| FOREACH_VMH | SKIP: a C preprocessor macro (pl-wam.c:3500 region, the VMH helper-argument machinery `VMH_ARGS*`); the Julia run loop has labelled helpers, no macro | - |
| protect_var | WRITTEN (piece 1) | src/pl-wam.jl |
| unify_gl | WRITTEN (piece 1) | src/pl-wam.jl |
| put_call_goal | WRITTEN (piece 1) | src/pl-wam.jl |
| grow_trail_ptr | WRITTEN (piece 1) | src/pl-wam.jl |
| print_unhandled_exception | WRITTEN (piece 1); the design comment in b_throw_debug that names it is left as is: the function now exists, nothing calls it | src/pl-wam.jl |
| PL_set_query_data, PL_query_data | WRITTEN (piece 1): new field `data::Vector{Any}` of `queryFrame` (pl-incl.jl), constructor arg in `_grow_pool!` (pl-gc.jl), `PL_MAX_QUERY_DATA = 2` (SWI-Prolog.jl), cleared in `PL_open_query` | src/pl-wam.jl |
