# ORIGINAL: MOD4's mutant list — no swipl-devel counterpart.
# tools/mutants/MOD4.py — the mutation battery of MOD4 (meta-predicate qualification: pl-vmi.c S_MQUAL, S_LMQUAL;
# pl-wam.c m_qualify_argument, mustBeCallable, callCleanupHandler's module; pl-supervisor.c chainPredicateSupervisor's
# S_MQUAL/S_LMQUAL prefix; pl-proc.c isTransparentMetamask, meta_declaration; the stand-ins' meta_predicate masks,
# `_boot_meta!` after boot/init.pl, boot/bags.pl, boot/attvar.pl, library/when.pl), run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as MOD2.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional
# `equivalent` and `targets`. Killed by test/core_lang/test_meta_predicate_swipl.jl (rows named in each id's KILL).
# TARGETS: S_MQUAL runs in front of every transparent meta-predicate, so about 40 test files call the mutated code; with the
# precompile workload off their baseline passes the job's limit (run 53022939483: cancelled at 100 min, no row got a verdict).
# The rows' targets are therefore the files that kill them (the mutant jobs of that run): test_meta_predicate_swipl.jl,
# test_boot_child.jl (a child boot) and the allocation pin of test_zero_exports.jl; C1, declared equivalent, runs the
# cleanup family's file as well.
# The `old` strings are written in the repo's formatted style BEFORE `tools/warm.sh fmt` ran (the coding agent had no
# daemon): RE-FIT any that fmt rewraps (mutate_drive.py refuses a string that does not occur exactly once).
# NOT LISTED (each with its reason):
#   * m_qualify_argument's depth check deleted (`depth == 0 && !is_acyclic_cells`): the walk over a cyclic `a:a:...`
#     chain never ends (src/pl-wam.jl:1054-1071, the loop's only exit on a cycle) — a HANG, not a verdict; Q5 below
#     mutates the error the check raises instead.
TS_MP = ["test/core_lang/test_meta_predicate_swipl.jl"]
# a fault that ends the boot is a failing test only in a child process (S13R1110R; the run log shows the boot end)
BOOT = ["test/core_lang/test_boot_child.jl"]
ZPIN = ["test/core_lang/test_zero_exports.jl"]
TS_CL = TS_MP + ["test/core_lang/test_cleanup_swipl.jl"]
TARGETS = BOOT + TS_CL + ZPIN                               # the baseline's targets (mutate_ci.py plan reads TARGETS)
W = "src/pl-wam.jl"
S = "src/pl-supervisor.jl"
P = "src/pl-proc.jl"
E = "src/pl-ext.jl"
# The cleanup goal at I_CALLCLEANUP is always `Module:Goal` with an atom Module and a callable Goal: every cleanup frame
# is made by I_CALLCLEANUP (src/pl-wam.jl:3622), which first passes the LAST argument through mustBeCallable
# (src/pl-wam.jl:3614); that argument is declared `0` in every member of the cleanup family (src/pl-ext.jl:267-268), so
# S_MQUAL/S_LMQUAL (src/pl-supervisor.jl:232-239) have made it `Context:Goal` (src/pl-wam.jl:1047-1051) or kept an
# existing `M:G` (src/pl-wam.jl:1052-1072) before the clause body runs. A user clause that runs `'$call_cleanup'`
# itself (no meta declaration) is the one other way in: there mustBeCallable rejects the unqualified cleanup goal
# before any cleanup frame exists (row a25, swipl's answer type_error(callable, true)), so the handler still only
# ever sees `Module:Goal` — C1 stays equivalent, C2 is killed by a25.
_CLEANUP_QUALIFIED = ("every cleanup frame passed mustBeCallable first (src/pl-wam.jl:3614, :3622), so the cleanup "
                      "goal the handler calls is always `Module:Goal` with an atom Module (src/pl-wam.jl:1098-1118)")
MUTANTS = [
    # ── pl-wam.c m_qualify_argument ──
    dict(id="MOD4-Q1 m_qualify_argument builds Context:Arg but does not store it: an unqualified argument stays bare (KILL a01-a06, a11, a17, a22)", file=W, targets=BOOT + TS_MP,
         old="        ld.slots[i] = consPtr(p2, TAG_COMPOUND | STG_GLOBAL)    # *k = consPtr(p2, STG_GLOBAL|TAG_COMPOUND)\n",
         new="        nothing\n"),
    dict(id="MOD4-Q2 m_qualify_argument qualifies with user, not the frame's context module (KILL a01-a06: m2)", file=W, targets=BOOT + TS_MP,
         old="        ld.gstack[p2 + 1] = _atom_word!(ld, gd.modules[contextModule(gd, ld, fr)].atom)  # p2[1] = contextModule(fr)->name\n",
         new="        ld.gstack[p2 + 1] = _atom_word!(ld, gd.modules[MODULE_user(gd).index].atom)\n"),
    dict(id="MOD4-Q3 m_qualify_argument never walks an a:b:g chain: the outer qualifier is kept (KILL a13, a14, a16)", file=W, targets=TS_MP,
         old="                w = aw                              # p = ap\n",
         new="                break\n"),
    dict(id="MOD4-Q4 m_qualify_argument walks past a non-atom qualifier: V:m1:x becomes m1:x (KILL a15)", file=W, targets=TS_MP,
         old="                (mk == DU_WORD && isAtomW(mw)) || break     # if (! isAtom(*a1)) break\n",
         new="                nothing\n"),
    dict(id="MOD4-Q5 a cyclic qualifier chain raises type_error(callable, _), not acyclic_term (KILL a19)", file=W, targets=TS_MP,
         old="                    PL_error(ld, ERR_TYPE, mk_sym(T, :acyclic_term), t)\n",
         new="                    PL_error(ld, ERR_TYPE, mk_sym(T, :callable), t)\n"),
    # ── pl-vmi.c S_MQUAL, S_LMQUAL ──
    dict(id="MOD4-Q6 S_MQUAL ignores m_qualify_argument's failure: a cyclic chain in a non-last meta argument does not throw there (KILL a24)", file=W, targets=TS_MP,
         old="    mq_rc || @goto b_throw                          # if ( !rc ) THROW_EXCEPTION\n",
         new="    nothing\n"),
    dict(id="MOD4-Q7 S_LMQUAL ignores m_qualify_argument's failure (KILL a19)", file=W, targets=TS_MP,
         old="    lmq_rc || @goto b_throw                         # if ( !rc ) THROW_EXCEPTION\n",
         new="    nothing\n"),
    dict(id="MOD4-Q8 S_LMQUAL does not reset the frame's context to its predicate's module (KILL a10, b01, b02)", file=W, targets=BOOT + TS_MP,
         old="    setContextModule!(ld.frames[FR], (ld.frames[FR].predicate::Definition{T}).module_)  # setContextModule(FR, FR->predicate->module)\n",
         new="    nothing\n"),
    # ── pl-supervisor.c chainPredicateSupervisor ──
    dict(id="MOD4-S1 chainPredicateSupervisor qualifies every argument of a transparent meta-predicate, `?`/`+`/`-` too (KILL a01, a10, catch/3's catcher)", file=S, targets=TS_MP,
         old="                if MA_NEEDS_TRANSPARENT(ma)\n                    loffset = length(codes)",
         new="                if true\n                    loffset = length(codes)"),
    dict(id="MOD4-S2 chainPredicateSupervisor never emits S_LMQUAL: no context reset after the last qualification (KILL a10, b01, b02)", file=S, targets=BOOT + TS_MP,
         old="                codes[loffset + 1] = S_LMQUAL       # baseBuffer(&buf, code)[loffset] = encode(S_LMQUAL)\n",
         new="                nothing\n"),
    # ── pl-proc.c isTransparentMetamask, meta_declaration (reached only through meta_predicate/1, mode/1) ──
    dict(id="MOD4-T1 isTransparentMetamask never answers true: a declared meta-predicate is not transparent (KILL a01-a06, white-box P_TRANSPARENT)", file=P, targets=BOOT + TS_MP,
         old="        if MA_NEEDS_TRANSPARENT(ma)\n            transparent = true\n",
         new="        if MA_NEEDS_TRANSPARENT(ma)\n            transparent = false\n"),
    dict(id="MOD4-M1 meta_declaration accepts 10 as a meta-argument specifier (KILL e01)", file=P, targets=TS_MP,
         old='            e > 9 && return PL_domain_error(ld, "meta_argument_specifier", arg)\n',
         new='            e > 10 && return PL_domain_error(ld, "meta_argument_specifier", arg)\n'),
    dict(id="MOD4-M2 meta_declaration reads `:` as `?`: the argument is not qualified (KILL a06, a20-a23)", file=P, targets=BOOT + TS_MP,
         old="            elseif mk == sym_key(mk_sym(T, :(:)))\n                MA_META\n",
         new="            elseif mk == sym_key(mk_sym(T, :(:)))\n                MA_ANY\n"),
    dict(id="MOD4-M3 mode/1 accepts the meta-only specifiers (KILL e08: domain_error(mode, :))", file=P, targets=TS_MP,
         old='            elseif !ismeta\n                return PL_domain_error(ld, "mode", arg)\n',
         new='            elseif false\n                return PL_domain_error(ld, "mode", arg)\n'),
    dict(id="MOD4-M4 meta_predicate/1 on a compound specifier raises type_error(mode, _) (KILL e03)", file=P, targets=TS_MP,
         old='            return PL_type_error(ld, "meta_argument_specifier", arg)\n',
         new='            return PL_type_error(ld, "mode", arg)\n'),
    # ── the stand-ins' masks (pl-ext.jl _boot_meta!) ──
    # MOD4-B1 removed with the code it mutated (6dbe7952); ledger: evidence/MUTREFIT/deleted_mutants.tsv
    # MOD4-B2 removed with the code it mutated (6dbe7952); ledger: evidence/MUTREFIT/deleted_mutants.tsv
    # ── pl-wam.c callCleanupHandler, mustBeCallable ──
    dict(id="MOD4-C1 callCleanupHandler calls the cleanup goal in user, not the frame's context", file=W, targets=TS_CL,
         old="                rval = call_term(gd, ld, contextModule(gd, ld, fr), clean)  # call_term(contextModule(fr), clean)\n",
         new="                rval = call_term(gd, ld, MODULE_user(gd).index, clean)\n",
         equivalent=_CLEANUP_QUALIFIED + "; call_term's module is the default of an unqualified goal only, a `Module:Goal` "
                    "runs in Module"),
    dict(id="MOD4-C2 mustBeCallable accepts a goal that is not `_:_` (MOD2's interim acceptance back) (KILL a25)", file=W, targets=TS_MP,
         old=('    _is_colon2_word(ld, k, w) ||                            # !hasFunctor(*p, FUNCTOR_colon2)\n'
              '        return PL_error(ld, ERR_TYPE, mk_sym(T, :callable), call)\n'),
         new="    _is_colon2_word(ld, k, w) || return true\n"),
    # ── FUNCTOR_colon2, the constant (pl-data.h hasFunctor; pl-wam.c:1809 p2[0] = FUNCTOR_colon2) ──
    # Behaviour-neutral (the looked-up word IS the constant: builtin functors are registered in index order,
    # src/pl-funct.jl registerBuiltinFunctors); killed by the allocation pin of test_zero_exports.jl (a Term box per
    # call on the reference type), which therefore runs first.
    dict(id="MOD4-K1 _is_colon2_word looks the `:/2` functor up per call (a boxed `:` symbol) (KILL zero_exports pin)", file="src/pl-fli.jl", targets=ZPIN,
         old="    return ld.gstack[valPtr(w)] == FUNCTOR_colon2           # valueTerm(w)->definition == FUNCTOR_colon2\n",
         new="    return ld.gstack[valPtr(w)] == lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :(:))), 2)\n"),
    dict(id="MOD4-K2 m_qualify_argument looks the `:/2` functor up per call (a boxed `:` symbol) (KILL zero_exports pin)", file=W, targets=ZPIN,
         old="        p2 = _alloc_compound!(ld, FUNCTOR_colon2, 2)    # p2 = gTop; gTop += 3; p2[0] = FUNCTOR_colon2\n",
         new="        p2 = _alloc_compound!(ld, lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :(:))), 2), 2)\n"),
]
