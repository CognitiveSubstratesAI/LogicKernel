# ORIGINAL: G1-E's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/G1E.py - the mutation battery of the spares' room and the limit's sizes (pl-alloc.c enableSpareStack, pl-setup.c
# trim_stack and set_stack_limit, pl-incl.h roomStack, pl-alloc.c allocGlobalNoShift, pl-fli.c has_emergency_space, pl-dict.c's
# overflow test at 18168e62: src/pl-alloc.jl `enableSpareStack_global!`/`_trail!`/`allocGlobalNoShift`, src/pl-setup.jl
# `trim_stack_global!`/`_trail!`/`_stacks_size`/`set_stack_limit!`, src/pl-prims.jl `_room_stack`, src/pl-fli.jl
# `has_emergency_space_global`, src/pl-dict.jl `_dict_overflow`). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur
# EXACTLY once), `new`, `targets`. Nothing was compiled or run when this list was written (edit-only step): no row names the test
# it is expected to fail; the verdicts are the battery's. Every `old` was counted to occur exactly once in its file (mutchk).
# TARGETS (audit D-0238): the new file first, then G1-D's whole list (`G1D4_TARGETS`: every file that grows, trims, measures
# or overflows a stack, the callers' files besides), then the files that read the spares' release or the limit's refusal:
# the continuation boot, the LB7 rows, the resource errors, the flag setter and the tabling state, and the R2 status table.
import os
import runpy

_G1D = runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "G1D.py"))
G1E_OWN = ["test/core_lang/test_g1e_swipl.jl"]
G1E_MORE = ["test/core_lang/test_cont_boot_swipl.jl", "test/core_lang/test_lb7_swipl.jl",
            "test/core_lang/test_resource_error.jl", "test/core_lang/test_set_flag_swipl.jl",
            "test/core_lang/test_tabling_state_swipl.jl", "test/test_r2_status.jl"]
G1E_TARGETS = G1E_OWN + list(_G1D["G1D4_TARGETS"]) + G1E_MORE
TARGETS = [*G1E_TARGETS, "test/core_lang/test_synchk_fixes.jl"]
# six rows run G1-E's own file alone (w10, w11: the reserve after a trim; o11: the refused limit): with G1E_TARGETS a run was 47 files
A = "src/pl-alloc.jl"
S = "src/pl-setup.jl"
P = "src/pl-prims.jl"
F = "src/pl-fli.jl"
DI = "src/pl-dict.jl"


def m(i, file, old, new, targets=G1E_TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


_EG = "(_globalMax(ld) - ld.gTop < ld.global_def_spare || always)"
_ET = "(_trailMax(ld) - length(ld.trail) < ld.trail_def_spare || always)"
_TG = "        room = _globalMax(ld) - ld.gTop                     # roomStackP(s)\n"
_TT = "        room = _trailMax(ld) - length(ld.trail)             # roomStackP(s)\n"
_CAP = "        if room < reduce\n"

MUTANTS = [
    # enableSpareStack
    m("G1E-enable-global-limit-room (back to the limit's room)", A, _EG,
      "(ld.stacks_limit - _stacks_in_use(ld, 0) < ld.global_def_spare || always)"),
    m("G1E-enable-global-always-ignored", A, _EG,
      "(_globalMax(ld) - ld.gTop < ld.global_def_spare)"),
    m("G1E-enable-global-le (`<` as `<=`)", A, _EG,
      "(_globalMax(ld) - ld.gTop <= ld.global_def_spare || always)"),
    m("G1E-enable-trail-limit-room", A, _ET,
      "(ld.stacks_limit - _stacks_in_use(ld, 0) < ld.trail_def_spare || always)"),
    m("G1E-enable-trail-always-ignored", A, _ET,
      "(_trailMax(ld) - length(ld.trail) < ld.trail_def_spare)"),
    # trim_stack
    m("G1E-trim-global-limit-room", S, _TG,
      "        room = ld.stacks_limit - _stacks_in_use(ld, 0)      # roomStackP(s)\n", G1E_OWN),
    m("G1E-trim-global-no-cap", S, _TG + _CAP, _TG + "        if false && room < reduce\n", G1E_OWN),
    m("G1E-trim-global-room-gt-0 (no room reserves the whole spare, 10.1.20's test)", S, _TG + _CAP,
      _TG + "        if room > 0 && room < reduce\n", ["test/core_lang/test_synchk_fixes.jl"]),
    m("G1E-trim-trail-limit-room", S, _TT,
      "        room = ld.stacks_limit - _stacks_in_use(ld, 0)      # roomStackP(s)\n", G1E_OWN),
    m("G1E-trim-trail-no-cap", S, _TT + _CAP, _TT + "        if false && room < reduce\n", G1E_OWN),
    # roomStack
    m("G1E-room-stack-limit (back to 8*stacks_limit - used)", P,
      "    return max(0, _size_stack(ld, which) - _used_stack(ld, which))   # max - top\n",
      "    return max(0, 8 * ld.stacks_limit - _used_stack(ld, which))   # max - top\n"),
    m("G1E-room-stack-no-clamp", P,
      "    return max(0, _size_stack(ld, which) - _used_stack(ld, which))   # max - top\n",
      "    return _size_stack(ld, which) - _used_stack(ld, which)   # max - top\n"),
    # set_stack_limit
    m("G1E-set-limit-first-test-in-use", S,
      "    if limit < _stack_limit_bytes(ld) && limit < _stacks_size(ld)\n",
      "    if limit < _stack_limit_bytes(ld) && limit < 8 * _stacks_in_use(ld, 0)\n", G1E_OWN),
    m("G1E-set-limit-second-test-in-use", S,
      "        if limit < _stacks_size(ld)\n",
      "        if limit < 8 * _stacks_in_use(ld, 0)\n", G1E_OWN),
    m("G1E-stacks-size-no-trail", S,
      "    return _size_stack(ld, :local) + _size_stack(ld, :global) + _size_stack(ld, :trail)\n",
      "    return _size_stack(ld, :local) + _size_stack(ld, :global)\n"),
    # allocGlobalNoShift
    m("G1E-noshift-via-ensure (grows instead of refusing)", A,
      "    ld.gTop + n <= _globalMax(ld) || return 0       # if ( gTop+n > gMax ) return NULL;\n",
      "    ensureGlobalSpace(ld, n) || return 0       # if ( gTop+n > gMax ) return NULL;\n"),
    m("G1E-noshift-exception-arm (releases the spare)", A,
      "    ld.gTop + n <= _globalMax(ld) || return 0       # if ( gTop+n > gMax ) return NULL;\n",
      "    ld.gTop + n <= _globalMax(ld) ||\n"
      "        (ld.exception_processing && enableSpareStack_global!(ld, true) &&\n"
      "         ld.gTop + n <= _globalMax(ld)) || return 0       # if ( gTop+n > gMax ) return NULL;\n"),
    # has_emergency_space
    m("G1E-emergency-spare-kept (no `global_spare -= lacking`)", F,
      "        ld.global_spare -= lacking                  # s->max += lacking; s->spare -= lacking\n",
      "        nothing                  # s->max += lacking; s->spare -= lacking\n"),
    m("G1E-emergency-le (`lacking < spare` as `<=`)", F,
      "    if lacking < ld.global_spare\n", "    if lacking <= ld.global_spare\n"),
    # the dict overflow
    m("G1E-dict-overflow-no-gc-force", DI,
      "    return ld.gc_force || !fits                     # gTop+n > gMax\n",
      "    return !fits                     # gTop+n > gMax\n"),
]
