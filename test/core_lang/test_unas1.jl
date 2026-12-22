# ORIGINAL: UNAS1's rows — five of the six C names of swipl-devel 18168e629eab (the pin) no lane had taken (GAPS5): pl-assert.c `__assert_fail`
# (76-88), pl-os.c `skipNetBIOSName` (1272-1286) with `isNetBIOSChar` (1266-1270), pl-cont.c `cleanupCont` (629-632), pl-file.c
# `controlWrappedIO` (6030-6044) and pl-coverage.c `save_state` (as `save_cov_state`, 341-350). The sixth, pl-debug.c
# `BeginPredDefs(debug)`, is registered since S13DL: test_debugpreds_swipl.jl and test_next3.jl have its rows. The expected values are the C at the pin, hand-written
# (each testset names its lines): the C library's assert handler, a Windows-only name scanner, an array the kernel does not keep,
# a control function no function set has, and a state a pool record already is: swipl 10.1.20 cannot be asked about them from Prolog.
# test/core_lang/test_unas1.jl — on every term type: skipNetBIOSName/isNetBIOSChar, cleanupCont, controlWrappedIO, __assert_fail,
# save_cov_state.
# NOT HERE: the process end of `__assert_fail` with `gd.halt_exit` true (it ends the test process), `printCrashContext` itself (on
# wip/init2, INIT2b: the argument is a recorder), the `$cov_data` enumeration driving `save_cov_state` through a query
# (test/core_lang/test_coverage_swipl.jl, rows t18, t57 and `live_states` at its line 214).
# Mutation-tested by tools/mutants/UNAS1.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

@testset "isNetBIOSChar (pl-os.c:1266-1270): not NUL and none of \\ / * ? < > | ." begin
    # UNVERIFIED on the kernel: gate decides
    @test !LK.isNetBIOSChar(0)                                     # `c &&`: the terminator
    for c in ('\\', '/', '*', '?', '<', '>', '|', '.')
        @test !LK.isNetBIOSChar(Int(c))                            # the eight refused characters
    end
    for c in ('a', 'Z', '0', '9', '-', '_', ' ', '$', '#', '~')
        @test LK.isNetBIOSChar(Int(c))                             # any other
    end
    @test LK.isNetBIOSChar(Int(0xC3)) && LK.isNetBIOSChar(Int(0xA9))         # the bytes of an UTF-8 letter
    @test LK.isNetBIOSChar(1) && LK.isNetBIOSChar(Int(0x7f))
end

@testset "skipNetBIOSName (pl-os.c:1272-1286): `//name/` and the offset of the closing slash" begin
    # UNVERIFIED on the kernel: gate decides
    f = LK.skipNetBIOSName
    # `s[0] == '/' && s[1] == '/' && isNetBIOSChar(s[2])`, the loop from i = 3, then `s[i] == '/'`: the result `&s[i]` is offset i
    @test f("//host/share") == 6
    @test f("//h/x") == 3                                          # one-character name: the loop stops at once
    @test f("//host/") == 6
    @test f("//a-b_c/d/e") == 7                                    # the FIRST slash ends the name
    @test f("") === nothing                                        # s[0] is NUL
    @test f("/host/") === nothing                                  # s[1] is not a slash
    @test f("host//x/") === nothing                                # s[0] is not a slash
    @test f("a/bc/") === nothing                                   # s[0] is not a slash, s[1] and s[2] pass: only the s[0] test refuses it
    @test f("//") === nothing                                      # s[2] is NUL
    @test f("///x") === nothing                                    # s[2] is a slash
    @test f("//.x/") === nothing                                   # s[2] is a dot
    @test f("//?x/") === nothing
    @test f("//*x/") === nothing
    @test f("//\\x/") === nothing
    @test f("//ho.st/x") === nothing                               # '.' stops the loop at i = 4: s[4] is not '/'
    @test f("//ho<st/x") === nothing
    @test f("//host") === nothing                                  # the NUL stops the loop; s[6] is not '/'
    @test f("//host:x/y") == 8                                     # ':' is not in the list
    @test f("//ho\0st/x") === nothing                              # an embedded NUL ends the C string
    @test f("//hét/") == 6                                    # 'é' is two non-zero bytes: / / h C3 A9 t /
    # the limit: `for(i=3; i<2+16 && isNetBIOSChar(s[i]); i++)`: the name is s[2..17], 16 characters at most
    @test f("//" * "a"^15 * "/x") == 17
    @test f("//" * "a"^16 * "/x") == 18                            # the longest name
    @test f("//" * "a"^17 * "/x") === nothing                      # one more: the loop ends at i = 18 on 'a'
    @test f("//" * "a"^40 * "/x") === nothing
    for s in ("//host/share", "//h/x", "//" * "a"^16 * "/x")
        i = f(s)
        @test i !== nothing && codeunits(s)[i + 1] == UInt8('/')
    end
end

@testset "cleanupCont (pl-cont.c:629-632): the body is empty, env_functor is the same word after it" begin
    # UNVERIFIED on the kernel: gate decides
    db = _RDB()
    ld = db.ld
    f2 = LK.env_functor(ld, 2)                                     # '$cont$'/5
    f0 = LK.env_functor(ld, 0)                                     # '$cont$'/3
    @test f2 != f0
    @test LK.cleanupCont() === nothing                             # `memset(fast_functors, 0, ...)`: nothing to clear
    @test LK.env_functor(ld, 2) == f2
    @test LK.env_functor(ld, 0) == f0
    @test LK.cleanupCont() === nothing
end

@testset "controlWrappedIO (pl-file.c:6030-6044): no control function gives 0; a control function gets (handle, action, arg)" begin
    # UNVERIFIED on the kernel: gate decides
    @test LK.controlWrappedIO(nothing, :handle, 3, "arg") == 0     # `wrapped_functions->control` NULL: `rval = 0`
    @test LK.controlWrappedIO(nothing, 1, 0, 0) == 0
    log = Any[]
    ctl = (h, a, x) -> (push!(log, (h, a, x)); 42)
    @test LK.controlWrappedIO(ctl, :handle, 3, "arg") == 42        # `(*control)(wrapped_handle, action, arg)`, its value returned
    @test log == Any[(:handle, 3, "arg")]
    @test LK.controlWrappedIO(ctl, 7, 9, nothing) == 42
    @test log[2] == (7, 9, nothing)
    @test length(log) == 2
    @test LK.controlWrappedIO((h, a, x) -> 0, 1, 2, 3) == 0        # the value passes through
    @test LK.controlWrappedIO((h, a, x) -> -1, 1, 2, 3) == -1
    @test LK.controlWrappedIO(max, 4, 9, 6) == 9
    empty!(log)
    LK.controlWrappedIO(nothing, :handle, 3, "arg")                # no control function: nothing is called
    @test isempty(log)
end

@testset "__assert_fail (pl-assert.c:76-88): the message, the context printer, then the process end with 128+SIGABRT" begin
    # UNVERIFIED on the kernel: gate decides
    db = _RDB()
    gd, ld = db.gd, db.ld
    gd.halt_exit = false                                           # the seam: the process end records its status and returns
    @test isempty(gd.halt_exited)
    n0 = length(ld.messages)
    seen = Any[]
    ctx =
        (l, bt) -> (push!(seen, (bt, length(l.messages), length(gd.halt_exited))); nothing)
    @test LK.__assert_fail(gd, ld, "x > 0", "pl-foo.c", UInt32(42), "foo", ctx) === nothing
    # `Sdprintf("\nERROR: %s:%d: %s: Assertion failed: %s\n", file, line, function, assertion)`
    @test length(ld.messages) == n0 + 1
    sev, msg = ld.messages[end]
    @test sev === :error
    @test String(lk_name(msg)) == "\nERROR: pl-foo.c:42: foo: Assertion failed: x > 0\n"
    @test length(seen) == 1                                        # `printCrashContext("assert_fail")` once, after the message,
    @test seen[1] == ("assert_fail", n0 + 1, 0)                    # before the process end
    @test gd.halt_exited == [134]                                  # the process end: 128+SIGABRT, once
    LK.__assert_fail(gd, ld, "a", "f.c", UInt32(0x80000000), "g", ctx)   # an `unsigned int` printed by `%d`: negative above INT_MAX
    @test String(lk_name(ld.messages[end][2])) ==
        "\nERROR: f.c:-2147483648: g: Assertion failed: a\n"
    LK.__assert_fail(gd, ld, "b", "f.c", typemax(UInt32), "g", ctx)
    @test String(lk_name(ld.messages[end][2])) ==
        "\nERROR: f.c:-1: g: Assertion failed: b\n"
    @test gd.halt_exited == [134, 134, 134]
    @test length(seen) == 3
end

@testset "save_state of pl-coverage.c (341-350, as save_cov_state): the saved record is handed back as the retry context" begin
    # UNVERIFIED on the kernel: gate decides
    db = _RDB()
    pool = db.ld.coverage.states
    @test pool.live == 0
    idx = LK.alloc_foreign_state!(pool)                            # the record `'$cov_data'/3` makes at its first call
    @test pool.live == 1
    st = pool.states[idx]
    @test LK.save_cov_state(idx) == idx                            # `if ( state->saved ) return state`: always taken
    @test pool.states[LK.save_cov_state(idx)] === st
    @test pool.live == 1                                           # no second copy
    @test LK.save_cov_state(1) == 1 && LK.save_cov_state(77) == 77
    @test !(:saved in fieldnames(LK.cov_data_state{_R}))               # a `saved` field would bring the copy arm back
    @test fieldnames(LK.cov_data_state{_R}) == (:type, :e, :serial, :objs)
    LK.free_foreign_state!(pool, idx)
    @test pool.live == 0
end
