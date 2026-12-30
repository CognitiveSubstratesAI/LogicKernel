# UPSTREAM: swipl-devel src/pl-assert.c @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  2017-2022, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: a port of the pin's src/pl-assert.c, read from the pin (git show 18168e62) for this file
#
# ASSERT (pl-assert.c, UNAS1): the handler the C library's `assert()` calls (`__assert_fail`) when an assertion fails: it names the file, line,
# function and the assertion, saves and prints a C backtrace and the context report (`printCrashContext`), and ends the process (pl-assert.c:87).
# DIVERGES (file-wide): (1) Julia's `@assert` does not call it (the C library is not involved), so nothing in the kernel does: it is the C
# handler's place, tested on its own. (2) The C's process end is the database's halt seam, `_halt_exit!` with `128+SIGABRT` (src/pl-global.jl, as
# `PL_abort_process`, src/pl-fli.jl): with `gd.halt_exit` false the status is recorded and the function returns; true, it ends
# the Julia process. (3) `printCrashContext(btname)` (pl-init.c) is the argument `print_fatal_context`, called as `(ld, "assert_fail")`: its Julia
# form takes the database too, so a caller passes `(ld, bt) -> printCrashContext(gd, ld, bt)`; it is not part of this file's base.
# (4) `Sdprintf` is `_qlf_Sdprintf!` (the local data's collected diagnostics, src/pl-qlf.jl), as the other fallbacks of the kernel use.

# PORT: pl-assert.c __assert_fail
# (swipl-devel 18168e629eab, src/pl-assert.c:76-88)
# SYNC 11.0.4: ab9128de5 (the 30 second timer of the fatal errors, src/pl-init.jl)
# DIVERGES: see the file's header. `line` is upstream's `unsigned int` printed by `%d`, so a value above `typemax(Int32)` prints as a negative number.
"""
    __assert_fail(gd, ld, assertion, file, line, function_, print_fatal_context)

Report the failed assertion `assertion` of `function_` at `file:line`, save and print the C backtrace and the context report (`printCrashContext`), and
end the process by `SIGABRT` (pl-assert.c:87).
"""
function __assert_fail(
    gd::PL_global_data{T}, ld::PL_local_data{T}, assertion::String, file::String,
    line::UInt32,
    function_::String, print_fatal_context::F
)::Nothing where {T, F}
    set_cleanup_timeout(gd, 30)                         # printing the context may deadlock
    _qlf_Sdprintf!(
        ld,
        string(
            "\nERROR: ", file, ":", reinterpret(Int32, line), ": ", function_,
            ": Assertion failed: ", assertion, "\n"
        )
    )

    save_backtrace("assert_fail")
    print_fatal_context(ld, "assert_fail")

    _halt_exit!(gd, 128 + 6)                            # abort()
    return nothing
end
