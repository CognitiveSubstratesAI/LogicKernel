# ORIGINAL: a LIVE differential of the handles of private answer tries (swipl-devel cc3f74fa5, 11.1.0): the handle a goal finds in the delay list,
# as the current node of the dependency graph and at its edges is a thread-local atom, and an enumeration of edges goes on after an atom
# collection took the handles it gave before. PINNED: swipl 11.1.0 (af9e2e7e), two equal runs, 2026-12-25. The swipl on PATH is
# 10.1.20, which has no `'$local_atom'/1`: the live run is done only with a swipl of at least 10.1.21.
#   * Cases run in order in one database: `edges` makes the tables `fixed` reads. The edges are sorted: upstream's order is the one of addresses.
# test/core_lang/test_synb_localtrie_swipl.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the program runs the tabling library, which rides the term layer through the FLI
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_lts(x) = lk_sym(_LT, Symbol(x))

const _LT_PROGRAM = raw"""
:- table lt_p/0, lt_q/0, lt_c/1.
lt_p :- tnot(lt_q).
lt_q :- tnot(lt_p).
lt_c(X) :- lt_m(X), tnot(lt_q).
lt_m(1).
lt_m(2).
:- dynamic([lt_d/1, lt_e/1, lt_g/1], [incremental(true)]).
lt_d(1).
lt_e(1).
lt_g(1).
:- table lt_r/1 as incremental.
lt_r(X) :- lt_s(X).
lt_r(X) :- lt_t(X).
lt_r(X) :- lt_u(X).
:- table lt_s/1 as incremental.
lt_s(X) :- lt_d(X).
:- table lt_t/1 as incremental.
lt_t(X) :- lt_e(X).
:- table lt_u/1 as incremental.
lt_u(X) :- lt_g(X).
lt_loc(T, L) :- ( '$local_atom'(T) -> L = local ; L = shared ).
lt_delay(T+_, plus(L)) :- !, lt_loc(T, L).
lt_delay(T, neg(L)) :- lt_loc(T, L).
lt_delays([], []).
lt_delays([H|T], [A|B]) :- lt_delay(H, A), lt_delays(T, B).
lt_dl(L) :- '$tbl_delay_list'(DL), lt_delays(DL, L).
lt_edge(T, D, L-N) :-
    '$idg_edge'(T, D, E),
    lt_loc(E, L),
    ( current_table(user:V, E) -> functor(V, N, _) ),
    garbage_collect_atoms.
lt_case(ans, L) :- lt_p, !, lt_dl(L).
lt_case(ansc, L) :- lt_c(_), !, lt_dl(L).
lt_case(ansagain, L) :- lt_p, lt_c(2), !, lt_dl(L).
lt_case(table, L) :- current_table(user:lt_p, T), !, lt_loc(T, L).
lt_case(cur, L) :- current_table(user:lt_p, T), '$idg_set_current'(_, T), '$idg_set_current'(Cur, T),
    ( Cur == T -> S = same ; S = other ), lt_loc(Cur, L0), L = r(S, L0).
lt_case(edges, L) :- lt_r(_), current_table(user:lt_r(_), T), !, findall(E, lt_edge(T, _, E), L0), msort(L0, L).
lt_case(fixed, L) :- current_table(user:lt_r(_), T), !, findall(E, lt_edge(T, dependent, E), L0), msort(L0, L).
lt_ask(G, A) :- ( catch(lt_case(G, R), error(E, _), R = raised(E)) -> true ; R = failed ), format(atom(A), '~q', [R]).
"""

const _LT_PINNED = [
    "ans" => "[plus(local)]",                       # T_DELAY of a compiled trie
    "ansc" => "[plus(local)]",
    "ansagain" => "[plus(local),plus(local)]",
    "table" => "local",
    "cur" => "r(same,local)",                       # set_idg_current
    "edges" => "[local-lt_s,local-lt_t,local-lt_u]",
    "fixed" => "[local-lt_s,local-lt_t,local-lt_u]"
]

"The `~q` text of the answer of `case`, run as `lt_ask(case, A)` in the kernel."
function _lt_ask(gd, ld, case::String)::String
    proc = LK.isCurrentProcedure(sym_key(_lts("lt_ask")), 2, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "lt_ask undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, a, _lts(case))
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    ans = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        t = lk_answers(ld, ((a + 1):(a + 1))...)[1]
        kind(t) === SYM ? sym_text(t) : "not an atom"
    else
        rc == LK.PL_S_EXCEPTION ? "exception" : "failed"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return ans
end

"The answers of the `swipl` on PATH, or `nothing` if it has no thread-local atoms."
function _lt_swipl_lines()
    Sys.which("swipl") === nothing && return nothing
    out = mktempdir() do d
        f = joinpath(d, "lt.pl")
        cases = join(first.(_LT_PINNED), ",")
        write(
            f,
            _LT_PROGRAM *
            ":- initialization((( current_prolog_flag(version, V), V >= 100121 " *
            "-> forall(member(G, [" * cases *
            "]), (lt_ask(G, A), write(A), nl)) ; write(old), nl ), halt)).\n"
        )
        read(
            pipeline(addenv(`swipl -q $f`, "LC_ALL" => "C"); stdin=devnull, stderr=devnull),
            String
        )
    end
    lines = String.(split(chomp(out), '\n'; keepempty=false))
    return lines == ["old"] ? nothing : lines
end

@testset "lt: the handles of private answer tries as swipl's" begin
    f = joinpath(mktempdir(), "localtrie.pl")
    write(f, _LT_PROGRAM)
    gd = LK.PL_global_data{_LT}()
    ld = LK.PL_local_data{_LT}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    @testset "lt-$case" for (case, pin) in _LT_PINNED
        @test _lt_ask(gd, ld, case) == pin
    end
    @test ld.tabling.idg_edge_states.live == 0      # every state of '$idg_edge'/3 was given back
    live = _lt_swipl_lines()
    live === nothing || @test live == last.(_LT_PINNED)
end
