# ORIGINAL: S13UPROWS7's mutant list. Each id names the testset that kills it. NOTHING was run when this list was written.
KY = "test/core_lang/test_s13keys_swipl.jl"
WA = "test/core_lang/test_wam2_swipl.jl"
TARGETS = [KY, WA]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # KY row t_refused: the first exception of a process makes no predicate
    m("HOOK5-made-late", "src/pl-wam.jl",
      "    proc = gd.procedures_exception_hook5                # ",
      "    proc = lookupProcedure(mk_sym(T, :prolog_exception_hook), 5, lookupModule(gd, mk_sym(T, :prolog_x)))    # ", [KY, WA]),
    # KY row t_engine_self: an engine the main thread runs before anything asked for that thread's handle
    m("MAIN-no-handle", "src/pl-setup.jl",
      "    aliasThread!(_bare_local_data(gd), 1, mk_sym(T, :thread), mk_sym(T, :main)) ",
      "    nothing ", [KY]),
]
