# ORIGINAL: S13GCRAISE's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13GCRAISE.py - a `release` or GC hook that raises keeps its atom and the collection goes on. NOT RUN (edit-only).
TARGETS = [
    "test/core_lang/test_s13gcraise_wb.jl",
    "test/core_lang/test_s13g1a_wb.jl",
    "test/core_lang/test_s13t3a_wb.jl",
    "test/core_lang/test_s13t2a_wb.jl",
    "test/core_lang/test_atom2_swipl.jl",
]
A = "src/pl-atom.jl"


def m(i, old, new, file=A):
    return dict(id=i, file=file, targets=TARGETS, old=old, new=new)


CATCH = "        return hook(a.atom)\n    catch e\n        e isa ProcessEnded && rethrow()                     # the process upstream never returns from\n        return false\n"
ASK = "        if !_ask_agc_hook(a, {})\n            @atomicreplace a.references ATOM_PRE_DESTROY_REFERENCE => ref\n            return false\n"

MUTANTS = [
    m("S13GCRAISE-M1 a hook that raises ends the sweep (KILL both rows)",
      CATCH, "        return hook(a.atom)\n    catch\n        rethrow()\n"),
    m("S13GCRAISE-M2 a hook that raises lets its atom go (KILL the atom is kept)",
      CATCH, "        return hook(a.atom)\n    catch\n        return true\n"),
    m("S13GCRAISE-M3 the release that says no leaves the atom in pre-destroy (KILL the references word)",
      ASK.format("release"), "        if !_ask_agc_hook(a, release)\n            return false\n"),
    m("S13GCRAISE-M4 the GC hook that says no leaves the atom in pre-destroy (KILL the references word)",
      ASK.format("gc_hook").replace("return false\n", "return false                                # foreign"),
      "        if !_ask_agc_hook(a, gc_hook)\n            return false                                # foreign"),
    m("S13GCRAISE-M5 the holders are not told (KILL told; the generation)",
      "    clear === nothing || clear(invalid)                 # before a slot is free for another atom\n", ""),
]
