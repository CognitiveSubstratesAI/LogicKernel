# ORIGINAL: LEFTROWS5's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFTROWS5.py — the mutation battery of LEFTROWS5 (the pl-wam.c LEFT rows written on wip/lane-leftrows5):
# src/pl-wam.jl `pendingSignal`, `PL_query_engine`, `uncachableException`, `resourceException`, `is_qualified`, `dbg_except_discard_frame`.
# Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as tools/mutants/DICT.py, LEFTROWS6.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`,
# optional `equivalent`.
# NOT RUN YET (written edit-only, 2026-12-08, NOTHING compiled or run): the KILLs are read off the rows this lane added (all hand-written from
# the C text: internal functions, swipl cannot be asked): G1C = test_g1c_wiring_swipl.jl (pendingSignal), QU = test_query.jl (PL_query_engine),
# EX = test_exceptions_swipl.jl (uncachableException, resourceException), MP = test_meta_predicate_swipl.jl (is_qualified), AT = test_atom_text_swipl.jl
# (dbg_except_discard_frame, the not-watched arm).
# Every `old` was counted EXACTLY once in its file at the wip/lane-leftrows5 tip by a python3 -I script (a text count, no Julia).
# RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
# TARGETS (audit D-0238), grepped 2026-12-08: NONE of the six functions has a caller in src/ (grep over src/*.jl and src/os/*.jl: only the
# definition), so each is run only by the rows of its own lane test file; test/test_type_discipline.jl (the three term types) is in every list as DICT.py's.
# NOT LISTED (each with its reason):
#   * pendingSignal `sig < SIG_PROLOG_OFFSET && return 0` DROPPED: EQUIVALENT. For a valid OS signal 1 <= sig < SIG_PROLOG_OFFSET the shift count
#     is negative, Julia's `>>` by a negative count is `<<`, and the low bit of a left shift by >= 1 is 0: the same 0 (src/pl-wam.jl:228).
#   * dbg_except_discard_frame `(flags & FR_WATCHED) != 0` inverted / the watched arm's `frameFinished`: OPEN GAP, NO TEST separates them. The one row
#     (AT) drives an unwatched frame with neither FR_CLEANUP nor FR_NOTIFY, where `frameFinished` is a no-op (src/pl-wam.jl:1383-1392) and the two arms
#     differ only in `FINISH_EXTERNAL_EXCEPT` against `FINISH_EXTERNAL_EXCEPT_UNDO` (the `Undo!` at src/pl-wam.jl:1563), whose effect on the bindings
#     of the solution depends on where the foreign choice's mark is taken: not decidable without a run. A row needs a frame with FR_NOTIFY and a hook,
#     or a binding made after the choice's mark: for the gate step.
#   * uncachableException / resourceException with `_is_gcompound(w)` dropped: the atom words used in the rows index `ld.gstack` out of the stored
#     functors or out of range: the verdict (a wrong word compared, or a BoundsError) is not predictable by reading: not listed.
AT = "test/core_text/test_atom_text_swipl.jl"
EX = "test/foreign/test_exceptions_swipl.jl"
G1C = "test/core_lang/test_g1c_wiring_swipl.jl"
MP = "test/core_lang/test_meta_predicate_swipl.jl"
QU = "test/foreign/test_query.jl"
TT = "test/test_type_discipline.jl"
TARGETS = [AT, EX, G1C, MP, QU]
PW = "src/pl-wam.jl"
MUTANTS = [
    # ── pendingSignal ──
    dict(id="LR5-P1 pendingSignal takes every number for a valid signal (the `IS_VALID_SIGNAL` test is `true`) (KILL G1C: `pendingSignal(ld, 0) == -1` and `MAXSIGNAL + 1`)", file=PW, targets=[G1C, TT],
         old="    if IS_VALID_SIGNAL(sig)                         # if ( IS_VALID_SIGNAL(sig) && ld )\n",
         new="    if true                                         # if ( IS_VALID_SIGNAL(sig) && ld )\n"),
    dict(id="LR5-P2 pendingSignal answers 1 for an OS signal (KILL G1C: `pendingSignal(ld, 2) == 0`)", file=PW, targets=[G1C, TT],
         old="        sig < SIG_PROLOG_OFFSET && return 0         # (no OS signal is ever pending)\n",
         new="        sig < SIG_PROLOG_OFFSET && return 1         # (no OS signal is ever pending)\n"),
    dict(id="LR5-P3 pendingSignal reads the bit one place too high (KILL G1C: after raiseGcSignal!(SIG_GC), `pendingSignal(ld, SIG_GC) == 1`)", file=PW, targets=[G1C, TT],
         old="        return Int((ld.gc.sig_pending >> (sig - SIG_PROLOG_OFFSET)) & UInt64(1))  # WSIGMASK_ISSET(ld->signal.pending, sig)\n",
         new="        return Int((ld.gc.sig_pending >> (sig - SIG_PROLOG_OFFSET + 1)) & UInt64(1))  # WSIGMASK_ISSET(ld->signal.pending, sig)\n"),
    dict(id="LR5-P4 pendingSignal answers 0 for an invalid number (KILL G1C: `== -1` for 0 and MAXSIGNAL + 1)", file=PW, targets=[G1C, TT],
         old="    end\n\n    return -1\nend\n\n# THR-T11 (design row R6 (b))",
         new="    end\n\n    return 0\nend\n\n# THR-T11 (design row R6 (b))"),
    # ── PL_query_engine ──
    dict(id="LR5-Q1 PL_query_engine answers `nothing` (KILL QU: `PL_query_engine(ld, qid) === ld`)", file=PW, targets=[QU, TT],
         old="PL_query_engine(ld::PL_local_data, qid::Int) = ld  # return qid->engine\n",
         new="PL_query_engine(ld::PL_local_data, qid::Int) = nothing  # return qid->engine\n"),
    # ── is_qualified ──
    dict(id="LR5-Y1 is_qualified answers the inverse (KILL MP: `qual(m:g)` is true, `!qual(m-g)`)", file=PW, targets=[MP, TT],
         old="    return _is_colon2_word(ld, k, w)                # hasFunctor(*p, FUNCTOR_colon2)\n",
         new="    return !_is_colon2_word(ld, k, w)               # hasFunctor(*p, FUNCTOR_colon2)\n"),
    dict(id="LR5-Y2 is_qualified answers true for everything (KILL MP: `!qual(m-g)`, `!qual(:)`, the variable)", file=PW, targets=[MP, TT],
         old="    return _is_colon2_word(ld, k, w)                # hasFunctor(*p, FUNCTOR_colon2)\n",
         new="    return true                                     # hasFunctor(*p, FUNCTOR_colon2)\n"),
    # ── uncachableException ──
    dict(id="LR5-X1 uncachableException answers 0 for an unwind/1 ball (KILL EX: `got != 0 && got == w` for the unwind balls)", file=PW, targets=[EX, TT],
         old="        return w                                    # return *p\n    end\n\n    return word(0)\nend\n\n# PORT: pl-wam.c resourceException",
         new="        return word(0)                              # return *p\n    end\n\n    return word(0)\nend\n\n# PORT: pl-wam.c resourceException"),
    dict(id="LR5-X2 uncachableException answers the ball's word for every ball (KILL EX: `unc(_es(:foo)) == 0`, the unwind/2 and error/1 balls)", file=PW, targets=[EX, TT],
         old="    end\n\n    return word(0)\nend\n\n# PORT: pl-wam.c resourceException",
         new="    end\n\n    return w\nend\n\n# PORT: pl-wam.c resourceException"),
    dict(id="LR5-X3 uncachableException looks for unwind/2 (KILL EX: the unwind/1 balls give 0, the unwind/2 ball gives its word)", file=PW, targets=[EX, TT],
         old="       ld.gstack[valPtr(w)] ==\n        lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :unwind)), 1)\n",
         new="       ld.gstack[valPtr(w)] ==\n        lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :unwind)), 2)\n"),
    dict(id="LR5-X4 uncachableException looks for error/1 instead of unwind/1 (KILL EX: the unwind/1 balls give 0, `error(x)` gives its word)", file=PW, targets=[EX, TT],
         old="       ld.gstack[valPtr(w)] ==\n        lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :unwind)), 1)\n",
         new="       ld.gstack[valPtr(w)] ==\n        lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :error)), 1)\n"),
    # ── resourceException ──
    dict(id="LR5-E1 resourceException looks for error/1 (KILL EX: `error(resource_error(stack), c)` gives 0, `error(x)` is taken)", file=PW, targets=[EX, TT],
         old="       ld.gstack[valPtr(w)] ==\n        lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :error)), 2)\n",
         new="       ld.gstack[valPtr(w)] ==\n        lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :error)), 1)\n"),
    dict(id="LR5-E2 resourceException looks for unwind/2 for the outer functor (KILL EX: `res(error(resource_error(stack), c)) == stack`)", file=PW, targets=[EX, TT],
         old="       ld.gstack[valPtr(w)] ==\n        lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :error)), 2)\n",
         new="       ld.gstack[valPtr(w)] ==\n        lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :unwind)), 2)\n"),
    dict(id="LR5-E3 resourceException accepts type_error/1 for resource_error/1 (KILL EX: `error(type_error(a, b), c)` is a type_error/2 and `resource_error(a, b)` arity 2 are 0; the stack rows give 0)", file=PW, targets=[EX, TT],
         old="           ld.gstack[valPtr(wa)] ==\n            lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :resource_error)), 1)\n",
         new="           ld.gstack[valPtr(wa)] ==\n            lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :type_error)), 1)\n"),
    dict(id="LR5-E4 resourceException accepts resource_error/2 (KILL EX: `error(resource_error(a, b), c)` is 0, the resource_error/1 rows give 0)", file=PW, targets=[EX, TT],
         old="           ld.gstack[valPtr(wa)] ==\n            lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :resource_error)), 1)\n",
         new="           ld.gstack[valPtr(wa)] ==\n            lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :resource_error)), 2)\n"),
    dict(id="LR5-E5 resourceException answers the word of an unbound resource instead of 0 (the `DU_CELL` test inverted) (KILL EX: `res(error(resource_error(stack), c)) == stack` gives 0 instead)", file=PW, targets=[EX, TT],
         old="            return kb == DU_CELL ? word(0) : wb     # return *p\n",
         new="            return kb != DU_CELL ? word(0) : wb     # return *p\n"),
    dict(id="LR5-E6 resourceException answers 0 for a found resource (KILL EX: `== stack` for both stack rows; the compound resource `got != 0`)", file=PW, targets=[EX, TT],
         old="            return kb == DU_CELL ? word(0) : wb     # return *p\n",
         new="            return word(0)                          # return *p\n"),
    dict(id="LR5-E7 resourceException reads the ball's SECOND argument for the resource_error/1 (KILL EX: `error(resource_error(stack), c)`: `c` is no compound, 0 not `stack`)", file=PW, targets=[EX, TT],
         old="        ka, wa, _ = _deref_loc(ld, valPtr(w) + 1)   # p = argTermP(*p, 0); deRef(p)\n",
         new="        ka, wa, _ = _deref_loc(ld, valPtr(w) + 2)   # p = argTermP(*p, 0); deRef(p)\n"),
    # ── dbg_except_discard_frame (the not-watched arm of AT) ──
    dict(id="LR5-D1 dbg_except_discard_frame (not watched) does not discard the choice points (KILL AT: `ld.BFR != ch`)", file=PW, targets=[AT, TT],
         old="        dbg_discardChoicesAfter(ld, ld.environment_frame, FINISH_EXTERNAL_EXCEPT_UNDO)\n        discardFrame(ld, ld.environment_frame)\n    end\n",
         new="        discardFrame(ld, ld.environment_frame)\n    end\n"),
    dict(id="LR5-D2 dbg_except_discard_frame (not watched) does not discard the frame (KILL AT: `ld.frames[fr].fctx == 0`)", file=PW, targets=[AT, TT],
         old="        dbg_discardChoicesAfter(ld, ld.environment_frame, FINISH_EXTERNAL_EXCEPT_UNDO)\n        discardFrame(ld, ld.environment_frame)\n    end\n",
         new="        dbg_discardChoicesAfter(ld, ld.environment_frame, FINISH_EXTERNAL_EXCEPT_UNDO)\n    end\n"),
]

# TARGETS (D-0238; mutate_ci.py plan refuses a mutant target outside the list's TARGETS): the baseline runs the files the list
# names above and every file a mutant's own `targets` names. Every mutant here has its own `targets`, so this widens the baseline only.
TARGETS = list(dict.fromkeys(list(globals().get("TARGETS", [])) + [t for m in MUTANTS for t in m.get("targets", [])]))
