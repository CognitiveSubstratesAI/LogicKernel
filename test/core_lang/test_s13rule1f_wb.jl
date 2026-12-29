# ORIGINAL: S13RULE1F — what comments left "for a later step" and is written now, on every term type.
#   * pl-gvar.c setval_duplicate: the old value of the variable stays shared in the new one
#   * pl-setup.c emptyStacks: the global variables go with the stack that holds their values
#   * pl-pro.c resetProlog: the collector, the stack shifter and print_message/2 start again from 0
#   * pl-event.c PL_call_event_hook: no event is raised while the data is cleaned up
# The goals of `_F1_ROWS` are swipl 11.1.0's own answers (af9e2e7e), asked again below when `swipl` is on PATH; the rest is read from the C.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — src/pl-event.jl, src/pl-gvar.jl, src/pl-pro.jl, src/pl-setup.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"Whether the goal `text` succeeds in the database `db`, called as swipl's `-g` would; an uncaught error is a failure."
function _f1_call(db::_RDB, text::String)::Bool
    ld = db.ld
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) ||
        error("read failed: $text")
    rc = LK.callProlog(db.gd, ld, db.user.index, t, LK.PL_Q_CATCH_EXCEPTION)
    LK.PL_close_foreign_frame(ld, fid)
    return rc
end

"A booted database whose local data is this task's engine."
function _f1_db()
    db = _RDB()
    db.ld.GD = db.gd
    LK.TLD_set_LD(db.ld)
    LK.PL_open_foreign_frame(db.ld)
    return db
end

# (id, goal, does it succeed): swipl 11.1.0, 2026-12-25
const _F1_ROWS = [
    # the value nb_linkval/2 left is the compound itself: a new value that holds it keeps it
    (
        "gv01",
        "nb_linkval(k,f(_)), nb_getval(k,O), nb_setval(k,g(O)), nb_getval(k,g(N)), same_term(O,N)",
        true
    ),
    (
        "gv02",
        "nb_linkval(k,f(_)), nb_getval(k,O), nb_setval(k,h(g(O),O)), nb_getval(k,h(g(A),B)), same_term(O,A), same_term(O,B)",
        true
    ),
    (
        "gv03",
        "nb_linkval(k,f(_)), nb_getval(k,O), nb_setval(k,g(O)), arg(1,O,z), nb_getval(k,G), G == g(f(z))",
        true
    ),
    (
        "gv04",
        "nb_linkval(k,f(_)), nb_getval(k,O), nb_setval(k2,g(O)), nb_getval(k2,g(N)), same_term(O,N)",
        false
    ),   # another variable: a whole copy
    (
        "gv05",
        "nb_linkval(k,f(a)), nb_getval(k,O), nb_setval(k,g(O)), nb_getval(k,g(N)), same_term(O,N)",
        true
    ),
    (
        "gv09",
        "nb_linkval(k,f(_)), nb_getval(k,O), T = g(_,O), nb_setval(k,T), arg(1,T,z), nb_getval(k,g(V,N)), var(V), same_term(O,N)",
        true
    ),   # only that value
    # the value nb_setval/2 left is a reference to the copy: it is copied again
    (
        "gv06",
        "nb_setval(k,f(_)), nb_getval(k,O), nb_setval(k,g(O)), nb_getval(k,g(N)), same_term(O,N)",
        false
    ),
    (
        "gv07",
        "nb_setval(k,f(_)), nb_getval(k,O), nb_setval(k,g(O)), arg(1,O,z), nb_getval(k,g(f(V))), var(V)",
        true
    ),
    # an attributed variable is no compound: it is copied
    (
        "gv08",
        "put_attr(X,m,v), nb_linkval(k,X), nb_setval(k,g(X)), nb_getval(k,g(N)), X == N",
        false
    )
]

@testset "S13RULE1F: nb_setval/2 keeps the old value shared (pl-gvar.c setval_duplicate)" begin
    db = _f1_db()
    for (id, goal, expected) in _F1_ROWS
        got = _f1_call(db, goal)
        got == expected || println(stderr, "  ", id, ": ours ", got, ", swipl ", expected)
        @test got == expected
    end
end

@testset "S13RULE1F: the goals are swipl's (live, when swipl is on PATH)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    # the pinned rows are whole: each id once, both answers among them (the inert-testset guard: an assertion either way)
    @test allunique(first.(_F1_ROWS))
    @test sort(unique(last.(_F1_ROWS))) == [false, true]
    if swipl === nothing
        @info "S13RULE1F LIVE CHECK NOT RUN: `swipl` is not on PATH here. It runs in tools/run_tests.sh and CI."
    else
        for (id, goal, expected) in _F1_ROWS
            g = "( $goal -> write(true) ; write(false) )"
            @test (
                id,
                read(
                    pipeline(`$swipl -q -f none -F none -g $g -t halt`; stdin=devnull),
                    String
                )
            ) == (id, string(expected))
        end
    end
end

@testset "S13RULE1F: no event for the C interface while the data goes (pl-event.c PL_call_event_hook)" begin
    db = _f1_db()
    gd, ld = db.gd, db.ld
    @test LK.PL_call_event_hook(gd, ld, LK.PLEV_ABORT)                  # no listener
    @test _f1_call(db, "nb_setval(s13r1f, 0), prolog_listen(abort, nb_setval(s13r1f, 1))")
    gd.halt_cleaning = LK.CLN_DATA
    rc = try
        LK.PL_call_event_hook(gd, ld, LK.PLEV_ABORT)
    finally
        gd.halt_cleaning = LK.CLN_NORMAL
    end
    @test rc && _f1_call(db, "nb_getval(s13r1f, 0)")                    # GD->halt.cleaning == CLN_DATA: true, no listener is called
    gd.halt_cleaning = LK.CLN_SHARED                                    # the stage before: it is
    rc = try
        LK.PL_call_event_hook(gd, ld, LK.PLEV_ABORT)
    finally
        gd.halt_cleaning = LK.CLN_NORMAL
    end
    @test rc && _f1_call(db, "nb_getval(s13r1f, 1)")
end

@testset "S13RULE1F: emptyStacks ends the global variables (pl-setup.c, pl-gvar.c destroyGlobalVars)" begin
    db = _f1_db()
    ld = db.ld
    @test _f1_call(db, "nb_setval(s13r1f_a, f(x)), nb_setval(s13r1f_b, 1)")
    @test length(ld.gvar_nb_vars) >= 2 && ld.gvar_grefs >= 1 && ld.frozen_bar > 0
    LK.emptyStacks!(ld)
    @test isempty(ld.gvar_nb_vars) && ld.gvar_grefs == 0 && ld.frozen_bar == 0
    LK.PL_open_foreign_frame(ld)
    @test _f1_call(db, "nb_setval(s13r1f_a, g(y)), nb_getval(s13r1f_a, G), G == g(y)")     # the engine goes on
end

@testset "S13RULE1F: resetProlog(true) unblocks the collector, the shifter and messages (pl-pro.c:78-83)" begin
    db = _f1_db()
    ld = db.ld
    set() = (ld.gc.status.blocked=2; ld.shift_status.blocked=3; ld.in_print_message=4)
    set()
    @test LK.resetProlog(ld, false)                         # clear_stacks false: they stay
    @test (ld.gc.status.blocked, ld.shift_status.blocked, ld.in_print_message) == (2, 3, 4)
    @test LK.resetProlog(ld, true)
    @test (ld.gc.status.blocked, ld.shift_status.blocked, ld.in_print_message) == (0, 0, 0)
    set()
    ld.gvar_nb_vars[UInt64(1)] = UInt64(0)                  # with a global variable the stacks stay, the three are reset all the same
    n = ld.nfliframes
    @test LK.resetProlog(ld, true) && ld.nfliframes == n
    @test (ld.gc.status.blocked, ld.shift_status.blocked, ld.in_print_message) == (0, 0, 0)
    empty!(ld.gvar_nb_vars)
end
