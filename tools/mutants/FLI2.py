# ORIGINAL: FLI2's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/FLI2.py - the mutation battery of FLI2: the gate of the API checks of pl-fli.h (validateAPI, valid_term_t,
# valid_user_term_t, valid_atom_t, valid_functor_t, valid_dict_key) and pl-fli.c's _PL_yield_address and input_on_stream
# (src/pl-fli.jl). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. KILL names
# the testsets of test/core_lang/test_fli2_swipl.jl EXPECTED to fail (by the first words of the testset): nothing was compiled
# or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file (tools: mutchk.py).
# TARGETS (audit D-0238): the valid_* gate functions, PL_yield_address and the poll functions have no caller but this test file
# (the kernel's own ports call the LD forms, which make no check); the check_* functions the gate calls are NEXT10's, and no
# mutant here edits them, so test_fli_next10_swipl.jl is not a target. No mutant waits on poll(2): the timeout stays 0.
# Not mutated: the poll timeout (0 -> 1 ms cannot be told apart by a row; -1 would wait for ever on an empty pipe), and
# `!= 0` -> `> 0` (poll(2) answers -1 only on an error no row can make: EINTR, EFAULT, EINVAL; equivalent for the rows).
M = "test/core_lang/test_fli2_swipl.jl"
TARGETS = [M]
T = [M]
F = "src/pl-fli.jl"


def m(i, old, new, file=F, targets=T):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # ── validateAPI ──
    m("FLI2-gate-wrong-bit (KILL validateAPI)",
      "validateAPI(ld::PL_local_data)::Bool = truePrologFlag(ld, PLFLAG_VALIDATE_API)",
      "validateAPI(ld::PL_local_data)::Bool = truePrologFlag(ld, PLFLAG_ISO)"),
    m("FLI2-gate-negated (KILL validateAPI)",
      "validateAPI(ld::PL_local_data)::Bool = truePrologFlag(ld, PLFLAG_VALIDATE_API)",
      "validateAPI(ld::PL_local_data)::Bool = !truePrologFlag(ld, PLFLAG_VALIDATE_API)"),
    m("FLI2-gate-always-on (KILL validateAPI, valid_*)",
      "validateAPI(ld::PL_local_data)::Bool = truePrologFlag(ld, PLFLAG_VALIDATE_API)",
      "validateAPI(ld::PL_local_data)::Bool = true"),
    m("FLI2-gate-always-off (KILL validateAPI, valid_*)",
      "validateAPI(ld::PL_local_data)::Bool = truePrologFlag(ld, PLFLAG_VALIDATE_API)",
      "validateAPI(ld::PL_local_data)::Bool = false"),
    # ── valid_term_t ──
    m("FLI2-term-ungated (KILL valid_term_t)",
      "    validateAPI(ld) && check_term_t(ld, t)              # do",
      "    check_term_t(ld, t)              # do"),
    m("FLI2-term-negated (KILL valid_term_t)",
      "    validateAPI(ld) && check_term_t(ld, t)              # do",
      "    !validateAPI(ld) && check_term_t(ld, t)              # do"),
    m("FLI2-term-checks-user (KILL valid_term_t)",
      "    validateAPI(ld) && check_term_t(ld, t)              # do",
      "    validateAPI(ld) && check_user_term_t(ld, t)              # do"),
    m("FLI2-term-no-check (KILL valid_term_t)",
      "    validateAPI(ld) && check_term_t(ld, t)              # do",
      "    validateAPI(ld) && nothing              # do"),
    # ── valid_user_term_t ──
    m("FLI2-user-ungated (KILL valid_user_term_t)",
      "    validateAPI(ld) && check_user_term_t(ld, t)         # if",
      "    check_user_term_t(ld, t)         # if"),
    m("FLI2-user-negated (KILL valid_user_term_t)",
      "    validateAPI(ld) && check_user_term_t(ld, t)         # if",
      "    !validateAPI(ld) && check_user_term_t(ld, t)         # if"),
    m("FLI2-user-checks-plain (KILL valid_term_t / valid_user_term_t)",
      "    validateAPI(ld) && check_user_term_t(ld, t)         # if",
      "    validateAPI(ld) && check_term_t(ld, t)         # if"),
    # ── valid_atom_t ──
    m("FLI2-atom-ungated (KILL valid_atom_t)",
      "    validateAPI(ld) && check_atom_t(ld, a)              # if",
      "    check_atom_t(ld, a)              # if"),
    m("FLI2-atom-negated (KILL valid_atom_t)",
      "    validateAPI(ld) && check_atom_t(ld, a)              # if",
      "    !validateAPI(ld) && check_atom_t(ld, a)              # if"),
    m("FLI2-atom-checks-functor (KILL valid_atom_t)",
      "    validateAPI(ld) && check_atom_t(ld, a)              # if",
      "    validateAPI(ld) && check_functor_t(ld, a)              # if"),
    m("FLI2-atom-checks-dict-key (KILL valid_atom_t)",
      "    validateAPI(ld) && check_atom_t(ld, a)              # if",
      "    validateAPI(ld) && check_dict_key(ld, a)              # if"),
    # ── valid_functor_t ──
    m("FLI2-functor-ungated (KILL valid_functor_t)",
      "    validateAPI(ld) && check_functor_t(ld, f)           # if",
      "    check_functor_t(ld, f)           # if"),
    m("FLI2-functor-negated (KILL valid_functor_t)",
      "    validateAPI(ld) && check_functor_t(ld, f)           # if",
      "    !validateAPI(ld) && check_functor_t(ld, f)           # if"),
    m("FLI2-functor-checks-atom (KILL valid_functor_t)",
      "    validateAPI(ld) && check_functor_t(ld, f)           # if",
      "    validateAPI(ld) && check_atom_t(ld, f)           # if"),
    # ── valid_dict_key ──
    m("FLI2-dict-key-ungated (KILL valid_dict_key)",
      "    validateAPI(ld) && check_dict_key(ld, a)            # if",
      "    check_dict_key(ld, a)            # if"),
    m("FLI2-dict-key-negated (KILL valid_dict_key)",
      "    validateAPI(ld) && check_dict_key(ld, a)            # if",
      "    !validateAPI(ld) && check_dict_key(ld, a)            # if"),
    m("FLI2-dict-key-checks-atom (KILL valid_dict_key)",
      "    validateAPI(ld) && check_dict_key(ld, a)            # if",
      "    validateAPI(ld) && check_atom_t(ld, a)            # if"),
    # ── PL_yield_address ──
    m("FLI2-yield-redo-tag (KILL _PL_yield_address)",
      "    return (UInt(i) << FRG_REDO_BITS) | YIELD_PTR       # ForeignYieldPtr",
      "    return (UInt(i) << FRG_REDO_BITS) | REDO_PTR       # ForeignYieldPtr"),
    m("FLI2-yield-int-tag (KILL _PL_yield_address)",
      "    return (UInt(i) << FRG_REDO_BITS) | YIELD_PTR       # ForeignYieldPtr",
      "    return (UInt(i) << FRG_REDO_BITS) | REDO_INT       # ForeignYieldPtr"),
    m("FLI2-yield-no-shift (KILL _PL_yield_address)",
      "    return (UInt(i) << FRG_REDO_BITS) | YIELD_PTR       # ForeignYieldPtr",
      "    return UInt(i) | YIELD_PTR       # ForeignYieldPtr"),
    m("FLI2-yield-state-zero-ok (KILL _PL_yield_address)",
      '    @assert i >= 1 "PL_yield_address: no state"',
      '    @assert i >= 0 "PL_yield_address: no state"'),
    m("FLI2-yield-no-assert (KILL _PL_yield_address)",
      '    @assert i >= 1 "PL_yield_address: no state"\n',
      '    @assert true "PL_yield_address: no state"\n'),
    # ── the poll ──
    m("FLI2-poll-wrong-event (KILL input_on_stream's poll)",
      "const _POLLIN = Cshort(0x0001)", "const _POLLIN = Cshort(0x0002)"),
    m("FLI2-poll-no-event (KILL input_on_stream's poll)",
      "_PollFd(fd % Cint, _POLLIN, Cshort(0))", "_PollFd(fd % Cint, Cshort(0), Cshort(0))"),
    m("FLI2-poll-equal-zero (KILL input_on_stream's poll)",
      "(Ref{_PollFd}, Culong, Cint), fds, 1, 0) != 0", "(Ref{_PollFd}, Culong, Cint), fds, 1, 0) == 0"),
    m("FLI2-poll-no-fds (KILL input_on_stream's poll)",
      "(Ref{_PollFd}, Culong, Cint), fds, 1, 0) != 0", "(Ref{_PollFd}, Culong, Cint), fds, 0, 0) != 0"),
    m("FLI2-poll-fd-zero (KILL input_on_stream's poll)",
      "_PollFd(fd % Cint, _POLLIN, Cshort(0))", "_PollFd(Cint(0), _POLLIN, Cshort(0))"),
    # ── input_on_stream ──
    m("FLI2-input-fd-zero (KILL input_on_stream)",
      "    fd = _std_fileno(ld, in)                            # int fd = Sfileno(in)",
      "    fd = 0                            # int fd = Sfileno(in)"),
    m("FLI2-input-always-true (KILL input_on_stream)",
      "    return _poll_input_ready(fd)\n", "    return true\n"),
    m("FLI2-input-negated (KILL input_on_stream)",
      "    return _poll_input_ready(fd)\n", "    return !_poll_input_ready(fd)\n"),
]
