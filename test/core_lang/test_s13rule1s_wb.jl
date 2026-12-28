# ORIGINAL: S13RULE1S — notes on differences from the C, the ones that had no reason written as the C has them.
#   * pl-tabling.c LOCK_SHARED_TABLE (:334, a `countingMutexLock`): mutex_statistics/0 has a line L_SHARED_TABLING, counted at
#     the three places upstream takes the mutex (claim_answer_table, COMPLETE_WORKLIST, abolish_table) and nowhere else
#   * pl-tabling.c update_delay_list_any (:1574): its asserts on an element Trie+Answer of a delay list
#   * pl-thread.c thread_join/2 of the main thread, which has no task to wait for: ours raises an error, the C waits for the end of the process
# The rows of `t/1` are what swipl 11.1.0 (af9e2e7e) answers for the same text; the rest is read from the C.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — the rows go through the FLI, no term is read back
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database with the program `text` loaded, and its local data."
function _s1_load(text::String)
    gd = LK.PL_global_data{_S1}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_S1}(gd)
    f = joinpath(realpath(mktempdir()), "s1.pl")
    write(f, text)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    return gd, ld
end

"Whether the goal `text` succeeds in module user."
function _s1_call(gd, ld, text::String)::Bool
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) ||
        error("read failed: $text")
    rc = LK.callProlog(gd, ld, LK.MODULE_user(gd).index, t, LK.PL_Q_CATCH_EXCEPTION)
    LK.PL_close_foreign_frame(ld, fid)
    return rc
end

const _S1_SHARED = raw"""
:- table p/1 as shared.
p(X) :- member(X, [1,2,3]).
line(N) :-
    with_output_to(string(S), mutex_statistics), split_string(S, "\n", "", Ls),
    (   member(L, Ls), sub_string(L, 0, _, _, "L_SHARED_TABLING")
    ->  split_string(L, " ", " ", P0), findall(P, (member(P, P0), P \== ""), [_,A,_]), number_string(N, A)
    ;   N = 0
    ).
t([A,B,C,D,E,F]) :-
    line(A), forall(p(_), true), line(B), forall(p(_), true), line(C), forall(p(9), true), line(D),
    abolish_all_tables, line(E), forall(p(_), true), line(F).
"""

@testset "thread_join/2 of the main thread (DIVERGES: a permission error)" begin
    gd, ld = _s1_load("x.\n")
    @test _s1_call(
        gd, ld,
        "thread_self(Me), " *
        "thread_create((catch(thread_join(Me, _), error(E, _), true), thread_send_message(Me, got(E))), Id, []), " *
        "thread_get_message(Me, got(E1), [timeout(30)]), thread_join(Id, true), E1 == permission_error(join, thread, Me)"
    )
end

"The delay list `[at+a]` of the trie `at`, `a` a term reference."
function _s1_delays(gd, ld, at, a)
    av = LK.PL_new_term_refs(ld, 2)
    ld.slots[av + 1] = LK.trie_symbol(gd, at, ld)
    LK.PL_put_term(ld, av + 1, a)
    e = LK.PL_new_term_ref(ld)
    plus = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, lk_sym(_S1, :+)), 2)
    LK.PL_cons_functor_v(ld, e, plus, av) || error("no room")
    l = LK.PL_new_term_ref(ld)
    LK.PL_put_nil(ld, l)
    LK.PL_cons_list(ld, l, e, l) || error("no room")
    return l
end

"The term reference of the integer `i`."
function _s1_int(ld, i::Int)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, t, i)
    return t
end

@testset "the asserts of update_delay_list_any (pl-tabling.c)" begin
    gd = LK.PL_global_data{_S1}()
    ld = LK.PL_local_data{_S1}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    tr = LK.trie_create(_S1)                                    # the table that gets the answer
    LK.trie_serial!(gd, tr)
    wl = LK.new_worklist(ld, tr)
    answer = LK.insert_child(tr, 1, LK.consTagged(7, LK.TAG_ATOM | LK.STG_STATIC))
    at = LK.trie_create(_S1)                                    # the table it waits for
    LK.trie_serial!(gd, at)
    atw = LK.new_worklist(ld, at)
    at.worklist = atw
    ground = LK.insert_child(at, 1, LK.consTagged(8, LK.TAG_ATOM | LK.STG_STATIC))
    varn = LK.insert_child(at, 1, LK.consTagged(1, LK.TAGEX_VAR))
    @test LK.is_ground_trie_node(at, ground) && !LK.is_ground_trie_node(at, varn)
    skel = LK.PL_new_term_ref(ld)
    udl(l) = LK.update_delay_list_any(ld, wl, answer, skel, l)

    @test udl(_s1_delays(gd, ld, at, _s1_int(ld, ground))) == LK.UDL_TRUE
    @test LK.answer_is_conditional(gd, tr, answer)
    # assert(is_ground_trie_node(an))
    @test_throws AssertionError udl(_s1_delays(gd, ld, at, _s1_int(ld, varn)))
    # assert(isAtom(*p)): `[f(x)+1]`
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits("[f(x)+1]")), t)
    @test_throws AssertionError udl(t)
    # assert(hasFunctor(*p, FUNCTOR_divide2)): a moded table's answer is Ret/ModeArgs
    LK.set(at, LK.TRIE_ISMAP)
    r = LK.PL_new_term_ref(ld)
    @test LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits("ret(a)")), r)
    @test_throws AssertionError udl(_s1_delays(gd, ld, at, r))
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "the mutex of the shared tables is counted (pl-tabling.c LOCK_SHARED_TABLE)" begin
    gd, ld = _s1_load(_S1_SHARED)
    m = gd.tabling_mutex
    @test m.name == "L_SHARED_TABLING"
    @test _s1_call(gd, ld, "t([0,2,2,4,6,8])")          # swipl 11.1.0
    @test m.lock_count == 0
    @test count(x -> x === m, gd.thread.mutexes) == 1   # linked once (initSimpleMutex)
    @test !islocked(gd.tabling_cvar.lock)

    # a held mutex: the second taker counts a collision
    c0 = m.collisions
    LK.LOCK_SHARED_TABLE(gd)
    @test m.lock_count == 1
    t = Threads.@spawn (LK.LOCK_SHARED_TABLE(gd); LK.UNLOCK_SHARED_TABLE(gd))
    @test timedwait(() -> m.collisions == c0 + 1, 30.0) === :ok
    LK.UNLOCK_SHARED_TABLE(gd)
    wait(t)
    @test m.lock_count == 0

    LK.cleanupTabling(gd, ld)                           # deleteSimpleMutex(&GD->tabling.mutex)
    @test !any(x -> x === m, gd.thread.mutexes)
end
