# THR-A10 handoff (edit-only, NOTHING RUN: no Julia, fmt, check, tests; this step finished THR-A9)
Worktree ~/code/lk-lane-thra3, branch wip/thra3, base 24e799d8b (THR-A9 code + test + handoff).

## Commits (this step)
- 690fd4a38 FIXED: the 5 owed test edits (1: `_i` builds a BigInt above the Int range; 2: junk row and `continue` line removed; 3: `lk_eq` on the (X, X) row; 4: frameAtLevel rows end the walk at fr1 by lowering `lTop`, restored; 5: `core_lang/test_thr_a9_swipl.jl<TAB>2.0` in test/pkgtest_costs.tsv after the THR-A7 line).
- b159ad05e TEST: extra rows the mutant list needs: failing old-level guesses for the redo and integer branches, (X, X) at 2^63 reads `ok` (not only the answer), a PC at position 0 in put_frame_port and put_frame_message, a foreign frame that carries a clause reference (kills the P_FOREIGN guard), a frame past `nframes` in PL_step_context.
- (next commit) tools/mutants/THR-A9.py (122 mutants, every `old` counted exactly once in src/pl-trace.jl with `python3 -I`, none equal to its `new`) + this handoff.

## Mutants (tools/mutants/THR-A9.py)
TARGETS = the A9 test only. `grep -rlw` over src/ and test/ for every mutated name finds only src/pl-trace.jl, test/static_analysis_manifest.jl (JET rows) and the A9 test; `pl_trace` also names a comment in src/pl-init.jl and `UNIFY_PORT` one in src/pl-wam.jl. `set_max_len` (also in the A7 test) and `tracemode` are not mutated.
Declared equivalents: A9-M91 (`rc &&` in put_frame_message: the put_* calls cannot fail), A9-M92 (`av == 0`: a term reference is never 0), A9-M97 (`rcw` is computed but the right comment is not padded). Listed in the file header (no mutant): `i + 1 < n` in the width loop, the unknown-port assertion, pl_trace/pl_notrace results (printMessage), PL_get_context with a live query, `interactive` message, negative depth, which text helpTrace writes, a blob atom as the new level. Mutants that kill by an exception (A9-M113, M119) are listed as kills: they do.

## Review of the THR-A9 block (src/pl-trace.jl 889-1282) by reading: no code change needed
Checked against the definitions: `PL_get_size_ex(ld, t, UInt64)` (pl-error.jl:843, returns `Union{Nothing,UInt64}`), `PL_put_frame`/`PL_put_choice` (pl-trace.jl:37, 592), `PL_cons_functor_v(ld, h, fd::word, a0)`, `lookupFunctorDef(ld.functors, _atom_word!(ld, sym), arity)`, `Code{T}(codes, literals, pc::Int)` (fields `codes`, `literals`, `pc`; immutable, `==` compares the arrays elementwise), `foreign_context{T}(control::Int, context::UInt, predicate)` with `control_t{T} = foreign_context{T}`, `queryFrame.registers_fr::Int`, `registers_pc::Code{T}`, `localFrame.programPointer::Code{T}` (never `nothing`, so `c.pc = f.programPointer` types), `debugstatus_skiplevel::UInt`, `exception_term::Int`, `levelFrame(::localFrame)::UInt32`, `PutString(::String, ::IOSTREAM)`, `set_max_len(::Int, ::AbstractString)`. Argument orders and field names match. Remaining JET-only risks (unverified, as in the THR-A9 handoff): `portname`/`portfunc` start as `nothing` then Symbol (narrowed by `!== nothing` and `::Symbol`); `kk == sym_key(...)` with `kk::Union{Nothing,UInt64}` (as THR-A7); `frameAtLevel`'s `frame` argument is only the result for level 0 (the walk starts at the environment frame, as written in THR-A9).
Test assumptions still unverified (nothing run): bare `PL_global_data{T}()` has between/3 and a P_FOREIGN definition for it; `ld.query == 0` on a bare ld; `lk_gnd(_P, BigInt)` for all three term types; `(X, X)` with the same variable in two slots; stderr noise from helpTrace/helpInterrupt.

## FOR THE AUDIT: the term-scan scan (D-0164) matches four lines, none touched
They hold swipl's own help-text word "abort" as DATA (the tracer's `a` command and the interrupt help), byte for byte from swipl 10.1.20:
- src/pl-trace.jl:1125  `("a", "ab-ort to toplevel"),`
- src/pl-trace.jl:1197  `"a:           ab-ort         b:           break\n",`
- test/core_lang/test_thr_a9_swipl.jl:333  the expected tracer help row `"a                 ab-ort to toplevel     | A ..."`
- test/core_lang/test_thr_a9_swipl.jl:348  the expected interrupt help row (as 1197)
Nothing else in the diff, the mutant file or the commit messages matches. The scan needs a waiver for these four lines (same shape as the "4 benign ab-ort atoms" line of the measure-1 scan).

## Gate commands when a slot is free (nothing of this was run)
tools/warm.sh fmt (it may rewrap long `old` strings of THR-A9.py's targets in src/pl-trace.jl: re-count with `python3 -I`); tools/warm.sh check; `warm.sh file test/core_lang/test_thr_a9_swipl.jl` on all three term types; `warm.sh file test/test_type_discipline.jl`; `tools/pkgtest_way.sh test/core_lang/test_thr_a9_swipl.jl`; push `mutants/THR-A9` at the WIP SHA (list now exists); branch-gate; term-scan grep with the four-line waiver; push `gate/thr-a9` and `mutants/THR-A9` at the same SHA.

## Left for a later piece (unchanged from the THR-A9 handoff)
suspendTrace, pl_leash, pl_visible, pl_debuglevel, enlargeMinFreeStacks, exitFromDebugger, the tracer proper (canUnifyTermWithGoal, traceAction, tracePort, ...), PL_set_trace_action / PL_get_trace_context, writeFrameGoal and its dependants, PL_describe_context, PL_backtrace*, interruptHandler, initTracer.
