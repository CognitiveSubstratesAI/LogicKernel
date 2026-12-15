# PLACE2 handoff (branch wip/place2, off wip/s02-thread d83190917; edit-only, nothing run)

The S02 tip already holds most of the 16 names: the GAPS9 snapshot (names62.tsv) predates S02-ENG, which put the
engine predicates and the size properties on the stack. Markers read at d83190917 (tools/port_check.jl credits by marker
name, `as <julia-name>` is ignored; a `$pred` is credited by the marker of its C name):

| name | state at d83190917 | action |
|---|---|---|
| halt_grace_time | `# PORT:` pl-thread.jl:6568 + body, manifest row | already placed |
| sizeof_thread | pl-thread.jl:2771 + body, manifest row | already placed |
| thread_size_property | pl-thread.jl:2806 + body, manifest row | already placed |
| PL_thread_at_exit | pl-thread.jl:849 + body, manifest row | already placed |
| $engine_create | marker named `$engine_create` (pl-thread.jl:4878) | marker renamed to the C name `engine_create` (as pl_engine_create3_va), the form the coverage credit reads (PRED_IMPL("$engine_create", 3, engine_create, 0)) |
| engine_destroy | `# PORT: ... engine_destroy as pl_engine_destroy1_va` :4949, manifest row | already placed |
| interactor_post_answer_nolock | :4969 + body, manifest row | already placed |
| interactor_post_answer | :5051 + body, manifest row | already placed |
| engine_next | `... as pl_engine_next2_va` :5073, manifest row | already placed |
| engine_post | `... as pl_engine_post2_va` :5083 and `pl_engine_post3_va` :5108, manifest rows | already placed |
| engine_fetch | `... as pl_engine_fetch1_va` :5118, manifest row | already placed |
| sizeof_local_definitions | marker + body at pl-thread.jl:2753, called from sizeof_thread; NO manifest row | manifest row added |
| free_mstate | only a DIVERGES comment (no marker, no function: S02 commit 93f11554c, D-1461 item 2) | marker + function `free_mstate(state::Int)::Nothing` (releases nothing: the state is the `Int` of `_mpenc`), called in the FRG_CUTTED branch of mutex_property/2 as upstream; manifest row |
| unalloc_mutex_symbol | `# PORT: pl-mutex.c unalloc_mutex_symbol as MutexFreeHook` pl-mutex.jl:188 + callable struct, manifest rows | already placed |
| register_event_function | pl-event.jl:182 + body, manifest row | already placed |
| PL_yielded | pl-wam.jl:3323 + body, manifest row | already placed |

Not run: port_check, fmt, check. No foreign predicate row registered (the boot pin 132 is untouched).
Risks for the gate: free_mstate is a no-op body (an equivalent-mutant shape: a mutant that deletes the call in the cut branch
cannot be killed); the marker rename `$engine_create` -> `engine_create` moves the credit from the direct name to the C-name path
(arity 3 only, registered to pl_engine_create3_va): port_check's coverage table should be read once after the first check.
