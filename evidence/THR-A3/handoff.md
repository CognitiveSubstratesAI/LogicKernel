# THR-A3 handoff (edit-only, nothing run; hit the 150k context cap mid-piece)

Worktree ~/code/lk-lane-thra3, branch wip/thra3, base c1fbbd601 (wip/thra tip). Struct changed: YES (`PL_thread_info{T}` gained
a last field `return_value::Union{Nothing, record{T}}`, src/pl-incl.jl): the warm daemon restarts by itself on the first run.
THR-A3/A5 are NOT defined as "next functions" in any note (thra3_state.md / thra5_state.md are run logs of the old stack), so
the group is the thread status helpers + the property functions of thread_property/2 (pl-thread.c:2018-2036, 2695-2765, 3186-3360, 3634-3643).

## Ported (src/pl-thread.jl, before `PL_predicates_from_thread`, section "thread status and the properties of a thread")
C name -> Julia name: is_alive -> is_alive; threadName -> threadName(ld, id); symbol_alias -> symbol_alias(info);
unify_engine_status -> unify_engine_status; unify_thread_status -> unify_thread_status(ld, status, info, stat, lock);
thread_{id,alias,status,detached,debug,debug_mode,engine,thread,class}_property -> same names, (ld, info, prop).
Also: `free_thread_info` clears `return_value`; struct field added; header comment line; 15 manifest rows (test/static_analysis_manifest.jl,
after the THR-T7 rows); constructors at pl-thread.jl initPrologThreads!/alloc_thread take the extra `nothing`.
Line numbers: `grep -n 'PORT: pl-thread.c \(is_alive\|threadName\|unify_thread_status\)' src/pl-thread.jl`.

## NOT ported, and why
- system_thread_id / thread_tid_property: `PL_thread_info` has no `tid`/`pid` (set_system_thread_id sets only `has_tid`). Needs a decision (a `tid` field from `pthread_self`?).
- sizeof_thread / thread_size_property: needs sizeStackP of the stacks, sizeof_message_queue, sizeof_local_definitions (unported).
- thread_thread_property: ported as "fails" (no engines: `$engine_create` unported; DIVERGES written).
- tprop_list, advance_state, get_prop_def for threads, `thread_property/2`, `is_thread/1`: next piece, blocked on the two items above (tprop_list has 11 entries; either skip two with DIVERGES or add tid).
- NOT registered in `PL_predicates_from_thread` (would move the boot-image / r2 pins; none of the ported functions is a predicate).
- debug_thread_class / set_thread_class / update_debug_mode_from_class / `$debug_thread_class`: need `GD->thread.debug_classes` (a thread_state field) and `debugmode`; next piece (a second struct change).

## Tests written (NOT run)
test/core_lang/test_thr_a3_class_a_swipl.jl, 8 testsets r01-r08. swipl 10.1.20 answers queried and quoted in its header.
KNOWN BUGS TO FIX BEFORE THE FIRST RUN (found on re-read, could not edit past the cap):
1. `_a(:true)` / `_a(:false)` (and `_a(val ? :true : :false)`) in the test: `:true` is the Bool literal in Julia, `_a(name::Symbol)` raises a MethodError. Define `const _TRUE = _sym(Symbol("true"))`, `_FALSE` likewise and use them (r03, r06).
2. r04: the comment "with it held by this task the call raises" is wrong; the row only checks `lock=false` leaves L_THREAD held. Fix the comment.
3. r07 last row builds `ld2 = PL_local_data{_P}(gd)` and sets `ld2.thread_info = i2`: check `thread_info` is not a `const` field of PL_local_data (src/pl-global.jl; grep failed at the cap), else build the caller with `LK.alloc_thread(gd).thread_data`.
4. `lk_eq` on terms: check it is defined for `T` terms (T7 uses it the same way, so expected fine).
Also unchecked: `test/pkgtest_costs.tsv` line for core_lang/test_thr_a3_class_a_swipl.jl (copy the T7 line, 2.0); `tools/mutants/THR-A3.py` not written (TARGETS: test_thr_a3, test_thr_t2, t3, t4, t7 and the three term types).

## First-run risks
- `unify_thread_status` NOMEM arm builds exception(error(resource_error(memory),_)) with `PL_unify_functor` + `_PL_get_arg`; `mk_sym(T, Symbol("true"))` used in the src (not `:true`).
- `thread_debug_mode_property`: main's record has no `thread_data`; DIVERGES uses the calling `ld` when `ld.thread_info === info`.
- Blue formatting not run: `warm.sh fmt` needed (the `return A &&\n B` continuation lines).
- boot_image / r2_status pins may move with the new field (nothing registered, expected not).
- Not run: fmt, check, three term types, pkgtest_way, test_type_discipline (the new field is `Union{Nothing, record{T}}`: concrete union, should not add a nonconcrete-field row).
