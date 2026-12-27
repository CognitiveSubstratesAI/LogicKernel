# ORIGINAL: SMALL1's mutant list — `$check_stacks/1` (src/pl-gc.jl), `globalIndirectFromCode` (src/pl-alloc.jl), `set_system_IO/3` with `sys_io_stream`, `_sys_fileno`, `_is_Soutput`, `_is_Serror`
# and `_set_system_IO` (src/os/pl-file.jl); swipl-devel 18168e629eab.
# tools/mutants/SMALL1.py — the mutation battery of SMALL1, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as SETUP1.py).
# NOTHING here has run on the kernel: each KILL names the testset of test/core_lang/test_small1_swipl.jl EXPECTED to kill the mutant (state: evidence/SMALL1/handoff.md).
# Every `old` was checked (python3 -I text count, mutchk.py) to occur EXACTLY once in its source file, ids unique, new != old, the TARGETS files present with @test.
# TARGETS (audit D-0238): the new names have no caller in src/ or test/ but test_small1_swipl.jl (grep of src/, test/, tools/ for each name: the definitions, the manifest rows,
# this battery and the test file; the table row of `set_system_IO` is read by the boot-image tests only as a count of the table, which no mutant here alters in size except SMALL1-P2).
# None of these can stall: no loop is made unbounded, no wait is added.
# SAFETY (the test process's own descriptors 0, 1 and 2): `pl_set_system_IO3_va` runs the REAL dup2, and the swipl differential calls it. Every mutant of the predicate path
# below was read for the descriptor it would move: the ones that survive in the differential at worst call dup2(n, n) (idempotent). A mutant that makes the differential's
# `(user_input, user_error, user_error)` or `(user_input, user_output, user_output)` reach a dup2 with different descriptors is NOT listed: that is `_sys_fileno` without its
# copy guard, `fd_error < 0` unchecked, the answer `0` for a stream with no descriptor, and the swap of A2 and A3 in `getIOStreams`. Their lines are read by the direct tests
# (`_set_system_IO` with a recorder: 'the three checks read before a descriptor moves', 'sys_io_stream, _sys_fileno, ...').
# EQUIVALENT / UNOBSERVABLE (not listed, with the code reason):
#   * `isSinput(in) || dup2(fd_in, 0)`'s else branch and its arguments: `in` is a stream of `user_input`'s kind (the only input stream with a descriptor is the standard input), any other
#     input stream has none and ends in the domain error before this line; `fd_in < 0 && return false` and the `ref` argument of the Sinput/Soutput/Serror calls are likewise
#     unreachable: a standard stream has a descriptor >= 0 whether `ref` holds or not.
#   * `!is_blob(a)` in the label test of `$check_stacks/1`: a blob atom needs a blob term (no test makes one); the clause is upstream's `PL_BLOB_TEXT` test and is read, not run.
SMALL1T = "test/core_lang/test_small1_swipl.jl"
TARGETS = [SMALL1T]
T1 = [SMALL1T]
FILE = "src/os/pl-file.jl"
GC = "src/pl-gc.jl"
ALLOC = "src/pl-alloc.jl"


def m(id, old, new, targets=T1, file=FILE):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # ---- _is_Soutput / _is_Serror / sys_io_stream ----
    m("SMALL1-S1 the output descriptor test names descriptor 2 (KILL 'the descriptor moves': the standard triple records (1,1); 'sys_io_stream, _sys_fileno': _is_Soutput(uo))",
      "_is_Soutput(ld::PL_local_data, s::IOSTREAM)::Bool = _sys_fileno(ld, s) == 1", "_is_Soutput(ld::PL_local_data, s::IOSTREAM)::Bool = _sys_fileno(ld, s) == 2"),
    m("SMALL1-S2 the error descriptor test names descriptor 1 (KILL 'the descriptor moves': the standard triple records (2,2); 'sys_io_stream, _sys_fileno': _is_Serror(ue))",
      "_is_Serror(ld::PL_local_data, s::IOSTREAM)::Bool = _sys_fileno(ld, s) == 2", "_is_Serror(ld::PL_local_data, s::IOSTREAM)::Bool = _sys_fileno(ld, s) == 1"),
    m("SMALL1-S3 the reference is tested the wrong way (KILL 'sys_io_stream, _sys_fileno': -1 and the domain error for a stream with none; 'the answers of swipl': the copy)",
      "if !ref && fd < 0 ", "if ref && fd < 0 "),
    m("SMALL1-S4 -1 is a descriptor (KILL 'sys_io_stream, _sys_fileno': the memory stream raises the domain error)",
      "if !ref && fd < 0 ", "if !ref && fd < -1 "),
    m("SMALL1-S5 the domain error is not raised (KILL 'sys_io_stream, _sys_fileno': the pending exception; 'the three checks read before a descriptor moves')",
      "        PL_domain_error(ld, \"file_stream\", t)\n        return -1 ", "        nothing\n        return -1 "),
    m("SMALL1-S6 the domain names another type (KILL 'sys_io_stream, _sys_fileno': file_stream in the ball; 'the answers of swipl')",
      "PL_domain_error(ld, \"file_stream\", t)\n        return -1 ", "PL_domain_error(ld, \"stream\", t)\n        return -1 "),
    m("SMALL1-S7 a stream with a descriptor answers -1 (KILL 'sys_io_stream, _sys_fileno': 1, 2, 0; 'the answers of swipl': the standard triple is false)",
      "        return -1                                           # return PL_domain_error(...),-1\n    end\n    return fd\n", "        return -1                                           # return PL_domain_error(...),-1\n    end\n    return -1\n"),
    # ---- _set_system_IO ----
    m("SMALL1-D1 a failed lookup answers true (KILL 'the three checks read before a descriptor moves': foo is false; 'the answers of swipl': the first three goals)",
      "io === nothing && return false ", "io === nothing && return true "),
    m("SMALL1-D2 the output's missing descriptor does not stop (KILL 'the three checks read before a descriptor moves': the memory stream as Out records a dup2)",
      "fd_out < 0 && return false", "false && return false"),
    m("SMALL1-D3 stdin moves although it is the standard input (KILL 'the descriptor moves': the standard triple records (0,0))",
      "isSinput(in) || dup2(fd_in, 0) ", "isSinput(in) && dup2(fd_in, 0) "),
    m("SMALL1-D4 stdout moves although it is the standard output (KILL 'the descriptor moves': the standard triple records (1,1))",
      "_is_Soutput(ld, out) || dup2(fd_out, 1) ", "_is_Soutput(ld, out) && dup2(fd_out, 1) "),
    m("SMALL1-D5 stderr moves although it is the standard error (KILL 'the descriptor moves': the standard triple records (2,2))",
      "_is_Serror(ld, error) || dup2(fd_error, 2) ", "_is_Serror(ld, error) && dup2(fd_error, 2) "),
    m("SMALL1-D6 the output descriptor goes to the wrong target (KILL 'the descriptor moves': the swapped triple records (2,2) then (1,2))",
      "_is_Soutput(ld, out) || dup2(fd_out, 1) ", "_is_Soutput(ld, out) || dup2(fd_out, 2) "),
    m("SMALL1-D7 the error descriptor goes to the wrong target (KILL 'the descriptor moves': the swapped triple records (2,1) then (1,1))",
      "_is_Serror(ld, error) || dup2(fd_error, 2) ", "_is_Serror(ld, error) || dup2(fd_error, 1) "),
    m("SMALL1-D8 stderr is moved before stdout (KILL 'the descriptor moves': the order (2,1), (1,2))",
      ("            _is_Soutput(ld, out) || dup2(fd_out, 1)         # if ( out != Soutput ) dup2(fd_out, 1)   /* stdout */\n"
       "            _is_Serror(ld, error) || dup2(fd_error, 2)      # if ( error != Serror ) dup2(fd_error, 2)   /* stderr */\n"),
      ("            _is_Serror(ld, error) || dup2(fd_error, 2)      # if ( error != Serror ) dup2(fd_error, 2)   /* stderr */\n"
       "            _is_Soutput(ld, out) || dup2(fd_out, 1)         # if ( out != Soutput ) dup2(fd_out, 1)   /* stdout */\n")),
    m("SMALL1-D9 the body answers false after the moves (KILL 'the descriptor moves': true; 'the answers of swipl': the standard triple)",
      ("            _is_Serror(ld, error) || dup2(fd_error, 2)      # if ( error != Serror ) dup2(fd_error, 2)   /* stderr */\n"
       "        finally\n"
       "            PL_UNLOCK(gd, L_FILE)\n"
       "        end\n"
       "        return true\n"),
      ("            _is_Serror(ld, error) || dup2(fd_error, 2)      # if ( error != Serror ) dup2(fd_error, 2)   /* stderr */\n"
       "        finally\n"
       "            PL_UNLOCK(gd, L_FILE)\n"
       "        end\n"
       "        return false\n")),
    # ---- pl_set_system_IO3_va and the table row ----
    m("SMALL1-P1 the predicate's answer is inverted (KILL 'the answers of swipl': the standard triple is true, the others are exceptions)",
      "_set_system_IO(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, _c_dup2) ? FTRUE : FFALSE", "_set_system_IO(ld, PL__t0, PL__t0 + 1, PL__t0 + 2, _c_dup2) ? FFALSE : FTRUE"),
    m("SMALL1-P2 the predicate is not registered (KILL 'the answers of swipl': existence_error(procedure, set_system_IO/3))",
      "    PL_extension(\"set_system_IO\", 3, pl_set_system_IO3_va, PL_FA_VARARGS),\n", ""),
    # ---- $check_stacks/1 ----
    m("SMALL1-G1 no label is read (KILL '$check_stacks/1': the label text)",
      "a = PL_get_atom(ld, A1) ", "a = nothing ", T1, GC),
    m("SMALL1-G2 a reserved symbol is a label (KILL '$check_stacks/1': `[]` prints nothing)",
      "a !== nothing && !is_reserved_symbol(a) && !is_blob(a)", "a !== nothing && !is_blob(a)", T1, GC),
    m("SMALL1-G3 the label's first word alters (KILL '$check_stacks/1': the label text)",
      "\"[thread \", PL_thread_self(ld), \"] Checking stacks [\"", "\"[thread \", PL_thread_self(ld), \"] Checking stack [\"", T1, GC),
    m("SMALL1-G4 the thread number is 0 (KILL '$check_stacks/1': the label text)",
      "\"[thread \", PL_thread_self(ld), ", "\"[thread \", 0, ", T1, GC),
    m("SMALL1-G5 the closing text has no newline (KILL '$check_stacks/1': ' (done)\\n')",
      "_init_Serror!(ld, \" (done)\\n\")", "_init_Serror!(ld, \" (done)\")", T1, GC),
    m("SMALL1-G6 the closing text is printed for no label only (KILL '$check_stacks/1': the label tests and the nothing-printed tests)",
      "label === nothing || _init_Serror!(ld, \" (done)\\n\")", "label === nothing && _init_Serror!(ld, \" (done)\\n\")", T1, GC),
    m("SMALL1-G7 the stacks are not checked (KILL '$check_stacks/1': the broken reference is not thrown)",
      "    check_stacks!(ld)                                       # checkStacks(NULL)\n    label === nothing", "    nothing                                                 # checkStacks(NULL)\n    label === nothing", T1, GC),
    m("SMALL1-G8 the predicate answers false (KILL '$check_stacks/1': == FTRUE on every call)",
      "    label === nothing || _init_Serror!(ld, \" (done)\\n\")     # if ( s ) Sdprintf(\" (done)\\n\")\n    return FTRUE\n",
      "    label === nothing || _init_Serror!(ld, \" (done)\\n\")     # if ( s ) Sdprintf(\" (done)\\n\")\n    return FFALSE\n", T1, GC),
    # ---- globalIndirectFromCode ----
    m("SMALL1-A1 the operand is the literal itself, not its index (KILL 'globalIndirectFromCode': the string at index 2)",
      "_word_of!(ld, PCl[PCc[PC]])", "_word_of!(ld, PCl[PC])", T1, ALLOC),
    m("SMALL1-A2 the position after the operand is not moved (KILL 'globalIndirectFromCode': pc == 2)",
      "return (w, PC + 1) ", "return (w, PC) ", T1, ALLOC),
    m("SMALL1-A3 the position after the operand moves by two (KILL 'globalIndirectFromCode': pc == 2)",
      "return (w, PC + 1) ", "return (w, PC + 2) ", T1, ALLOC),
]
