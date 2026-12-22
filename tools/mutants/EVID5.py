# ORIGINAL: EVID5's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/EVID5.py - the mutation battery of the constructs EVID5's rows exercise for pl-stream.c S__wait (audit D-1443 (c), class
# iv: BLOCKED, S__wait is still without code): the `timeout` arm of set_stream (src/os/pl-file.jl), `stream_timeout_prop`, the
# property table entry, and `SIO_TIMEOUT` (src/os/pl-stream.jl). They guard EXISTING code.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant no
# test can tell from the original (none here). KILL names the rows expected to fail: nothing was compiled or run, the verdicts are the
# battery's. Every `old` was counted to occur exactly once in its file (python3 -I).
# TARGETS (audit D-0238): test/core_lang/test_evid5.jl, and test/core_lang/test_s2a_swipl.jl (the stream-property rows s079 and s137
# and the set_stream timeout rows, the only other test file that names `timeout(` for a stream). No test calls stream_property with an
# unbound property name, so no other file reaches the property table entry. NOT MUTATED: the PL_get_float_ex line of the arm (a mutant
# there leaves a pending type_error that the surrounding query may still raise: no verdict is certain), and every loop (none here).
T = ["test/core_lang/test_evid5.jl", "test/core_lang/test_s2a_swipl.jl"]
F = "src/os/pl-file.jl"
S = "src/os/pl-stream.jl"
MUTANTS = [
    dict(id="EVID5-M1 set_stream timeout(infinite) fails (KILL t1)",
         file=F, targets=T, old='        if !(v !== nothing && _sym_is(v, :infinite))\n',
         new='        v !== nothing && _sym_is(v, :infinite) && return false\n        if !(v !== nothing && _sym_is(v, :infinite))\n'),
    dict(id="EVID5-M2 the timeout arm of set_stream is another name (KILL t1: timeout(infinite) no longer accepted)",
         file=F, targets=T, old="elseif aname === :timeout",
         new="elseif aname === :timeout_"),
    dict(id="EVID5-M3 a finite timeout is accepted silently (KILL the four pins t3-t6: permission_error expected)",
         file=F, targets=T, old="return _PL_permission_error(ld, :timeout, :stream, stream)",
         new="return true"),
    dict(id="EVID5-M4 the refusal names another type (KILL the four pins t3-t6: permission_error(timeout, stream))",
         file=F, targets=T, old="_PL_permission_error(ld, :timeout, :stream, stream)",
         new="_PL_permission_error(ld, :timeout, :file, stream)"),
    dict(id="EVID5-M5 the timeout property of a stream is not infinite (KILL t0, t1, t7)",
         file=F, targets=T, old="_unify_sym(ld, prop, :infinite)",
         new="_unify_sym(ld, prop, :never)"),
    dict(id="EVID5-M6 stream_property(S, timeout(T)) leaves T unbound (KILL t0)",
         file=F, targets=T, old="n === :timeout && return stream_timeout_prop(ld, s, a1)::Bool",
         new="n === :timeout && return true"),
    dict(id="EVID5-M7 SIO_TIMEOUT is another bit (KILL the white box: SmakeFlag(24) = 0x00800000)",
         file=S, targets=T, old="const SIO_TIMEOUT = UInt32(1) << 23",
         new="const SIO_TIMEOUT = UInt32(1) << 22"),
]
TARGETS = T
