# ORIGINAL: a LIVE differential of the text atoms of 11.1.0 that belong to one thread (pl-text.c `unify_text`, pl-read.c `get_token`, pl-atom.c): which
# built-ins answer a local atom, which data makes it a shared one, and that no holder loses the text when its thread sweeps its local atoms.
# PINNED: swipl 11.1.0 (af9e2e7e), two equal runs, 2026-12-25. The swipl on PATH is 10.1.20, which has no `'$local_atom'/1`: the live run is done
# only with a swipl of at least 11.1.0.
#   * Cases run in order in one database; each uses its own texts. A row `a-b` has the state before and after the goal that stores the atom.
#   * `live_*`: by how much 200 new texts raise the number of live local atoms: a text that is shared at once does not count (`promoted_atom`).
#   * `*_sweep`: 5,000 more texts make the thread sweep; the atom is held by a stack, a findall bag, a clause, a message or a global variable.
# test/core_lang/test_s13pin11_localtext_swipl.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the program runs library predicates, which ride the term layer through the FLI
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P11 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_p11s(x) = lk_sym(_P11, Symbol(x))

const _P11_PROGRAM = raw"""
:- dynamic([p11_f/1, p11_g/1]).
p11_loc(A, L) :- ( '$local_atom'(A) -> L = local ; L = shared ).
p11_n(I, A) :- atom_concat(p11_, I, A).
p11_two(A, G, L1-L2) :- p11_loc(A, L1), call(G), p11_loc(A, L2).
p11_live(G, D) :- '$local_atoms'(live, L0), forall(between(1, 200, I), call(G, I)), '$local_atoms'(live, L1), D is L1-L0.
p11_lf(P, I) :- atom_concat(P, I, A), functor(_, A, 1).
p11_lk(P, I) :- atom_concat(P, I, A), flag(A, _, 1).
p11_lr(P, I) :- atom_concat(P, I, A), recordz(A, x).
p11_lm(P, I) :- atom_concat(P, I, A), mutex_create(_, [alias(A)]).
p11_lp(P, I) :- atom_concat(P, I, _).
p11_churn(P) :- forall(between(1, 5000, I), atom_concat(P, I, _)).
p11_c(concat, L) :- p11_n(1, A), p11_loc(A, L).
p11_c(sub_atom, L) :- p11_n(34, S), sub_atom(S, 1, _, 0, A), p11_loc(A, L).
p11_c(upcase, L) :- p11_n(4, S), upcase_atom(S, A), p11_loc(A, L).
p11_c(format, L) :- format(atom(A), "p11~w", [five]), p11_loc(A, L).
p11_c(term_to_atom, L) :- term_to_atom(p11(6), A), p11_loc(A, L).
p11_c(read, L) :- term_string(A, "p11_read"), p11_loc(A, L).
p11_c(read_quoted, L) :- term_string(A, "'p11 quoted'"), p11_loc(A, L).
p11_c(read_functor, L) :- term_string(T, "p11_f(x)"), functor(T, A, _), p11_loc(A, L).
p11_c(var_names, L) :- term_string(_, "f(P11V)", [variable_names([A=_])]), p11_loc(A, L).
p11_c(assert, L) :- p11_n(7, A), p11_two(A, assertz(p11_f(A)), L).
p11_c(assert_head, L) :- p11_n(8, A), H =.. [A, x], p11_two(A, assertz(H), L).
p11_c(recorded, L) :- p11_n(9, A), p11_two(A, recordz(p11, A), L).
p11_c(record_key, L) :- p11_n(10, A), p11_two(A, recordz(A, x), L).
p11_c(message, L) :- p11_n(11, A), thread_self(Me), p11_two(A, thread_send_message(Me, p11(A)), L), thread_get_message(p11(_)).
p11_c(queue_arg, L) :- p11_n(12, A), message_queue_create(Q), p11_two(A, thread_send_message(Q, f("s", [A])), L), message_queue_destroy(Q).
p11_c(nb_setval, L) :- p11_n(13, A), p11_two(A, nb_setval(p11_v, A), L).
p11_c(gvar_name, L) :- p11_n(14, A), p11_two(A, nb_setval(A, 1), L).
p11_c(flag_key, L) :- p11_n(15, A), p11_two(A, flag(A, _, 1), L).
p11_c(pl_flag, L) :- p11_n(16, A), p11_two(A, create_prolog_flag(p11_pf, A, []), L).
p11_c(pl_flag_name, L) :- p11_n(17, A), p11_two(A, create_prolog_flag(A, 1, []), L).
p11_c(findall, L) :- findall(A, p11_n(18, A), [B]), p11_loc(B, L).
p11_c(trie_key, L) :- p11_n(19, A), trie_new(T), p11_two(A, trie_insert(T, A), L).
p11_c(trie_value, L) :- p11_n(20, A), trie_new(T), p11_two(A, trie_insert(T, k, A), L).
p11_c(mutex, L) :- p11_n(21, A), p11_two(A, mutex_create(_, [alias(A)]), L).
p11_c(queue_name, L) :- p11_n(22, A), p11_two(A, message_queue_create(_, [alias(A)]), L).
p11_c(op, L) :- p11_n(23, A), p11_two(A, op(200, xfx, user:A), L).
p11_c(module, L) :- p11_n(24, A), p11_two(A, assertz(A:p11_z), L).
p11_c(engine, L) :- engine_create(A, p11_n(25, A), E), engine_next(E, B), p11_loc(B, L), engine_destroy(E).
p11_c(thread_goal, L) :- p11_n(26, A), p11_two(A, ( thread_create(atom(A), Id), thread_join(Id) ), L).
p11_c(thread_same, L) :- p11_n(27, A), p11_two(A, ( thread_create(p11_n(27, _), Id), thread_join(Id) ), L).
p11_c(stream_alias, L) :- p11_n(28, A), open_null_stream(S), p11_two(A, set_stream(S, alias(A)), L), close(S).
p11_c(file_name, L) :- p11_n(29, A), open_null_stream(S), p11_two(A, set_stream(S, file_name(A)), L), close(S).
p11_c(copy, L) :- p11_n(30, A), p11_two(A, ( duplicate_term(f(A), _), copy_term(g(A), _) ), L).
p11_c(live_plain, D) :- p11_live(p11_lp(p11a_), D).
p11_c(live_functor, D) :- p11_live(p11_lf(p11b_), D).
p11_c(live_flag, D) :- p11_live(p11_lk(p11c_), D).
p11_c(live_record, D) :- p11_live(p11_lr(p11d_), D).
p11_c(live_mutex, D) :- p11_live(p11_lm(p11e_), D).
p11_c(sweep, L-A) :- p11_n(31, A), '$local_atoms'(sweeps, S0), p11_churn(p11x_), '$local_atoms'(sweeps, S1),
    ( S1 > S0 -> true ; throw(no_sweep) ), p11_loc(A, L).
p11_c(bag_sweep, L-Bs) :- findall(B, ( between(1, 3, I), atom_concat(p11q_, I, B), p11_churn(p11y_) ), Bs), Bs = [C|_], p11_loc(C, L).
p11_c(fact_sweep, L) :- p11_n(32, A), assertz(p11_g(A)), assertz(p11_g(f(A))), p11_churn(p11w_), findall(X, p11_g(X), L).
p11_c(msg_sweep, L) :- thread_self(Me), ( p11_n(33, A), thread_send_message(Me, p11m(A)), fail ; true ), p11_churn(p11u_), thread_get_message(p11m(L)).
p11_c(val_sweep, L) :- ( p11_n(35, A), nb_setval(p11_w, f(A)), fail ; true ), p11_churn(p11t_), nb_getval(p11_w, L).
p11_c(again, L-N-A) :- p11_churn(p11z_), atom_concat(p11z_, 1, A), p11_loc(A, L), atom_length(A, N).
p11_ask(G, A) :- ( catch(p11_c(G, R), error(E, _), R = raised(E)) -> true ; R = failed ), format(atom(A), '~q', [R]).
"""

const _P11_PINNED = [
    "concat" => "local",
    "sub_atom" => "local",
    "upcase" => "local",
    "format" => "local",
    "term_to_atom" => "local",
    "read" => "local",
    "read_quoted" => "local",
    "read_functor" => "shared",
    "var_names" => "local",
    "assert" => "local-shared",
    "assert_head" => "shared-shared",
    "recorded" => "local-shared",
    "record_key" => "local-shared",
    "message" => "local-shared",
    "queue_arg" => "local-shared",
    "nb_setval" => "local-local",
    "gvar_name" => "local-local",
    "flag_key" => "local-shared",
    "pl_flag" => "local-shared",
    "pl_flag_name" => "local-shared",
    "findall" => "local",
    "trie_key" => "local-shared",
    "trie_value" => "local-shared",
    "mutex" => "local-shared",
    "queue_name" => "local-shared",
    "op" => "local-shared",
    "module" => "local-shared",
    "engine" => "shared",
    "thread_goal" => "local-shared",
    "thread_same" => "local-shared",
    "stream_alias" => "local-shared",
    "file_name" => "local-shared",
    "copy" => "local-local",
    "live_plain" => "200",
    "live_functor" => "0",
    "live_flag" => "0",
    "live_record" => "0",
    "live_mutex" => "0",
    "sweep" => "local-p11_31",
    "bag_sweep" => "local-[p11q_1,p11q_2,p11q_3]",
    "fact_sweep" => "[p11_32,f(p11_32)]",
    "msg_sweep" => "p11_33",
    "val_sweep" => "f(p11_35)",
    "again" => "local-6-p11z_1"
]

"The `~q` text of the answer of `case`, run as `p11_ask(case, A)` in the kernel."
function _p11_ask(gd, ld, case::String)::String
    proc = LK.isCurrentProcedure(sym_key(_p11s("p11_ask")), 2, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "p11_ask undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, a, _p11s(case))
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
function _p11_swipl_lines()
    Sys.which("swipl") === nothing && return nothing
    out = mktempdir() do d
        f = joinpath(d, "p11.pl")
        cases = join(first.(_P11_PINNED), ",")
        write(
            f,
            _P11_PROGRAM *
            ":- initialization((( current_prolog_flag(version, V), V >= 110000 " *
            "-> forall(member(G, [" * cases *
            "]), (p11_ask(G, A), write(A), nl)) ; write(old), nl ), halt)).\n"
        )
        read(
            pipeline(addenv(`swipl -q $f`, "LC_ALL" => "C"); stdin=devnull, stderr=devnull),
            String
        )
    end
    lines = String.(split(chomp(out), '\n'; keepempty=false))
    return lines == ["old"] ? nothing : lines
end

@testset "p11: the text atoms of one thread as swipl's" begin
    f = joinpath(mktempdir(), "p11.pl")
    write(f, _P11_PROGRAM)
    gd = LK.PL_global_data{_P11}()
    ld = LK.PL_local_data{_P11}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    @testset "p11-$case" for (case, pin) in _P11_PINNED
        @test _p11_ask(gd, ld, case) == pin
    end
    live = _p11_swipl_lines()
    live === nothing || @test live == last.(_P11_PINNED)
end
