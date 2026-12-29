# ORIGINAL: S13DIVPROF1 — pl-prof.c, the registration table of pl-proc.c and autoImport (pin 18168e629eab) read function by function
# against src/pl-prof.jl and src/pl-proc.jl: the differences repaired there.
# Every goal of the program is true in swipl 10.1.20 (`swipl -g` on the same text, each in a process of its own). The rows below the
# program test what no Prolog text shows; their values are read from the C lines they name.
# NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the profiler's predicates and a registration table: src/pl-prof.jl, src/pl-proc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _DP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _DP_PROGRAM = raw"""
:- '$set_source_module'(_, s13dm).
h(1).
h(2).
go :- h(_), fail.
go.
sys :- atom_length(abc, _).
ctx(PI, d(C, R, E, N)) :- '$prof_procedure_data'(PI, _, _, C, R, E, Callers, _, _), length(Callers, N).
:- '$set_source_module'(_, user).
s13_run :- '$profile'(s13dm:go, exact_walltime, true, 200).
s13_data(PI, d(C, R, E)) :- '$prof_procedure_data'(PI, _, _, C, R, E, _, _, _).
s13_formal(G, F) :- catch((G, F = none), error(F, _), true).
s13_period(P) :- '$prof_statistics'(_, _, _, _, _, P, _, _, _).

g_context_indicator :- s13_run, s13dm:ctx(h/1, D), D == d(1, 1, 2, 1).
g_context_head :- s13_run, s13dm:ctx(h(_), D), D == d(1, 1, 2, 1).
g_head :- s13_run, s13_data(s13dm:h(_), D), D == d(1, 1, 2).
g_indicator :- s13_run, s13_data(s13dm:h/1, D), D == d(1, 1, 2).
g_other_module :- s13_run, \+ s13_data(h/1, _), \+ s13_data(h(_), _), \+ s13_data(user:h/1, _).
g_visible :- '$profile'(s13dm:sys, exact_walltime, true, 200), s13_data(atom_length/2, D), D == d(1, 0, 1).
g_quiet :- s13_run, forall(member(T, [_, 1, "s", 1.5, h, s13dm:_, s13dm:1]), \+ s13_data(T, _)).
g_errors :-
    s13_run, findall(F, (member(T, [h/a, 1/1, h/(-1), h/_]), s13_formal(s13_data(T, _), F)), L),
    L == [type_error(integer, a), type_error(atom, 1), domain_error(not_less_than_zero, -1), instantiation_error].
g_rate_negative :- s13_formal('$profile'(true, cputime, false, -200), F), F == system_error, s13_period(4294962296).
g_rate_small :- s13_formal('$profile'(true, cputime, false, 0.0001), F), F == system_error, s13_period(1410065408).
g_rate_zero :- s13_formal('$profile'(true, cputime, false, 0), F), F == none, s13_period(5000).
g_rate_tiny :- s13_formal('$profile'(true, cputime, false, 1.0e-20), F), F == none, s13_period(5000).
g_freed_node :-
    profiler(_, exact_walltime), member(X, [1, 2]), profiler(_, false), reset_profiler, profiler(_, exact_walltime),
    X >= 2, !, profiler(_, false), X == 2.
g_retractall :- retractall(s13zz(_)), predicate_property(s13zz(_), dynamic), \+ s13zz(_).
"""

function _dp_new(program::String=_DP_PROGRAM)
    gd = LK.PL_global_data{_DP}()
    ld = LK.PL_local_data{_DP}(gd)
    ld.GD = gd
    f = joinpath(mktempdir(), "s13divprof1.pl")
    write(f, program)
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    return gd, ld
end

"Whether the goal `name` of the program is true (false also for an exception)."
function _dp_true(gd, ld, name::Symbol)::Bool
    proc = LK.isCurrentProcedure(LK.sym_key(lk_sym(_DP, name)), 0, LK.MODULE_user(gd))
    proc === nothing && error("no predicate $name")
    fid = LK.PL_open_foreign_frame(ld)
    h = LK.PL_new_term_ref(ld)
    rc = LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
    LK.PL_discard_foreign_frame(ld, fid)
    return rc
end

const _DP_GOALS = [Symbol(m.captures[1]) for m in eachmatch(r"^(g_\w+) :-"m, _DP_PROGRAM)]

@testset "programs: every goal is true, as in swipl" begin
    @test length(_DP_GOALS) == 14
    @testset "$g" for g in _DP_GOALS
        gd, ld = _dp_new()
        @test _dp_true(gd, ld, g)
    end
end

_dp_def(gd, name::Symbol) =
    LK.lookupProcedure(lk_sym(_DP, name), 1, LK.MODULE_user(gd)).definition

@testset "get_prof_index: the signals are handled every 64K nodes, and an exception ends it (pl-prof.c:1431-1436 at af9e2e7e)" begin
    # get_def looks with GP_FIND: only a defined procedure has a handle (pl-proc.c:926)
    gd, ld = _dp_new("s13one(1).\ns13pf(1).\ns13pg(1).\n")
    LK._set_main_engine!(gd, ld)
    pf, pg = _dp_def(gd, :s13pf), _dp_def(gd, :s13pg)
    @test LK.profCall(ld, pf) == 1 && LK.profCall(ld, pg) == 2      # pg is a child of the root pf
    root = LK.prof_node_at(ld, 1)
    t = LK.PL_new_term_refs(ld, 2)
    LK.putSlotValue!(ld, t + 1, lk_sym(_DP, :main), LK.PutVarMap())
    LK.putSlotValue!(
        ld, t + 2, mk_expr(_DP, _DP[lk_sym(_DP, :throw), lk_sym(_DP, :s13sig)]),
        LK.PutVarMap()
    )
    ctx = LK.foreign_context{_DP}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    signal() = LK.pl_thread_signal2_va(ld, t, 2, ctx)
    @test signal() == LK.FTRUE
    data9(name) = begin
        a = LK.PL_new_term_refs(ld, 9)
        pi = _DP[lk_sym(_DP, :/), lk_sym(_DP, name), lk_gnd(_DP, 1)]
        LK.putSlotValue!(ld, a + 1, mk_expr(_DP, pi), LK.PutVarMap())
        LK.pl_prof_procedure_data9_va(ld, a, 9, ctx)
    end
    @test data9(:s13pg) == LK.FTRUE && data9(:s13other) == LK.FFALSE
    @test LK.is_signalled(ld)                                       # a small tree: nothing is handled
    idx = LK.get_prof_index(ld)
    @test idx === ld.profile.index && idx.nodes == 2
    @test LK.get_prof_index(ld) === idx                             # the tree is as it was: the same index
    # 65535 nodes: the visit of the last one handles the signals
    for _ in 1:(LK.PROF_INDEX_SIGNAL_CHECK - 2)
        ptr = LK.new_call_node!(ld, pg, LK.PROF_TYPE_DEFAULT)
        n = LK.prof_node_at(ld, ptr)
        n.parent = 1
        n.next = root.siblings
        root.siblings = ptr
    end
    @test LK.get_prof_index(ld) !== nothing && LK.is_signalled(ld)  # visited is 65535: 0x10000 is the first with no low bit
    ptr = LK.new_call_node!(ld, pg, LK.PROF_TYPE_DEFAULT)
    LK.prof_node_at(ld, ptr).parent = 1
    LK.prof_node_at(ld, ptr).next = root.siblings
    root.siblings = ptr
    @test LK.get_prof_index(ld) === nothing
    @test LK.PL_exception(ld, 0) != 0 && ld.profile.index === nothing
    LK.PL_clear_exception(ld)
    signal()
    @test data9(:s13pg) == LK.FFALSE && LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    @test data9(:s13pg) == LK.FTRUE
end

@testset "the clock differences are unsigned: a counter that went back closes the window (pl-prof.c:408-520)" begin
    gd, ld = _dp_new("s13one(1).\n")
    p = ld.profile
    c = p.clock
    ahead = 10^15
    p.active = LK.PROF_CPU_EXACT
    c.long_interval = typemax(Int)
    c.win_length = 5 * ahead
    c.win_cpu = LK.prof_thread_cpu_ns(ld)
    now = LK.prof_clock(ld)
    c.last = c.win_start = now
    LK.prof_charge(ld, 0, true)
    @test c.win_start == now                                        # the window is open
    c.win_start = now + ahead
    LK.prof_charge(ld, 0, true)
    @test now <= c.win_start < now + ahead && c.win_accounting == 0 # closed, and a new one from now
    p.active = LK.PROF_INACTIVE
    # raw = 2^64 - 1000 units: the counts of the nodes are next to nothing, never negative
    ptr = LK.new_call_node!(ld, _dp_def(gd, :s13pf), LK.PROF_TYPE_DEFAULT)
    n = LK.prof_node_at(ld, ptr)
    n.raw = 10^6
    n.in_window = true
    c.win_nodes = ptr
    c.win_accounting = 0
    c.win_cpu = LK.prof_thread_cpu_ns(ld) - 10^9
    c.win_start = 5000
    LK.prof_close_window(ld, 4000, nothing, 0)
    @test n.ticks == 0 && n.raw == 0 && c.win_start == 4000
    p.roots = ptr
    n.raw = 10^6
    c.raw = 10^6
    c.accounting = 0
    c.start = 5000
    c.last = 4000
    c.start_ns = LK.MonotonicTimeNS() - 10^9
    ticks = p.ticks
    LK.prof_convert_clock(ld)
    @test n.ticks == 0 && n.raw == 0 && p.ticks == ticks
end

@testset "a choice point whose node was freed: the walk ends, and the next call is a root (pl-prof.c:1789-1830)" begin
    gd, ld = _dp_new("s13one(1).\n")
    ld.profile.ports_control = LK.PROFC_TRUE
    pf, pg = _dp_def(gd, :s13pf), _dp_def(gd, :s13pg)
    @test LK.profCall(ld, pf) == 1 && LK.profCall(ld, pg) == 2
    LK.freeProfileData(ld)
    @test LK.profCall(ld, pf) == 1
    @test !LK.lookback(ld, 2, 1)
    LK.profFail(ld, 2)
    @test LK.prof_node_at(ld, 1).fails == 1 && ld.profile.current == 0
    @test LK.profCall(ld, pg) == 2 && LK.prof_node_at(ld, 2).parent == 0
end

@testset "autoImport takes L_THREAD where it drops the replaced definition (pl-proc.c:2909-2925)" begin
    gd, ld = _dp_new("s13one(1).\n")
    cm = gd.mutexes[LK.L_THREAD + 1]
    name = lk_sym(_DP, :s13one)
    def = LK.isCurrentProcedure(LK.sym_key(name), 1, LK.MODULE_user(gd)).definition
    m = LK.lookupModule(gd, lk_sym(_DP, :s13am))
    proc = LK.lookupProcedure(name, 1, m)
    count = cm.count
    @test LK.autoImport(gd, name, 1, m, ld) === def && proc.definition === def
    @test cm.count == count + 1 && cm.lock_count == 0
    LK.autoImport(gd, name, 1, m, ld)                               # linked already
    @test cm.count == count + 1
    m2 = LK.lookupModule(gd, lk_sym(_DP, :s13am2))
    LK.shareDefinition(LK.lookupProcedure(name, 1, m2).definition)  # another procedure has it still: it is not dropped
    @test LK.autoImport(gd, name, 1, m2, ld) === def
    @test cm.count == count + 1
end

const _T = LK.PL_FA_TRANSPARENT
const _N = LK.PL_FA_NONDETERMINISTIC
const _I = LK.PL_FA_ISO
const _V = LK.PL_FA_VARARGS
_dp_rows(table) = [(e.predicate_name, Int(e.arity), Int(e.flags)) for e in table]

@testset "the registration tables, in upstream's order (pl-proc.c:6316-6339, pl-prof.c:2292-2305)" begin
    @test _dp_rows(LK.PL_predicates_from_proc) == [
        ("\$local_clauses", 2, _V),                    # new in 10.1.21
        ("retractall", 1, _N | _I | _V),
        ("\$set_predicate_attribute", 3, _T | _V),
        ("\$get_predicate_attribute", 3, _T | _V),
        ("\$default_predicate", 2, _T | _V),
        ("meta_predicate", 1, _T | _V),
        ("mode", 1, _T | _V),
        ("\$get_clause_attribute", 3, _V),
        ("retract", 1, _T | _N | _I | _V),
        ("current_predicate", 1, _T | _N | _I | _V),
        ("copy_predicate_clauses", 2, _T | _V),
        ("\$cgc_params", 6, _V),
        ("\$foreign_predicate_source", 2, _T | _V),
        ("\$addr2line", 2, _V),
        ("\$local_definitions", 2, _T | _V)
    ]
    @test _dp_rows(LK.PL_predicates_from_profile) == [
        ("\$profile", 4, _T | _V),
        ("profiler", 2, _V),
        ("\$prof_exact_ok", 1, _V),
        ("\$prof_clock_cost", 1, _V),
        ("reset_profiler", 0, _V),
        ("\$prof_node", 8, _V),
        ("\$prof_sibling_of", 2, _N | _V),
        ("\$prof_procedure_data", 9, _T | _V),
        ("\$prof_procedures", 1, _V),
        ("\$prof_statistics", 9, _V)
    ]
end

@testset "retractall/1 has the supervisor of a non-deterministic foreign predicate (swipl: vm_list(system:retractall(_)))" begin
    gd, ld = _dp_new()
    @test _dp_true(gd, ld, :g_retractall)
    d = LK.isCurrentProcedure(
        LK.sym_key(lk_sym(_DP, :retractall)), 1, LK.MODULE_system(gd)
    ).definition
    @test d.codes == [
        LK.I_FOPENNDET,
        LK.I_FCALLNDETVA,
        LK.code(d.impl_foreign_function),
        LK.I_FEXITNDET,
        LK.I_FREDO
    ]
end
