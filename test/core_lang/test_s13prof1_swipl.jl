# ORIGINAL: S13PROF1's profiler hooks (garbageCollect, pl-gc.c:4459-4462 and 4532-4535; freePrologThread, pl-thread.c:783-790; PL_cleanup,
# pl-init.c:1984-1987) and foreign profile types (PL_register_profile_type, PL_prof_call, PL_prof_exit, pl-prof.c:1847-1885) at swipl-devel
# 18168e629eab. The collection rows are swipl 10.1.20's own answers (the program below, consulted in swipl, gives `ok` for t1, t2, t3). The
# foreign types are a C interface no Prolog text reaches: those rows are written from the C text, with the line in a comment. NOT RUN when
# written (edit-only step).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_ptcodes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
# a term as text: atoms, integers, variables and compounds, enough for the rows' answers
function _ptenc(t::T)::String where {T}
    k = kind(t)
    k === VAR && return "V"
    k === SYM && return is_nil(t) ? "nil" : "a" * _ptcodes(sym_text(t))
    k === GND && return "i$(lk_value(t))"
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _ptcodes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_ptenc(child(t, i)) for i in 2:nchildren(t)], ",") * ")"
end

const _PT_PROGRAM = raw"""
gc0 :- garbage_collect.
name_of(_:P, P) :- !.
name_of(P, P).
refs([], []).
refs([node(H,_,_,_,C,Rd,E,_)|T], [n(N,C,Rd,E)|T2]) :- name_of(H, N), refs(T, T2).
data(Ports, d(C,Rd,E,Cs,Callees)) :-
    '$profile'(gc0, exact_walltime, Ports, 200),
    '$prof_procedure_data'(system:'$garbage_collect'/1, _, _, C, Rd, E, Callers, Callees, _),
    refs(Callers, Cs).
expect(true, d(1,0,1,[n('<recursive>',1,0,0),n(garbage_collect/0,1,0,1)],[])).
expect(classic, d(1,0,1,[n('<recursive>',1,0,0),n(garbage_collect/0,1,0,1)],[])).
expect(false, d(1,0,0,[n('<recursive>',1,0,0),n(garbage_collect/0,1,0,0)],[])).
row(Ports, R) :- data(Ports, D), ( expect(Ports, D) -> R = ok ; R = D ).
t1(R) :- row(true, R).
t2(R) :- row(classic, R).
t3(R) :- row(false, R).
% the redo count of a node without ports is 0 + 0 - calls, an unsigned number in C (pl-prof.c:1070)
rd(N, R) :- '$prof_node'(N, _, _, R, _, _, _, _).
rd(N, R) :- '$prof_sibling_of'(C, N), rd(C, R).
big(R) :- '$profile'(gc0, exact_walltime, false, 200), '$prof_sibling_of'(N, -), rd(N, R), R > 1000.
t4(R) :- ( big(X) -> ( X =:= 18446744073709551615 -> R = ok ; R = X ) ; R = none ).
"""

# the first answer of `name(R)`, as text
function _ptquery(::Type{T}, gd, ld, name::String)::String where {T}
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, Symbol(name))), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        _ptenc(lk_answers(ld, (a:a)...)[1])
    elseif rc == LK.PL_S_EXCEPTION
        "exception"
    else
        "false"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

@testset "S13PROF1: a collection is a call of system:'\$garbage_collect'/1 in the profile (ports true, classic, false)" begin
    T = _PT
    mktempdir() do d
        f = joinpath(d, "s13prof1.pl")
        write(f, _PT_PROGRAM)
        for name in ("t1", "t2", "t3", "t4")    # ports true, classic, false; t4: the unsigned redo count (swipl 10.1.20: ok)
            gd = LK.PL_global_data{T}()
            ld = LK.PL_local_data{T}(gd)
            st, _ = LK.load_file!(gd, ld, f)
            @test st === :ok
            @test _ptquery(T, gd, ld, name) == "a" * _ptcodes("ok")
        end
    end
end

function _ptenv(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    ld.GD = gd
    return gd, ld
end

_ptdef(::Type{T}, gd, name::String) where {T} =
    LK.lookupProcedure(lk_sym(T, Symbol(name)), 0, LK.MODULE_user(gd)).definition

_ptnode(ld, i::Int) = LK.prof_node_at(ld, i)

const _PT_ACTIVATED = Bool[]
_pt_activate(active::Bool)::Cvoid = (push!(_PT_ACTIVATED, active); nothing)

# pl-prof.c activateProfiler: each registered profile type with an `activate` function is told the new state
@testset "S13PROF1: activateProfiler calls the `activate` function of each registered profile type" begin
    gd, ld = _ptenv(_PT)
    empty!(_PT_ACTIVATED)
    told = LK.PL_prof_type_t(
        C_NULL, C_NULL, @cfunction(_pt_activate, Cvoid, (Bool,)), C_NULL
    )
    @test LK.PL_register_profile_type(ld, LK.PL_prof_type_t(C_NULL, C_NULL, C_NULL, C_NULL))
    @test LK.PL_register_profile_type(ld, told)
    @test LK.activateProfiler(ld, LK.PROF_WALL_EXACT)
    @test _PT_ACTIVATED == [true]
    @test LK.activateProfiler(ld, LK.PROF_INACTIVE)
    @test _PT_ACTIVATED == [true, false]
end

# pl-gc.c:4459-4462 (profCall) and 4532-4535 (profExit): without a '$garbage_collect'/1 frame around the collection, so the exit is
# seen: the current node is the caller's again.
@testset "S13PROF1: garbageCollect calls and exits its node; no node while the profiler is inactive" begin
    T = _PT
    gd, ld = _ptenv(T)
    fid = LK.PL_open_foreign_frame(ld)
    gcdef =
        LK.lookupProcedure(
            lk_sym(T, Symbol("\$garbage_collect")), 1, LK.MODULE_system(gd)
        ).definition

    # inactive: no node
    @test ld.profile.active == LK.PROF_INACTIVE
    @test LK.garbageCollect(ld, Int(LK.GC_USER)) == LK.BOOLEX_TRUE
    @test ld.profile.roots == 0 && ld.profile.nodes == 0

    @test LK.activateProfiler(ld, LK.PROF_WALL_EXACT)
    ld.profile.ports_control = LK.PROFC_TRUE
    root = LK.profCall(ld, _ptdef(T, gd, "s13caller"))
    @test LK.garbageCollect(ld, Int(LK.GC_USER)) == LK.BOOLEX_TRUE
    @test ld.profile.current == root
    s = _ptnode(ld, root).siblings
    @test s != 0
    if s != 0
        n = _ptnode(ld, s)
        @test n.handle === gcdef
        @test n.calls == 1 && n.exits == 1 && n.parent == root && n.next == 0
    end
    LK.stopProfiler(ld)
    LK.resetProfiler(ld)
    LK.PL_close_foreign_frame(ld, fid)
end

# run `f` with the calling task's engine slot empty, and empty again after it
function _ptclean(f)
    LK.TLD_set_LD(nothing)
    try
        return f()
    finally
        LK.TLD_set_LD(nothing)
    end
end

# pl-thread.c:783-790. SYNC 11.0.4: 79a3eb92a: the exit frees the call tree too and gives procedure GC back.
@testset "S13PROF1: a thread that exits stops its profiler" begin
    T = _PT
    _ptclean() do
        gd, ld = _ptenv(T)
        LK.TLD_set_LD(nothing)                                  # `_ptenv` made this task the main thread
        @test LK.PL_thread_attach_engine(ld) >= 0
        e = LK.GLOBAL_LD()
        @test LK.activateProfiler(e, LK.PROF_WALL_EXACT)
        LK.profCall(e, _ptdef(T, gd, "s13thread"))
        @test gd.profile.thread === e
        @test LK.PL_thread_destroy_engine()
        @test e.profile.active == LK.PROF_INACTIVE
        @test gd.profile.thread === nothing
        @test e.profile.nodes == 0 && !e.profile.gc_disabled
        @test (@atomic gd.modules.gc_sync.procedures_disabled) == 0
    end
end

# pl-thread.c:783: `if ( ld->profile.active )`; an engine that was not profiled leaves the other thread's profile running
@testset "S13PROF1: the exit of a thread that is not profiled leaves the profiled one running" begin
    T = _PT
    _ptclean() do
        gd, ld = _ptenv(T)
        LK.TLD_set_LD(nothing)                                  # `_ptenv` made this task the main thread
        @test LK.activateProfiler(ld, LK.PROF_WALL_EXACT)
        @test LK.PL_thread_attach_engine(ld) >= 0
        @test LK.PL_thread_destroy_engine()
        @test ld.profile.active == LK.PROF_WALL_EXACT
        @test gd.profile.thread === ld
        LK.stopProfiler(ld)
        @test ld.profile.active == LK.PROF_INACTIVE
    end
end

# pl-init.c:1984-1987: stopProfiler(), resetProfiler()
@testset "S13PROF1: PL_cleanup stops the profiler and frees the call tree" begin
    T = _PT
    gd, ld = _ptenv(T)
    gd.halt_exit = false
    @test LK.activateProfiler(ld, LK.PROF_WALL_EXACT)
    LK.profCall(ld, _ptdef(T, gd, "s13halt"))
    @test ld.profile.nodes == 1
    @test LK.PL_cleanup(gd, ld, 0 | LK.PL_CLEANUP_NO_CANCEL) == LK.PL_CLEANUP_SUCCESS
    @test ld.profile.active == LK.PROF_INACTIVE
    @test ld.profile.roots == 0 && ld.profile.nodes == 0
    @test gd.profile.thread === nothing
end

# `GD->profile.thread` is the thread stopProfiler stops, so the clean-up of one engine stops another's profile
@testset "S13PROF1: PL_cleanup stops the profile of another engine" begin
    T = _PT
    _ptclean() do
        gd, ld = _ptenv(T)
        LK.TLD_set_LD(nothing)                                  # `_ptenv` made this task the main thread
        gd.halt_exit = false
        e = LK.PL_create_engine(ld)
        @test e !== nothing
        @test LK.activateProfiler(e, LK.PROF_WALL_EXACT)
        # `e` is an attached thread that runs nothing (PL_create_engine does not set is_engine): exitPrologThreads
        # signals it, waits the grace time and gives up (pl-thread.c:1190-1214, :1378), so the memory is not
        # reclaimed and the answer is PL_CLEANUP_FAILED (pl-init.c:1989, :2099)
        @test LK.PL_cleanup(gd, ld, 0 | LK.PL_CLEANUP_NO_CANCEL) == LK.PL_CLEANUP_FAILED
        @test e.profile.active == LK.PROF_INACTIVE
        @test gd.profile.thread === nothing
    end
end

# A foreign profile type (SWI-Prolog.h PL_prof_type_t). Its handles are the small integers below; `unify` writes the handle h as the
# integer 1000+h, so the answer of a registered type differs from the pointer an unregistered type is written as; `get` reads it back.
const _PT_LD = Ref{Union{Nothing, LK.PL_local_data{_PT}}}(nothing)
const _PT_ACTIVATED = Bool[]
const _PT_RELEASED = Int[]

function _pt_unify(t::LK.term_t, h::Ptr{Cvoid})::Bool
    return LK.PL_unify_int64(_PT_LD[]::LK.PL_local_data{_PT}, t, Int(UInt(h)) + 1000)
end
function _pt_get(t::LK.term_t, out::Ptr{Ptr{Cvoid}})::Bool
    v = LK.PL_get_long(_PT_LD[]::LK.PL_local_data{_PT}, t)
    (v === nothing || v < 1000) && return false
    unsafe_store!(out, Ptr{Cvoid}(UInt(v - 1000)))
    return true
end
_pt_activate(active::Bool)::Cvoid = (push!(_PT_ACTIVATED, active); nothing)
_pt_release(h::Ptr{Cvoid})::Cvoid = (push!(_PT_RELEASED, Int(UInt(h))); nothing)

_pt_type() = LK.PL_prof_type_t(
    @cfunction(_pt_unify, Bool, (LK.term_t, Ptr{Cvoid})),
    @cfunction(_pt_get, Bool, (LK.term_t, Ptr{Ptr{Cvoid}})),
    @cfunction(_pt_activate, Cvoid, (Bool,)),
    @cfunction(_pt_release, Cvoid, (Ptr{Cvoid},))
)

_pth(i::Int) = Ptr{Cvoid}(UInt(i))

function _pt_foreign_env()
    gd, ld = _ptenv(_PT)
    _PT_LD[] = ld
    empty!(_PT_ACTIVATED)
    empty!(_PT_RELEASED)
    fid = LK.PL_open_foreign_frame(ld)
    return gd, ld, fid
end

# pl-prof.c:1847-1861: a type already there is not added again; a new one takes the first free slot and gets PROFTYPE_MAGIC
@testset "S13PROF1: PL_register_profile_type registers once; there are 10 slots, the first the default type" begin
    gd, ld, fid = _pt_foreign_env()
    types = gd.profile.types
    @test length(types) == LK.MAX_PROF_TYPES == 10
    d = types[LK.PROF_TYPE_DEFAULT]
    @test d !== nothing && d.builtin && d.magic == LK.PROFTYPE_MAGIC
    @test count(!isnothing, types) == 1

    ty = _pt_type()
    @test ty.magic == 0
    @test LK.PL_register_profile_type(ld, ty)
    @test ty.magic == LK.PROFTYPE_MAGIC && types[2] === ty
    @test LK.PL_register_profile_type(ld, ty)
    @test count(!isnothing, types) == 2 && types[3] === nothing

    more = [_pt_type() for _ in 1:8]
    @test all(t -> LK.PL_register_profile_type(ld, t), more)
    @test count(!isnothing, types) == 10
    @test LK.PL_register_profile_type(ld, ty)                   # a full table still knows it
    @test_throws AssertionError LK.PL_register_profile_type(ld, _pt_type())     # assert(0), pl-prof.c:1860
    @test length(types) == 10
    LK.PL_close_foreign_frame(ld, fid)
end

# pl-prof.c:1047-1055 (unify_node_id), and PL_prof_call (1866-1871), the activate functions and the release of a child
@testset "S13PROF1: a registered type's unify, get, activate and release are called" begin
    T = _PT
    gd, ld, fid = _pt_foreign_env()
    ty = _pt_type()
    LK.PL_register_profile_type(ld, ty)

    @test LK.activateProfiler(ld, LK.PROF_WALL_EXACT)
    LK.activateProfiler(ld, LK.PROF_INACTIVE)
    @test _PT_ACTIVATED == [true, false]

    root = LK.PL_prof_call(ld, _pth(5), ty)
    child = LK.PL_prof_call(ld, _pth(42), ty)
    @test root != 0 && child != root && _ptnode(ld, child).parent == root
    @test _ptnode(ld, child).type == 2 && _ptnode(ld, child).handle === _pth(42)
    # the same handle again is a straight recursion
    @test LK.PL_prof_call(ld, _pth(42), ty) == child
    @test _ptnode(ld, child).recur == 1

    t = LK.PL_new_term_ref(ld)
    @test LK.unify_node_id(gd, ld, t, _ptnode(ld, child))
    @test LK.PL_get_long(ld, t) == 1042

    a = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_int64(ld, a, 1042)
    @test LK.get_handle(gd, ld, a) === _pth(42)
    b = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_atom(ld, b, lk_sym(T, :s13none))
    @test LK.get_handle(gd, ld, b) === nothing

    # freeProfileNode releases the handles of the children (pl-prof.c:1925), not of a root
    LK.freeProfileData(ld)
    @test _PT_RELEASED == [42]
    LK.PL_close_foreign_frame(ld, fid)
end

# pl-prof.c:1047-1055: a type whose magic is not set writes its handle as a pointer
@testset "S13PROF1: the handle of a type that was never registered is written as an integer" begin
    gd, ld, fid = _pt_foreign_env()
    ty = _pt_type()
    n1 = LK.PL_prof_call(ld, _pth(77), ty)
    @test _ptnode(ld, n1).type == LK.MAX_PROF_TYPES + 1
    @test ty.magic == 0
    n2 = LK.PL_prof_call(ld, _pth(78), ty)
    @test _ptnode(ld, n2).type == LK.MAX_PROF_TYPES + 1
    @test length(gd.profile.types) == LK.MAX_PROF_TYPES + 1
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_node_id(gd, ld, t, _ptnode(ld, n1))
    @test LK.PL_get_long(ld, t) == 77
    LK.resetProfiler(ld)
    LK.PL_close_foreign_frame(ld, fid)
end

# pl-prof.c:1291-1300 (unify_relatives): the handles (Definition)0 and (Definition)1 are DEF_SPONTANEOUS and DEF_RECURSIVE, whatever
# the type that made them
@testset "S13PROF1: the foreign handles 0 and 1 are listed as <spontaneous> and <recursive>" begin
    T = _PT
    gd, ld, fid = _pt_foreign_env()
    ty = _pt_type()
    LK.PL_register_profile_type(ld, ty)
    for (parent, shown, other) in
        ((0, "<spontaneous>", "<recursive>"), (1, "<recursive>", "<spontaneous>"))
        LK.resetProfiler(ld)
        LK.PL_prof_call(ld, _pth(parent), ty)
        child = LK.PL_prof_call(ld, _pth(42), ty)
        sum = LK.node_sum{T}()
        os = LK.get_prof_index(ld).table[_pth(42)].occurrences
        @test length(os) == 1 && os[1].seen == 0
        LK.sum_node(ld, os[1].node, sum, 0)
        @test length(sum.callers) == 1
        l = LK.PL_new_term_ref(ld)
        @test LK.unify_relatives(gd, ld, l, sum.callers)
        s = _ptenc(lk_answers(ld, (l:l)...)[1])
        @test occursin("a" * _ptcodes(shown), s)
        @test !occursin("a" * _ptcodes(other), s)
        @test child != 0
    end
    LK.resetProfiler(ld)
    LK.PL_close_foreign_frame(ld, fid)
end

# pl-prof.c:1873-1879: PL_prof_exit resumes the parent of the node. A freed node is ignored (DIVERGES: the C reads the freed node).
@testset "S13PROF1: PL_prof_exit returns to the parent; a freed node is ignored" begin
    gd, ld, fid = _pt_foreign_env()
    ty = _pt_type()
    LK.PL_register_profile_type(ld, ty)
    ld.profile.ports_control = LK.PROFC_TRUE
    root = LK.PL_prof_call(ld, _pth(5), ty)
    child = LK.PL_prof_call(ld, _pth(42), ty)
    @test LK.PL_prof_exit(ld, child) === nothing
    @test ld.profile.current == root
    @test _ptnode(ld, child).exits == 1 && _ptnode(ld, root).exits == 0

    LK.resetProfiler(ld)                                # the profile was reset inside the foreign call
    @test LK.PL_prof_exit(ld, child) === nothing
    @test ld.profile.current == 0 && ld.profile.nodes == 0
    # a freed node while another tree is being built: the current node stays
    other = LK.PL_prof_call(ld, _pth(9), ty)
    @test LK.PL_prof_exit(ld, other + 5) === nothing
    @test ld.profile.current == other
    LK.resetProfiler(ld)
    LK.PL_close_foreign_frame(ld, fid)
end
