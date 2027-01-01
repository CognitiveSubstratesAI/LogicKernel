# ORIGINAL: LK-ONLY - what 24 workloads leave held, beside swipl 11.1.0 (S13HOLD7; swipl-devel af9e2e7e; the nine workloads of S13HOLD5 are row f05
# of test_s13hold3_functor_swipl.jl).
# allow-new-artifact: S13HOLD7, the workloads beside swipl's own counts, asked for by the step's brief
# Each workload runs once with other names, is collected and counted, runs twice more, and is collected and counted again. A row is the number of
# atoms that still have the workload's prefix, then the growth of statistics/2: clauses, erased_clauses, codes, threads, engines, functors, atoms.
# Values: swipl 11.1.0, six runs in this order, all alike. The order is part of the row: a workload may drop what an earlier one left.
# Names and atoms: a few that a stack or the last error term still protects differ from run order to run order (by up to 3), so 3 is allowed.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL - src/pl-atom.jl, src/pl-proc.jl, src/pl-thread.jl, src/pl-rec.jl, src/pl-trie.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _VL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _VL_PROGRAM = raw"""
:- dynamic([v/1, v/2, vq/2]).
:- thread_local(vl/1).
:- table vt/2.
vt(X, Y) :- vt(X, Z), ve(Z, Y).
vt(X, Y) :- ve(X, Y).
ve(X, Y) :- v(X, Y).
v_n(P, I, A) :- atomic_list_concat([P, I], A).
v_do(P, N, A, G) :- forall(between(1, N, I), ( v_n(P, I, A), once(G) )).
v_threads(P) :- findall(T, ( between(1, 3, K), v_n(P, K, Q), atom_concat(Q, x, R), thread_create(v_fill(R), T) ), Ts), forall(member(T, Ts), thread_join(T, true)).
v_fill(P) :- v_do(P, 20, A, ( assertz(v(A)), assertz((v(A, X) :- X = A)), retract(v(A)), retract((v(A, _) :- _)) )).
v_local(P) :- thread_create(v_do(P, 20, A, ( assertz(vl(A)), assertz(vl(f(A))), vl(f(A)), retract(vl(A)) )), T), thread_join(T, true).
v_die(P) :- thread_create(( v_do(P, 20, A, assertz(vl(A))), throw(x) ), T), thread_join(T, S), S = exception(x).
v_consult(P) :- v_do(P, 5, A, ( v_text(A, [1, 2], S), v_load(A, S), unload_file(A) )).
v_reconsult(P) :- v_do(P, 5, A, ( v_text(A, [1, 2, 3], S), v_load(A, S), v_text(A, [2, 4], S2), v_load(A, S2), unload_file(A) )).
v_text(A, L, S) :- findall(C, ( member(I, L), format(string(C), "~w_p(~w~w, X) :- X = ~w_c, atom(X).~n", [A, A, I, A]) ), Cs), atomics_to_string([":- dynamic(v/1).\n"|Cs], S).
v_load(A, S) :- setup_call_cleanup(open_string(S, In), load_files(user:A, [stream(In), silent(true)]), close(In)).
v_record(P) :- v_do(P, 20, A, recordz(s13h7_key, f(A, [A]))), forall(recorded(s13h7_key, _, R), erase(R)).
v_record_keys(P) :- v_do(P, 20, A, ( recordz(A, x, R), erase(R) )).
v_trie(P) :- trie_new(T), v_do(P, 20, A, trie_insert(T, f(A, _), g(A))), forall(( trie_gen(T, f(A, _), _), sub_atom(A, _, 1, 0, '1') ), trie_delete(T, f(A, _), _)), trie_destroy(T).
v_trie_compiled(P) :- trie_new(T), v_do(P, 20, A, trie_insert(T, h(A))), forall(trie_gen_compiled(T, _), true), trie_destroy(T).
v_tables(P) :- v_do(P, 10, A, ( atom_concat(A, z, B), assertz(v(A, B)), assertz(v(B, A)) )), v_n(P, 1, F), forall(vt(F, _), true), abolish_all_tables, retractall(v(_, _)).
v_findall(P) :- catch(findall(A, ( between(1, 20, I), v_n(P, I, A), I >= 20, throw(A) ), _), _, true), catch(findall(A-L, ( between(1, 9, I), v_n(P, I, A), findall(A, ( I < 9 ; throw(A) ), L) ), _), _, true).
v_strings(P) :- v_do(P, 20, A, ( format(string(S), "t(~w, X, X). ", [A]), setup_call_cleanup(open_string(S, In), ( read(In, T), arg(1, T, A) ), close(In)), with_output_to(string(_), print(T)) )).
v_strings_raise(P) :- v_do(P, 20, A, catch(with_output_to(string(_), ( write(A), throw(A) )), _, true)), v_do(P, 20, A, catch(term_to_atom(_, A), _, true)), catch(term_to_atom(_, 'f(s13h7_bad'), _, true).
v_engines(P) :- v_do(P, 10, A, ( engine_create(A-X, member(X, [1, 2]), E), engine_next(E, _), engine_destroy(E) )).
v_engines_end(P) :- v_do(P, 10, A, ( engine_create(A, true, E), engine_next(E, _), \+ engine_next(E, _) )), v_do(P, 10, A, ( engine_create(_, throw(A), E), catch(engine_next(E, _), _, true), catch(engine_destroy(E), _, true) )).
v_global(P) :- v_do(P, 20, A, ( b_setval(s13h7_b, f(A)), nb_setval(s13h7_nb, f(A)) )), nb_setval(s13h7_nb, []), nb_setval(s13h7_b, []).
v_global_keys(P) :- v_do(P, 20, A, nb_setval(A, 1)).
v_attvar(P) :- v_do(P, 20, A, ( put_attr(X, s13h7_attr, A), catch(X = A, _, true), catch(( X = A, true ), _, true) )).
s13h7_attr:attr_unify_hook(A, _) :- throw(hook(A)).
v_freeze(P) :- v_do(P, 20, A, ( freeze(X, throw(A)), freeze(X, assertz(v(A))), catch(X = 1, _, true) )), retractall(v(_)).
v_queue(P) :- v_do(P, 10, A, ( message_queue_create(Q), thread_send_message(Q, m(A)), thread_send_message(Q, n(A)), thread_get_message(Q, n(_)), message_queue_destroy(Q) )).
v_mutex(P) :- v_do(P, 10, A, ( mutex_create(M), catch(with_mutex(M, throw(A)), _, true), mutex_destroy(M), mutex_create(_, [alias(A)]), mutex_destroy(A) )).
v_cleanup(P) :- v_do(P, 20, A, catch(setup_call_cleanup(assertz(v(A)), throw(A), retract(v(A))), _, true)).
v_index(P) :- v_do(P, 40, A, ( assertz(vq(A, f(A))), assertz(vq(x, f(A))) )), v_do(P, 40, A, ( vq(_, f(A)), vq(A, _) )), retractall(vq(_, _)).
v_flag(P) :- v_do(P, 20, A, flag(A, N, N+1)).
v_gc :- garbage_collect, trim_stacks, garbage_collect_clauses, garbage_collect_atoms, garbage_collect_clauses, garbage_collect_atoms.
v_stat(s(C, E, D, T, G, F, A)) :- statistics(clauses, C), statistics(erased_clauses, E), statistics(codes, D), statistics(threads, T), statistics(engines, G), statistics(functors, F), statistics(atoms, A).
v_diff(X, Y, L) :- X =.. [_|Xs], Y =.. [_|Ys], findall(D, ( nth1(I, Xs, A), nth1(I, Ys, B), D is B-A ), L).
v_names(P, N) :- findall(x, ( current_atom(A), atom(A), sub_atom(A, 0, _, _, P) ), L), length(L, N).
v_left(G, [N|L]) :- atomic_list_concat([s13h7, G, '_'], P), Q =.. [G, P], Q0 =.. [G, s13h7_warm], \+ \+ Q0, v_gc, v_stat(S0), \+ \+ Q, \+ \+ Q, v_gc, v_stat(S1), v_diff(S0, S1, L), v_names(P, N).
v_row(G, T) :- v_left(G, L), atomic_list_concat(L, ' ', T).
v_main(Gs) :- forall(member(G, Gs), ( v_row(G, T), writeln(T) )).
"""

# the workload; names left; the growth of clauses, erased_clauses, codes, threads, engines, functors, atoms
const _VL_ROWS = [
    ("v_threads", 1, 0, 0, 0, 0, 0, 0, 0),
    ("v_local", 2, 0, 0, 0, 0, 0, 0, 1),
    ("v_die", 2, 0, 0, 0, 0, 0, 0, 1),
    ("v_consult", 12, 0, 0, 0, 0, 0, 5, 10),
    ("v_reconsult", 12, 0, 0, 0, 0, 0, 5, 10),
    ("v_record", 2, 0, 0, 0, 0, 0, 0, 0),
    ("v_record_keys", 21, 0, 0, 0, 0, 0, 0, 20),
    ("v_trie", 3, 0, 0, 0, 0, 0, 0, 2),
    ("v_trie_compiled", 2, -1, 0, -102, 0, 0, 0, 0),
    ("v_tables", 3, 0, 0, 0, 0, 0, 0, 1),
    ("v_findall", 2, 0, 0, 0, 0, 0, 0, 0),
    ("v_strings", 2, 0, 0, 0, 0, 0, 0, 0),
    ("v_strings_raise", 3, 0, 0, 0, 0, 0, 0, 0),
    ("v_engines", 2, 0, 0, 0, 0, 0, 0, 1),
    ("v_engines_end", 3, 0, 0, 0, 0, 0, 0, 2),
    ("v_global", 1, 0, 0, 0, 0, 0, 0, 0),
    ("v_global_keys", 21, 0, 0, 0, 0, 0, 0, 0),
    ("v_attvar", 2, 0, 0, 0, 0, 0, 0, 0),
    ("v_freeze", 3, 0, 0, 0, 0, 0, 0, 0),
    ("v_queue", 1, 0, 0, 0, 0, 0, 0, 0),
    ("v_mutex", 2, 0, 0, 0, 0, 0, 0, 1),
    ("v_cleanup", 3, 0, 0, 0, 0, 0, 0, 2),
    # SYNC: 11.1.3 cbac036f6: retract updates the deep indexes, which held the erased clauses (11.1.0: 41, 80, 80, 560, 0, 0, 0, 21)
    ("v_index", 3, 0, 0, 0, 0, 0, 0, 0),
    ("v_flag", 21, 0, 0, 0, 0, 0, 0, 20)
]

@testset "what a workload leaves held, as swipl 11.1.0 (v_index: 11.1.3)" begin
    f = joinpath(realpath(mktempdir()), "s13hold7_left.pl")
    write(f, _VL_PROGRAM)
    gd = LK.PL_global_data{_VL}()
    ld = LK.PL_local_data{_VL}(gd)
    ld.GD = gd
    @test LK.load_file!(gd, ld, f)[1] === :ok
    @testset "$(row[1])" for row in _VL_ROWS
        goal = LK.mk_expr(
            _VL,
            _VL[lk_sym(_VL, :v_row), lk_sym(_VL, Symbol(row[1])), lk_var(_VL, UInt64(1))]
        )
        a = only(LK.query_answers(ld, goal; limit=1))
        left = parse.(Int, split(LK.sym_text(LK.child(a, 3))))
        @test length(left) == 8
        if row[1] == "v_trie_compiled"      # the clause of the first run's trie is there at the first count, or is not
            @test left[2:7] in ([-1, 0, -102, 0, 0, 0], zeros(Int, 6))
        else
            @test left[2:7] == collect(row[3:8])
        end
        @test abs(left[1] - row[2]) <= 3
        @test abs(left[8] - row[9]) <= 3
    end
    if get(ENV, "LOGICKERNEL_NO_SWIPL", "") != "1" && Sys.which("swipl") !== nothing
        @testset "live: swipl answers the same" begin
            goal = string("v_main([", join(first.(_VL_ROWS), ","), "]),halt")
            out = read(
                pipeline(
                    `$(Sys.which("swipl")) -q -f none -F none -g $goal $f`; stdin=devnull
                ),
                String
            )
            lines = [parse.(Int, split(l)) for l in split(chomp(out), '\n')]
            # the live swipl is 11.1.0: its answer for v_index, before upstream's cbac036f6
            want = [
                r[1] == "v_index" ? [80, 80, 560, 0, 0, 0] : collect(r[3:8]) for
                r in _VL_ROWS
            ]
            @test [l[2:7] for l in lines] == want
        end
    end
end
