# ORIGINAL: S13XROWS3's mutant list — no swipl-devel counterpart.
# tools/mutants/S13XROWS3.py — xpce's repairs found by the rows of test_s13xrows_*_swipl: storeSlotObject (save.c) reads a slot only where
# the variable is saved; an alien slot (a chain's head) is no object; a division by zero in a method is the signal
# error C's SIGFPE gives (invoke_trapping_fpe); a raise closes its foreign frame; an error's id may be any object; a colour
# may have no name.
# test_interface.jl has a part of each that needs neither the reference nor SDL3 (the mutation runner has no SDL3: the rows are skipped)
TARGETS = ["packages/xpce/test/test_s13xrows3.jl", "packages/xpce/test/test_interface.jl"]
MUTANTS = [
    {
        "id": "XROWS3-ALIEN-SLOT",
        "file": "packages/xpce/src/ker/save.jl",
        "old": "    i = valInt(var.offset)\n\n    # C reads `val` before the flags;",
        "new": "    i = valInt(var.offset)\n    inst.slots[i + 1]::PceAny\n\n    # C reads `val` before the flags;",
    },
    {
        "id": "XROWS3-SIGFPE",
        "file": "packages/xpce/swipl/interface.jl",
        "old": "        e isa DivideError || rethrow()\n",
        "new": "        rethrow()\n",
    },
    {
        "id": "XROWS3-RAISE-FRAME",
        "file": "packages/xpce/swipl/interface.jl",
        "old": "    PL_raise_exception(ld, et)\n\n    @label error\n",
        "new": "    PL_raise_exception(ld, et)\n    return false\n\n    @label error\n",
    },
    {
        "id": "XROWS3-ERROR-ID",
        "file": "packages/xpce/src/ker/error.jl",
        "old": "@pce function _errorPce(obj::PceAny, id::PceAny, args::Tuple)",
        "new": "@pce function _errorPce(obj::PceAny, id::Name, args::Tuple)",
    },
    {
        "id": "XROWS3-COLOUR-NO-NAME",
        "file": "packages/xpce/src/sdl/sdlcolour.jl",
        "old": "    isName(name) || return nothing\n",
        "new": "",
    },
]
