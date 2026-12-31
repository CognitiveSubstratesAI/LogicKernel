# ORIGINAL: S13LOADMSG's fault rows: a preload of library(apply_macros) put back.
"""Fault rows of S13LOADMSG: no library is loaded on the kernel's own account when autoload is switched off."""

SRC = "src/os/pl-prologflag.jl"
TESTS = ["test/library/test_s13loadmsg_swipl.jl"]
TARGETS = TESTS

PRELOAD = '''    _preload_av = PL_new_term_refs(ld, 2)
    _preload_name = PL_new_term_ref(ld)
    PL_put_atom(ld, _preload_name, mk_sym(T, :apply_macros))
    PL_cons_functor_v(ld, _preload_av, PL_new_functor(ld, mk_sym(T, :library), 1), _preload_name) &&
        PL_put_nil(ld, _preload_av + 1) &&
        PL_call_predicate(
            gd, ld, MODULE_system(gd), PL_Q_NODEBUG | PL_Q_CATCH_EXCEPTION,
            lookupProcedure(mk_sym(T, :use_module), 2, MODULE_system(gd)), _preload_av
        )
    pred = lookupProcedure(
        mk_sym(T, :set_autoload), 1, lookupModule(gd, mk_sym(T, Symbol("\\$autoload")))
    )
'''

OLD = '''    pred = lookupProcedure(
        mk_sym(T, :set_autoload), 1, lookupModule(gd, mk_sym(T, Symbol("\\$autoload")))
    )
'''

MUTANTS = [
    {
        "id": "S13LOADMSG-1 apply_macros is loaded when autoload is switched off (KILL the macros row)",
        "file": SRC,
        "old": OLD,
        "new": PRELOAD,
        "targets": TESTS,
    },
]
