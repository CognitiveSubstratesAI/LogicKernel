# ORIGINAL: the rows of S13SYNC, changes of swipl-devel between 10.1.20 and 11.1.0 that had not been ported: pl-prof.c 5cb4b79f8 and
# e1347f87a (the pm rows). The expected values are swipl 11.1.0's (af9e2e7e); 10.1.20 has no such predicates or answers otherwise, so they
# are written here and not compared live. A row that says so reads the kernel's own data, from the C.
# test/core_lang/test_s13sync.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the profiler, the compiler and the collector run on every term layer: src/pl-prof.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SY = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _sy_new(text::String)
    gd = LK.PL_global_data{_SY}()
    ld = LK.PL_local_data{_SY}(gd)
    f = joinpath(mktempdir(), "s13sync.pl")
    write(f, text)
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("load failed")
    return gd, ld
end

"The outcome of `name/0`: `:yes`, `:no` or `:exception`."
function _sy_run(gd, ld, name::Symbol)::Symbol
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_SY, name)), 0, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    flags = LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS
    qid = LK.PL_open_query(gd, ld, nothing, flags, proc, LK.PL_new_term_refs(ld, 1))
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    rc == LK.PL_S_EXCEPTION && return :exception
    return rc == LK.PL_S_FALSE ? :no : :yes
end

const _SY_PROF = raw"""
mk(0, []) :- !.
mk(N, [f(N)|T]) :- N1 is N-1, mk(N1, T).
q1 :- mk(100, _).
p1 :- \+ \+ q1.
p2 :- q1, q1.
p3 :- ( q1, fail ; true ).
gc :- q1, '$garbage_collect'(default).
r(X) :- X = f(a,b,c,d,e,f,g,h,i,j), X == z.
p9 :- r(_), !.
p9.
run(G) :- '$profile'(G, exact_walltime, true, 200).
mem(PI, M) :- '$prof_procedure_data'(PI, _, _, _, _, _, _, _, M).
stat(M) :- '$prof_statistics'(_, _, _, _, _, _, _, _, M).
pm1 :- run(p1), mem(p1/0, A), mem(q1/0, B), mem(mk/2, C), stat(S),
    A-B-C-S == mem(0,4000,4000,0)-mem(0,4000,0,0)-mem(4000,0,0,0)-mem(4000,4000,0,0).
pm2 :- run(p2), mem(p2/0, A), mem(q1/0, B), mem(mk/2, C), stat(S),
    A-B-C-S == mem(0,8000,0,0)-mem(0,8000,0,0)-mem(8000,0,0,0)-mem(8000,0,0,0).
pm3 :- run(p3), mem(p3/0, A), mem(q1/0, B), mem(mk/2, C), stat(S),
    A-B-C-S == mem(0,4000,4000,0)-mem(0,4000,0,0)-mem(4000,0,0,0)-mem(4000,4000,0,0).
pm4 :- run(p3), '$prof_procedure_data'(p3/0, _, _, _, _, _, [Caller], [Callee], _),
    Caller = node(_, 0, _, _, 1, _, 1, A), Callee = node(user:q1/0, 0, _, _, 1, 0, 1, B),
    A-B == mem(0,4000,4000,0)-mem(0,4000,0,0).
pm5 :- run(p3), '$prof_procedures'(L), msort(L, S),
    S == [system:'$c_call_prolog'/0, user:mk/2, user:p3/0, user:q1/0].
pm6 :- run(gc), stat(mem(A, _, R, C)), A >= 4000, R > 0, C == 1.
pm7 :- run(p3), reset_profiler, stat(S), '$prof_procedures'(L), S-L == mem(0,0,0,0)-[].
pm8 :- run(p3), \+ catch('$prof_statistics'(_, _, _, _, _, _, _, _), error(existence_error(_, _), _), fail).
pm10 :- run(p9), mem(p9/0, A), mem(r/1, B), stat(S),
    A-B-S == mem(0,88,88,0)-mem(88,0,0,0)-mem(88,88,0,0).
"""

@testset "pm1-pm8, pm10 the global stack of a profile, and its procedures" begin
    for name in (:pm1, :pm2, :pm3, :pm4, :pm5, :pm6, :pm7, :pm8, :pm10)
        gd, ld = _sy_new(_SY_PROF)
        @test (name, _sy_run(gd, ld, name)) === (name, :yes)
    end
end

@testset "pm9 a nested node: the outer node's siblings hold its memory (sum_node; the kernel's own data)" begin
    gd, ld = _sy_new("p.\n")
    defof(name) = LK.lookupProcedure(lk_sym(_SY, name), 1, LK.MODULE_user(gd)).definition
    pf, pg = defof(:sypf), defof(:sypg)
    a, b, c, d = (LK.new_call_node!(ld, h, LK.PROF_TYPE_DEFAULT) for h in (pf, pg, pf, pg))
    na, nb, nc, nd = (LK.prof_node_at(ld, i) for i in (a, b, c, d))
    # a: pf -> b: pg -> c: pf, and d: pg beside b
    na.siblings, nb.parent, nb.siblings, nb.next, nc.parent, nd.parent = b, a, c, d, b, a
    na.ticks, nb.ticks, nc.ticks, nd.ticks = 1, 2, 4, 8
    na.mem, nb.mem = LK.prof_mem(10, 1), LK.prof_mem(20, 2)
    nc.mem, nd.mem = LK.prof_mem(40, 4), LK.prof_mem(80, 8)
    ld.profile.roots = a
    LK.collectSiblingsTime(ld)
    @test (na.sibling_ticks, nb.sibling_ticks, nc.sibling_ticks) == (14, 4, 0)
    @test na.sibling_mem === LK.prof_mem(140, 14) && nb.sibling_mem === LK.prof_mem(40, 4)
    @test nc.sibling_mem === LK.prof_mem(0, 0) && nd.sibling_mem === LK.prof_mem(0, 0)
    ld.profile.sum_ok = false
    LK.collectSiblingsTime(ld)                          # a second walk starts from 0
    @test na.sibling_mem === LK.prof_mem(140, 14) && na.sibling_ticks == 14

    idx = LK.get_prof_index(ld)
    @test [(o.node, o.seen) for o in idx.table[pf].occurrences] == [(na, 0), (nc, 1)]   # depth first
    @test [(o.node, o.seen) for o in idx.table[pg].occurrences] == [(nb, 0), (nd, 0)]
    s = LK.node_sum{_SY}()
    for o in idx.table[pf].occurrences
        LK.sum_node(ld, o.node, s, o.seen)
    end
    @test (s.ticks, s.sibling_ticks) == (5, 10)
    @test s.mem === LK.prof_mem(50, 5) && s.sibling_mem === LK.prof_mem(100, 10)
    e = LK.new_call_node!(ld, pg, LK.PROF_TYPE_DEFAULT)     # a new node: a new index
    LK.prof_node_at(ld, e).parent = d
    nd.siblings = e
    idx2 = LK.get_prof_index(ld)
    @test idx2 !== idx && [o.seen for o in idx2.table[pg].occurrences] == [0, 0, 1]
    LK.freeProfileData(ld)
    @test ld.profile.index === nothing
end

# pl-wam.c PL_next_solution, the retry (e285ef049): asked of swipl 11.1.0 through its C interface (10.1.20 answers '$c_call_prolog'/0)
@testset "ef1 a query retried in its own frame: the error of a last call names the called predicate" begin
    gd, ld = _sy_new("e(X) :- ( X = 1 ; atom_length(_, X) ).\n")
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_SY, :e)), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, a)
    @test LK.PL_next_solution(gd, ld, qid) != 0
    @test LK.PL_next_solution(gd, ld, qid) == 0
    ex = LK.PL_exception(ld, qid)
    @test ex != 0
    t = LK.PL_new_term_refs(ld, 3)              # error(_, context(system:atom_length/2, _))
    @test LK._PL_get_arg(ld, 2, ex, t)
    @test LK._PL_get_arg(ld, 1, t, t + 1)
    @test LK._PL_get_arg(ld, 2, t + 1, t + 2)
    @test LK.PL_get_name_arity(ld, t + 2)[2] == 2           # Name/Arity
    name = LK.PL_new_term_ref(ld)
    @test LK._PL_get_arg(ld, 1, t + 2, name)
    @test sym_text(something(LK.PL_get_atom(ld, name))) == "atom_length"
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
end

# pl-vmi.c depart_alerted (6fd5dd28f), pl-gc.c walk_and_mark (dc03437b9), pl-vmi.c A_ROUNDTOWARDS_V (bbaf09afc): every row answers yes in
# swipl 11.1.0; un1 and gr1 fail in 10.1.20, gr2 stops it.
const _SY_UNDO = raw"""
:- dynamic u/1.
u(1). u(2).
un1 :- clause(u(1), true, R), ( undo(erase(R)), fail ; u(X), !, X == 2 ).
un2 :- clause(u(2), true, R), ( undo(assertz(u(3))), erase(R), fail ; findall(X, u(X), L), L == [3] ).
gr1(A) :- A is 1 rdiv 3, '$garbage_collect'(default), rational(A).
gr1 :- gr1(A), A =:= 1 rdiv 3.
:- set_prolog_flag(optimise, true).
gr2a(X) :- L = [M], sm(L), '$garbage_collect'(default), X is roundtoward(1/3.0, M).
sm([to_positive]).
gr2 :- gr2a(X), X =:= roundtoward(1/3.0, to_positive), X > 1/3.0.
rr(M) :- X is roundtoward(1/3.0, M), X > 0.
rm(M, E) :- catch(rr(M), error(E, _), true).
rm1 :- rm(_, E), E == instantiation_error.
rm2 :- rm(foo, E), E == domain_error(round, foo).
rm3 :- rm(1, E), E == type_error(atom, 1).
rm4 :- rm(foo, _), rm(1, _), rr(to_nearest), Y is 1/3.0, Y =:= roundtoward(1/3.0, to_nearest).
"""

@testset "un, gr, rm: undo and the generation, the collector's walk, a rounding mode that is none" begin
    gd, ld = _sy_new(_SY_UNDO)
    for name in (:un1, :un2, :gr1, :gr2, :rm1, :rm2, :rm3, :rm4)
        @test (name, _sy_run(gd, ld, name)) === (name, :yes)
    end
end

# pl-gc.c checkGCWalk (125e232fd): upstream's debug builds run it at startup
@testset "gw the walk marks or clears every variable operand of every instruction (checkGCWalk)" begin
    gd = LK.PL_global_data{_SY}()
    ignored = (
        :S_MQUAL, :S_LMQUAL, :L_VAR, :L_VOID, :L_ATOM, :L_NIL, :L_SMALLINT, :L_SMALLINTW
    )  # gc_walk_ignored
    missed = String[]
    nchecked = 0
    for op in 0:(LK.I_HIGHEST - 1)
        ci = LK.codeTable(LK.code(op))
        at = ci.argtype[1:min(ci.arguments, 4)]
        has_var = any(a -> a == LK.CA1_VAR || a == LK.CA1_FVAR, at)
        (ci.name in ignored || !has_var || LK.CA1_JUMP in at) && continue
        nchecked += 1
        codes = LK.code[LK.code(op)]
        for i in eachindex(at)
            isvar = at[i] == LK.CA1_VAR || at[i] == LK.CA1_FVAR
            push!(codes, isvar ? LK.VAROFFSET(i - 1) : LK.code(1))
        end
        push!(codes, LK.I_EXIT)
        state = LK.walk_state(0, falses(8), falses(8))
        LK.walk_and_mark(gd, state, codes, 1, LK.I_EXIT)
        for i in eachindex(at)
            ok =
                if at[i] == LK.CA1_VAR
                    state.active[i]
                elseif at[i] == LK.CA1_FVAR
                    state.active[i] || state.clear[i]
                else
                    true
                end
            ok || push!(missed, "$(ci.name)/$i")
        end
    end
    @test nchecked > 40
    @test missed == String[]
end
