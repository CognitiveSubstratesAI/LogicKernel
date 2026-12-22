# ORIGINAL: FLI11's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/FLI11.py - the mutation battery of FLI11 (pl-fli.c: PL_context, PL_module_name, PL_new_module, PL_pred, PL_predicate
# of src/pl-fli.jl), run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's
# (as FLI10.py): `id`, `file`, `old` (must occur EXACTLY once), `new`.
# UNTESTED, nothing compiled: verdicts are the battery's. Every `old` was checked to occur exactly once in src/pl-fli.jl at the
# wip/fli7 head (a text count, no Julia). Killed by the testsets of test/core_lang/test_fli11_wb.jl (named in each id's KILL).
# TARGETS (audit D-0238): test_fli11_wb.jl calls every mutated function directly; the five names are new at FLI11 and no other
# source file calls them (a text search of src/ finds them only in comments), so no other test file reaches the mutated code.
# TEST GAPS (no mutant): PL_context's `env != 0` branch (no row runs inside a frame: the rows have no environment frame), the
# context-module default of PL_pred and PL_predicate (the context module is `user` there, so `user` mutants of it are equivalent
# without a frame), the in_foreign_argv/in_query_arguments/check_* debug checks (O_VALIDATE_API: not written, see the handoff).
T = [
    "test/core_lang/test_fli11_wb.jl",
    "test/core_lang/test_fli_api1_cells.jl",
    "test/core_lang/test_module_path.jl",
    "test/core_lang/test_module_swipl.jl",
    "test/core_lang/test_setup_signals.jl",
]
# TARGETS widened (FLI-S06B, D-0238): every test file that names a mutated function after the merge of the FLI lanes.
TARGETS = T                                    # the baseline's (mutate_ci.py plan reads TARGETS)
F = 'src/pl-fli.jl'
MUTANTS = [
    dict(id='FLI11-MN1 PL_module_name: the module user is the name (KILL the m11a name rows)', file=F, targets=T,
         old='PL_module_name(m::module_t{T}) where {T} = m.atom\n', new='PL_module_name(m::module_t{T}) where {T} = mk_sym(T, :user)\n'),
    dict(id='FLI11-NM1 PL_new_module: the module user, whatever the atom (KILL the m11a rows)', file=F, targets=T,
         old='return lookupModule(_query_gd(ld), name)                # lookupModule(name)',
         new='return MODULE_user(_query_gd(ld))                       # lookupModule(name)'),
    dict(id='FLI11-PR2 PL_pred: arity MAXARITY+1 is allowed (KILL the MAXARITY+1 row)', file=F, targets=T,
         old='    if arity < 0 || arity > MAXARITY\n        PL_api_error("invalid arity $arity (out of range)") # PL_api_error("invalid arity %d (out of range)", arity)\n    end\n    m = module_',
         new='    if arity < 0 || arity > MAXARITY + 1\n        PL_api_error("invalid arity $arity (out of range)") # PL_api_error("invalid arity %d (out of range)", arity)\n    end\n    m = module_'),
    dict(id='FLI11-PR3 PL_pred: arity MAXARITY is refused (KILL the MAXARITY row)', file=F, targets=T,
         old='    if arity < 0 || arity > MAXARITY\n        PL_api_error("invalid arity $arity (out of range)") # PL_api_error("invalid arity %d (out of range)", arity)\n    end\n    m = module_',
         new='    if arity < 0 || arity >= MAXARITY\n        PL_api_error("invalid arity $arity (out of range)") # PL_api_error("invalid arity %d (out of range)", arity)\n    end\n    m = module_'),
    dict(id='FLI11-PR4 PL_pred: the arity of the procedure is one more (KILL the arity rows)', file=F, targets=T,
         old='lookupProcedure(name, arity, m)              # lookupProcedure(functor, module)', new='lookupProcedure(name, arity + 1, m)              # lookupProcedure(functor, module)'),
    dict(id='FLI11-PR5 PL_pred: the module is ignored, user is used (KILL the m11c rows)', file=F, targets=T,
         old='m = module_ === nothing ? PL_context(ld) : module_ ', new='m = PL_context(ld) '),
    dict(id='FLI11-PD1 PL_predicate: arity -1 is allowed (KILL the -1 row)', file=F, targets=T,
         old='    if arity < 0 || arity > MAXARITY\n        PL_api_error("invalid arity $arity (out of range)") # PL_api_error("invalid arity %d (out of range)", arity)\n    end\n    isvalid',
         new='    if arity < -1 || arity > MAXARITY\n        PL_api_error("invalid arity $arity (out of range)") # PL_api_error("invalid arity %d (out of range)", arity)\n    end\n    isvalid'),
    dict(id='FLI11-PD2 PL_predicate: arity MAXARITY+1 is allowed (KILL the MAXARITY+1 row)', file=F, targets=T,
         old='    if arity < 0 || arity > MAXARITY\n        PL_api_error("invalid arity $arity (out of range)") # PL_api_error("invalid arity %d (out of range)", arity)\n    end\n    isvalid',
         new='    if arity < 0 || arity > MAXARITY + 1\n        PL_api_error("invalid arity $arity (out of range)") # PL_api_error("invalid arity %d (out of range)", arity)\n    end\n    isvalid'),
    dict(id='FLI11-PD3 PL_predicate: arity MAXARITY is refused (KILL the MAXARITY row)', file=F, targets=T,
         old='    if arity < 0 || arity > MAXARITY\n        PL_api_error("invalid arity $arity (out of range)") # PL_api_error("invalid arity %d (out of range)", arity)\n    end\n    isvalid',
         new='    if arity < 0 || arity >= MAXARITY\n        PL_api_error("invalid arity $arity (out of range)") # PL_api_error("invalid arity %d (out of range)", arity)\n    end\n    isvalid'),
    dict(id='FLI11-PD4 PL_predicate: the functor is not entered in the table (KILL the isCurrentFunctor row)', file=F, targets=T,
         old='f = PL_new_functor_sz(ld, mk_sym(T, Symbol(name)), arity) ', new='f = (mk_sym(T, Symbol(name)), arity) '),
    dict(id='FLI11-PD5 PL_predicate: the module name is ignored (KILL the m11d rows)', file=F, targets=T,
         old='m = PL_new_module(ld, mk_sym(T, Symbol(module_)))   # m = lookupModule(a)', new='m = PL_context(ld)   # m = lookupModule(a)'),
    dict(id='FLI11-PD6 PL_predicate: no module name is the module system (KILL the nothing rows)', file=F, targets=T,
         old='m = PL_context(ld)                                  # m = PL_context()',
         new='m = PL_new_module(ld, mk_sym(T, :system))           # m = PL_context()'),
    dict(id='FLI11-PD7 PL_predicate: a name that is no UTF-8 is accepted (KILL the 0xff name row)', file=F, targets=T,
         old='    isvalid(String, name) || PL_api_error("invalid predicate name $name (invalid UTF-8)")\n', new=''),
    dict(id='FLI11-PD8 PL_predicate: a module name that is no UTF-8 is accepted (KILL the 0xff module row)', file=F, targets=T,
         old="        isvalid(String, module_) ||\n            PL_api_error(\"invalid module name $module_ (invalid UTF-8)\")\n", new=""),
    dict(id='FLI11-PD9 PL_predicate: the arity of the predicate is one more (KILL the arity rows)', file=F, targets=T,
         old='return PL_pred(ld, f, m)  ', new='return PL_pred(ld, lookupFunctorDef(ld.functors, nameFunctor(ld.functors, f), arity + 1), m)  '),
]
# ORIGINAL: FLI11's mutant list - a test tool with no twin in swipl-devel.
