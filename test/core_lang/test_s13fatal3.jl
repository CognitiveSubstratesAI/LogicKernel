# ORIGINAL: S13FATAL3's rows, a test tool with no swipl-devel counterpart: what a function throws that upstream never returns from, once the process has ended
# and its host has kept it (`ProcessEnded`, src/pl-init.jl; swipl-devel 18168e629eab, pl-init.c:2110-2340). The 12 checks of a handle (pl-fli.c:188-238),
# one row each: `handle_text` (test/fatal_seam.jl) answers the text only where BOTH sides are there, upstream's report with the status 134 and the exception
# of the same text. The texts are the C's formats: a swipl that reports them has ended. Rows marked SWIPL are what 10.1.20 answered (24 December 2026).
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))        # `_R`, `_rs`, `_RDB`, `_rcall`

# the C's texts of a bad term reference `t` (pl-fli.c:192-200), as the FLI files have them
_s3_range(t) = "invalid term_t $t (out of range)"
_s3_frame(t) = "invalid term_t $t (not in any foreign frame)"

"A new engine of an unbooted database, a foreign frame open."
function _s3_engine()
    ld = LK.PL_local_data{_R}(LK.setupProlog(_R))
    LK.PL_open_foreign_frame(ld)
    return ld
end

@testset "check_term_t, check_user_term_t (pl-fli.c:188-213): the 6 reports, and the process end leaves the check" begin
    ld = _s3_engine()
    t = LK.PL_new_term_refs(ld, 1)
    for check in (LK.check_term_t, LK.check_user_term_t)
        said(h) = handle_text(() -> check(ld, h), ld)
        @test said(t) === nothing
        @test said(-1) == _s3_range(-1)
        @test said(0) == _s3_frame(0)
        saved = ld.slots[t + 1]
        ld.slots[t + 1] = LK.builtin_atom("term_t_free")
        @test said(t) == "invalid term_t $t (freed)"
        ld.slots[t + 1] = saved
        @test said(t) === nothing
    end
end

@testset "check_functor_t (pl-fli.c:216-227): the 3 reports" begin
    ld = _s3_engine()
    f = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _rs("s3f")), 2)
    said(h) = handle_text(() -> LK.check_functor_t(ld, h), ld)
    word_of(i) =
        (UInt64(i) << (LK.LMASK_BITS + LK.F_ARITY_BITS)) | (LK.TAG_ATOM | LK.STG_GLOBAL)
    @test said(f) === nothing
    @test said(UInt64(0)) == "invalid functor_t 0 (bad tag)"
    out = word_of(ld.functors.highest + 1)
    @test said(out) == "invalid functor_t $out (out of range)"
    hole = word_of(ld.functors.highest)
    @test said(hole) == "invalid functor_t $hole (no valid functor at this index)"
    # the pair form of the kernel's own callers
    @test said((_rs("s3f"), 2)) === nothing
    @test endswith(said((_rs("s3f"), -1)), " (out of range)")
    @test endswith(said((_rg(5), 1)), " (bad tag)")
end

@testset "check_atom_t (pl-fli.c:229-241): the 3 reports" begin
    ld = _s3_engine()
    a = LK._atom_word!(ld, _rs("s3a"))
    f = LK.lookupFunctorDef(ld.functors, a, 1)
    said(h) = handle_text(() -> LK.check_atom_t(ld, h), ld)
    @test said(a) === nothing
    @test said(f) == "invalid atom_t $f (bad tag)"
    high = @atomic ld.atoms.highest
    out = LK.MK_ATOM(UInt64(high + 1))
    @test said(out) == "invalid atom_t $out (out of range)"
    hole = LK.MK_ATOM(UInt64(high))
    @test said(hole) == "invalid atom_t $hole (no valid atom at this index)"
    @test endswith(said(_rg(5)), " (bad tag)")
end

@testset "ProcessEnded: one type for the three reports, its status and its text" begin
    ld = fatal_engine()
    for (f, head) in (
        (LK.sysError_noreturn, "ERROR: system error: "),
        (LK.PL_api_error_noreturn, "ERROR: API error: ")
    )
        raised, ended, text = _system_end(() -> f(ld, "gone"), ld, false)
        @test raised == LK.ProcessEnded(134, head * "gone")
        @test ended && startswith(text, "\n" * head * "gone\n")
    end
    @test fatal_text(() -> LK.fatalError_noreturn(ld, "gone"), ld) == "gone"
    @test fatal_text(() -> LK.fatalError_noreturn(nothing, "gone")) == "gone"
    @test sprint(showerror, LK.ProcessEnded(134, "gone")) ==
        "ProcessEnded: the process ended with status 134: gone"
    # a task with no engine: the same type
    @test no_engine_text(() -> LK.PL_api_error("alone")) == "ERROR: API error: alone"
    @test endswith(
        no_engine_text(() -> LK.fatalError_noreturn(nothing, "alone")), "\n\talone]"
    )
end

@testset "a site upstream never returns from does not return" begin
    ld = fatal_engine()
    LK.PL_open_foreign_frame(ld)
    returned = Ref(false)
    never(f) = () -> (f(); returned[]=true)
    @test system_text(never(() -> LK.PL_predicate(ld, "s3p", -1, "user")), ld) ==
        "API error: invalid arity -1 (out of range)"
    # PL_predicate("s3p", -1) creates no predicate s3p/0 on its way out
    @test LK.isCurrentProcedure(LK.sym_key(_rs("s3p")), 0, LK.MODULE_user(ld.GD)) ===
        nothing
    @test fatal_text(never(() -> LK.PL_new_functor(ld, _rs("s3f"), -1)), ld) ==
        "Arity out of range: -1"
    @test fatal_text(never(() -> LK.outOfCore())) != ""
    @test system_text(never(() -> LK.PL_close_foreign_frame(ld, 0)), ld) ==
        "system error: PL_close_foreign_frame(): illegal frame: 0"
    @test !returned[]
end

@testset "a hook of the atom collector: a Julia error keeps the atom, the process end goes on to the host" begin
    ld = _s3_engine()
    a = LK.atomValue(ld.atoms, LK._atom_word!(ld, _rs("s3hook")))
    @test !LK._ask_agc_hook(a, _ -> error("no"))
    @test LK._ask_agc_hook(a, _ -> true)
    @test system_text(
        () -> LK._ask_agc_hook(a, _ -> LK.sysError_noreturn(ld, "in the hook")), ld
    ) == "system error: in the hook"
end

# SWIPL: `qcompile('a.pl')`, 40 bytes cut from the end of a.qlf, `catch(load_files('b.qlf'), E, true)`: "[FATAL ERROR: at ...\n\t.../b.qlf: QLF format error at index
# = 22 (...pl-qlf.c:1147)]", status 134; the catch/3 does not see it. The index and the line are of its own file.
@testset "a process end inside a query: no catch/3 sees it, and the query is not unwound" begin
    db = _RDB()
    dir = mktempdir()
    file(n) = joinpath(dir, n)
    write(file("a.pl"), "q(1).\nq(2).\nr(X) :- q(X).\n")
    @test length(_rcall(db, _rf("qcompile", _rs(file("a.pl"))))) == 1
    bytes = read(file("a.qlf"))
    write(file("b.qlf"), bytes[1:(end - 40)])
    goal = _rf("catch", _rf("load_files", _rs(file("b.qlf"))), _rv(1), _rs("true"))
    before = db.ld.query
    @test startswith(
        fatal_text(() -> _rcall(db, goal), db.ld),
        file("b.qlf") * ": QLF format error at index = "
    )
    @test db.ld.query != before                                 # upstream unwinds nothing: the query is open
end

# The third report (an asynchronous handler function that leaves an exception, pl-setup.c:607) has no row: no handler function of the kernel raises.
@testset "dispatch_signal (pl-setup.c:530, 533): a fatal signal in its own handler, a signal in a collection" begin
    ld = _s3_engine()
    ld.signal_current = 11
    @test system_text(() -> LK.dispatch_signal(ld, 11, false), ld) ==
        "system error: Recursively received fatal signal 11"
    ld.signal_current = 0
    # printCrashContext restores the mask of the collection's start: here the mask of this process
    LK._c_sigprocmask(LK.SIG_BLOCK, nothing, ld.gc.saved_sigmask)
    ld.gc.status.active = true
    said = fatal_text(() -> LK.dispatch_signal(ld, 10, false), ld)
    ld.gc.status.active = false
    @test said == "Received signal 10 (usr1) while in 0-th garbage collection"
end

# SWIPL: vm_list(system:retractall/1): i_fopenndet, i_fcallndetva, i_fexitndet, i_fredo; vm_list(system:assertz/1): i_fcalldetva alone. call_cleanup(retractall(H), D = true)
# binds D at once for a clause that matches, for every clause, for none and for a new predicate (audit D-1672 item 3: the flag is upstream's).
@testset "retractall/1: declared nondeterministic, and every call of it is deterministic" begin
    db = _RDB()
    p(x) = _rf("s3r", x)
    for i in 1:3
        @test length(_rcall(db, _rf("assertz", p(_rg(i))))) == 1
    end
    codes(name) =
        LK.isCurrentProcedure(LK.sym_key(_rs(name)), 1, LK.MODULE_system(db.gd)).definition.codes
    for h in (p(_rg(1)), p(_rg(7)), p(_rv(1)), _rf("s3new", _rv(1)))
        answers = _rcall(db, _rf("retractall", h))
        @test length(answers) == 1 && answers[1][2]             # one answer, no choice point left
    end
    @test isempty(_rcall(db, p(_rv(1))))
    @test codes("retractall")[1:2] == [LK.I_FOPENNDET, LK.I_FCALLNDETVA]
    @test codes("retractall")[4:5] == [LK.I_FEXITNDET, LK.I_FREDO]
    @test codes("assertz")[1] == LK.I_FCALLDETVA && length(codes("assertz")) == 2
end
