# ORIGINAL: white-box rows for mutants no test caught, or whose targets ran past the job's limit: no swipl-devel counterpart.
# test/core_lang/test_s13mut14.jl: each testset names its mutants (their lists: tools/mutants). No row can wait for ever or end the process
# under its mutant. The answers of the Prolog goals are swipl 10.1.20's (the pin 18168e629eab); a reference count, a mark bit and a saved
# register are no answer of swipl, so those values are read from the C of the pin.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _M14 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database, its local data and an open foreign frame, with `program` loaded; a process end is recorded and raises."
function _m14_new(program::String="")
    gd = LK.PL_global_data{_M14}()
    ld = LK.PL_local_data{_M14}(gd)
    ld.GD = gd
    gd.halt_exit = false
    if !isempty(program)
        path = joinpath(mktempdir(), "mut14.pl")
        write(path, program)
        st, ball = LK.load_file!(gd, ld, path)
        @test st === :ok && ball === nothing
    end
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"Whether `user:Name` has exactly one answer."
function _m14_true(ld, name::Symbol)::Bool
    colon, user = lk_sym(_M14, Symbol(":")), lk_sym(_M14, :user)
    q = LK.mk_expr(_M14, _M14[colon, user, lk_sym(_M14, name)])
    return count(_ -> true, LK.query_answers(ld, q)) == 1
end

"The entry of the atom of the word `w`."
_m14_atom(ld, w) = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))

"The atom `name` with a reference of the test's own (no fault can bring the count below 0), and a function that reads the count."
function _m14_held(ld, name::Symbol)
    a = lk_sym(_M14, name)
    w = LK._atom_word!(ld, a)
    LK.PL_register_atom(ld, a)
    return a, () -> Int(LK.ATOM_REF_COUNT(@atomic _m14_atom(ld, w).references))
end

_m14_stream() = LK.Sopen_string(Vector{UInt8}("abc"), 3, "r")

@testset "prompt/2 holds the new prompt until it is replaced (S13AGM9-C2)" begin
    _, ld = _m14_new("""
    m14_set :- prompt(Old, m14_prompt), nb_setval(m14_old, Old).
    m14_back :- nb_getval(m14_old, Old), prompt(_, Old).
    """)
    _, refs = _m14_held(ld, :m14_prompt)
    n = refs()
    @test _m14_true(ld, :m14_set)
    @test refs() == n + 1                                   # row p1 of test_s13agcr3_swipl.jl: d(1,0)
    @test _m14_true(ld, :m14_back)
    @test refs() == n
end

# The rows of test_s13agm6.jl give H_ATOM an argument slot that is unbound: `h_const` leaves it to `_argp_unify_const`, which looks the atom's
# word up and marks it there. A cell of a compound is bound on the words, so there H_ATOM's own pushVolatileAtom is the only mark.
@testset "H_ATOM marks the atom it writes in a compound's cell while atoms are collected (S13AGM6-V1)" begin
    gd, ld = _m14_new("""
    m14_k(k(m14_a_cell)).
    m14_v(_).
    m14_none :- m14_v(k(_)), true.
    m14_cell :- m14_k(k(_)), true.
    """)
    w = LK._atom_word!(ld, lk_sym(_M14, :m14_a_cell))
    for (goal, marked) in ((:m14_none, false), (:m14_cell, true))
        @test _m14_true(ld, goal)
        LK.unmarkAtoms(ld.atoms)
        @atomic ld.atoms.gc_active = true
        ok = try
            _m14_true(ld, goal)
        finally
            @atomic ld.atoms.gc_active = false
        end
        @test ok
        got = LK.ATOM_IS_MARKED(@atomic _m14_atom(ld, w).references)
        @test (goal, got) == (goal, marked)
    end
    LK.unmarkAtoms(ld.atoms)
end

# pl-file.c: getStreamContext makes the stream known, and the close hook (freeStream) forgets it with its file name at every Sclose. Here the hook
# needs the engine that registered the stream. PL_unify_stream_or_alias reaches unify_stream_ref with no registration before it.
@testset "unify_stream_ref registers the stream for the engine (S13AY-7)" begin
    gd, ld = _m14_new()
    s = _m14_stream()
    @test s.context == 0 && s.ld === nothing
    @test LK.PL_unify_stream_or_alias(ld, LK.PL_new_term_ref(ld), s)
    @test s.context != 0
    @test s.ld === ld
    @test LK.setFileNameStream(ld, gd, s, lk_sym(_M14, :m14_closed))
    @test LK.Sclose(s) == 0
    @test !haskey(gd.stream_filenames, s)
end

# `Goal@Module` has a module operand (I_DEPARTATM user, user:context_module/1). Row t44 of test_copy_predicate_clauses_swipl.jl has none: the
# compiler drops `user:` in a clause of user, so its copy differs by the procedure alone.
@testset "copy_predicate_clauses/2: the module operand, the erased clause (S13BI-6, -12, -15)" begin
    gd, ld = _m14_new(
        """
:- dynamic m14_e/1.
m14_at(M) :- @(context_module(M), user).
m14_copy :- copy_predicate_clauses(m14_at/1, m14_m:m14_at/1).
m14_new :- findall(X, m14_m:m14_at(X), L), L == [m14_m].
m14_old :- findall(X, m14_at(X), L), L == [user].
m14_erased :-
    assertz(m14_e(1)), assertz(m14_e(2)),
    ( m14_e(_), retract(m14_e(1)), copy_predicate_clauses(m14_e/1, m14_e2/1) -> true ),
    findall(X, m14_e2(X), L), L == [2],
    predicate_property(m14_e2(_), number_of_clauses(1)).       % the erased clause was not copied (S13BI-6)
"""
    )
    @test _m14_true(ld, :m14_old)
    @test _m14_true(ld, :m14_copy)
    @test _m14_true(ld, :m14_new)                           # -15: the copy still names user
    @test _m14_true(ld, :m14_old)                           # -12: the original names m14_m too
    @test _m14_true(ld, :m14_erased)                        # -6: the copy is another predicate, so the walk ends
    # A copy of the erased clause keeps CL_ERASED, so assertDefinition leaves its erased generation at 1 (pl-proc.c:2447) and no goal sees it:
    # the count of the definition does, visible or not
    to = LK.isCurrentProcedure(LK.sym_key(lk_sym(_M14, :m14_e2)), 1, LK.MODULE_user(gd))
    @test to.definition.impl_clauses.number_of_clauses == 1
    @test to.definition.impl_clauses.first_clause === to.definition.impl_clauses.last_clause
end

# pl-vmi.c D_BREAK: `case I_ENTER: ARGP = argFrameP(lTop, 0)` before SAVE_REGISTERS. I_ENTER sets ARGP again after the hook, so no answer of the
# goal shows it: the saved register does. No prolog:break_hook/7 is defined here, so the action is to continue.
@testset "D_BREAK at I_ENTER saves ARGP in body mode (S13BRK7-W2)" begin
    gd, ld = _m14_new("m14_b(_) :- true, true.\n")
    proc = LK.isCurrentProcedure(LK.sym_key(lk_sym(_M14, :m14_b)), 1, LK.MODULE_user(gd))
    cref = proc.definition.impl_clauses.first_clause
    codes, literals = cref.clause.codes, cref.clause.literals
    @test LK.fetchop(gd, codes, 1) == LK.I_ENTER
    a = LK.PL_new_term_ref(ld)
    flags = LK.PL_Q_NODEBUG | LK.PL_Q_PASS_EXCEPTION
    qid = LK.PL_open_query(gd, ld, nothing, flags, proc, a)
    @test qid != 0
    fr = ld.queries[LK.QueryFromQid(ld, qid)].frame
    ld.frames[fr].clause = cref
    args = LK.argFrameP(ld.frames[fr].base, 0)
    head = LK.argp_t{_M14}(LK.ARGP_SLOT, args, ld.placeholder)
    body = LK.argFrameP(ld.lTop, 0)
    @test head.pos != body
    st = LK._vmi_d_break!(
        gd, ld, qid, fr, head, codes, literals, 2, LK.I_ENTER, Int(LK.fegetround())
    )
    _, argp, _, _, pc = LK._load_registers!(ld, qid)
    @test st == LK._CS_DONE && pc == 2
    @test argp.form == LK.ARGP_SLOT && argp.pos == body
    ld.frames[fr].clause = nothing
    LK.PL_close_query(ld, qid)
end

# pl-vmi.c D_BREAK: `if ( a == BRK_ERROR ) VMH_GOTO(b_throw)`. Row t_call_throw of test_s13brk7_swipl.jl breaks at a call of clauses: under the fault the
# goal goes on until a foreign predicate finds the exception, and the answer is the same. Here the call itself leaves a trace.
@testset "an exception of the break hook ends the goal before the call (S13BRK7-W5)" begin
    _, ld = _m14_new("""
    :- dynamic m14_seen/1, m14_act/0.
    :- multifile prolog:break_hook/7.
    :- dynamic prolog:break_hook/7.
    prolog:break_hook(_, _, _, _, _, _, _) :- user:m14_act, throw(oops).
    m14_w(_) :- nb_setval(m14_ran, yes), true.
    m14_a(_) :- assertz(m14_seen(x)), true.
    m14_layout(C, PC, Name, Off) :-
        '\$fetch_vm'(C, PC, N, I),
        (   ( I = Instr ; I = break(Instr) ), functor(Instr, Name, _), Off = PC -> true
        ;   m14_layout(C, N, Name, Off)
        ).
    m14_run(G, E) :-
        nb_setval(m14_ran, no), assertz(m14_act),
        clause(G, _, C), once(m14_layout(C, 0, i_call, O)),
        '\$break_at'(C, O, true),
        ( catch(G, E, true) -> true ; E = failed ),
        retractall(m14_act),
        '\$break_at'(C, O, false).
    m14_throws :- m14_run(m14_w(_), E1), E1 == oops, m14_run(m14_a(_), E2), E2 == oops.
    m14_unset :- m14_run(m14_w(_), _), nb_getval(m14_ran, V), V == no.
    m14_unseen :- m14_run(m14_a(_), _), \\+ m14_seen(_).
    """)
    @test _m14_true(ld, :m14_throws)
    @test _m14_true(ld, :m14_unset)
    @test _m14_true(ld, :m14_unseen)
end
