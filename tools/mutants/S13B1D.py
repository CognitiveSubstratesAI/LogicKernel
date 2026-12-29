#!/usr/bin/env python3
# tools/mutants/S13B1D.py - the atom collector asks the release of the atom's own type (pl-atom.c invalidateAtom). NOT RUN (edit-only).
W = "test/core_lang/test_s13b1d_wb.jl"
A = "test/core_lang/test_s13b1a_wb.jl"
C = "test/core_lang/test_s13b1c_wb.jl"
G = "test/core_lang/test_s13g1a_wb.jl"
TARGETS = [W, A, C, G]
F = "src/pl-fli.jl"
T = "packages/clib/time.jl"
M = "packages/clib/memfile.jl"
TM = [W, "test/library/test_s13cmemf_swipl.jl"]
TT = [W, "test/library/test_s13ctime_swipl.jl"]


def m(i, file, old, new, targets=TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('B1D-M1 the release is not called (KILL the release of a host type is called once)', F,
      '        return Base.invokelatest(release, ld, w)::Bool          # (*a->type->release)(a->atom)\n', '        return true\n'),
    m('B1D-M2 the answer of the release is dropped (KILL a release that answers false keeps the atom)', F,
      '        return Base.invokelatest(release, ld, w)::Bool          # (*a->type->release)(a->atom)\n',
      '        Base.invokelatest(release, ld, w)\n        return true\n'),
    m('B1D-M3 a released blob is released again (KILL goes without a second release)', F,
      '        blob_name_is_null(type, a.length, a.name) && return true    # a->name && ...\n', ''),
    m('B1D-M4 the hook is not asked (KILL the hook is asked for a type without a release only)', F,
      '    return _agc_may_free(atoms, w)                              # else if', '    return true                              # else if'),
    # the alarm (clib time.c)
    m('B1D-A1 a removed alarm keeps its reference (KILL an alarm holds its blob until it is removed)', T,
      '    symbol == 0 || PL_unregister_atom(ld.atoms, symbol, ld)\n', '', TT),
    m('B1D-A2 an alarm takes no reference (KILL an alarm holds its blob until it is removed)', T,
      '    PL_register_atom(ld, symbol)                        # PL_register_atom(ev->symbol)\n', '', TT),
    # the memory file (clib memfile.c)
    m('B1D-F1 the release does not destroy the file (KILL a memory file nothing holds is destroyed)', M,
      '    destroy_memory_file(mf::clib_memfile)\n', '', TM),
    m('B1D-F2 an open stream takes no reference (KILL its open stream holds it)', M,
      '        PL_register_atom(ld.atoms, m.symbol)\n', '', TM),
    m('B1D-F3 a closed stream keeps its reference (KILL its open stream holds it)', M,
      '    counted && atoms !== nothing && PL_unregister_atom(atoms, m.symbol)\n', '    \n', TM),
]

# Every file a mutant above names is run by the baseline (the target rule of tools/mutate_ci.py).
TARGETS = TARGETS + [
    "test/library/test_s13ctime_swipl.jl",
    "test/library/test_s13cmemf_swipl.jl",
]
