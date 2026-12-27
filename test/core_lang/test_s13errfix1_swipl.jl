# ORIGINAL: S13ERRFIX1 - the answers that differed when every predicate written in C was called with the same arguments in swipl 11.1.0
# (af9e2e7e) and here. A row is the goal itself and swipl's answer: `yes`, `no` or the formal term of the error.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _EF1 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# (goal, answer): asked with `swipl -q -f none -F none`, 11.1.0
const _EF1_ROWS = [
    # pl-thread.c get_prop_def takes PL_get_functor: `[]` has a functor, so it is a property of the wrong name, not of the wrong type
    ("mutex_property(_, [])", "domain_error(mutex_property,[])"),
    ("locale_property(_, [])", "domain_error(locale_property,[])"),
    (
        "(message_queue_create(Q), message_queue_property(Q, []))",
        "domain_error(message_queue_property,[])"
    ),
    ("message_queue_property(_, [])", "domain_error(message_queue_property,[])"),
    ("thread_property(_, [])", "domain_error(thread_property,[])"),
    ("thread_property(main, [])", "domain_error(thread_property,[])"),
    ("mutex_property(_, foo)", "domain_error(mutex_property,foo)"),
    ("mutex_property(_, [a])", "domain_error(mutex_property,[a])"),
    ("mutex_property(_, 1)", "type_error(mutex_property,1)"),
    ("mutex_property(_, \"s\")", "type_error(mutex_property,\"s\")")
]

const _EF1_DRIVER = """
ef1_run(File) :-
    open(File, write, S, [encoding(utf8)]),
    forall(ef1(G), ( ef1_answer(G, R), format(S, '~q~n', [R]) )),
    close(S).
ef1_answer(G, R) :- catch(( call(G) -> R = yes ; R = no ), E, true), ( nonvar(R) -> true ; E = error(R, _) -> true ; R = E ).
"""

"The kernel's answers to `goals`, a line each."
function ef1_answers(goals::Vector{String})::Vector{String}
    return mktempdir() do dir
        pl, out = joinpath(dir, "ef1.pl"), joinpath(dir, "ef1.out")
        write(pl, _EF1_DRIVER, ("ef1($g).\n" for g in goals)...)
        gd = LK.PL_global_data{_EF1}()
        gd.halt_exit = false
        ld = LK.PL_local_data{_EF1}(gd)
        st, ball = LK.load_file!(gd, ld, pl)
        st === :ok || return ["load: " * sprint(show, ball)]
        s(x) = lk_sym(_EF1, Symbol(x))
        run = LK.mk_expr(_EF1, _EF1[s("ef1_run"), s(out)])
        goal = LK.mk_expr(_EF1, _EF1[s(":"), s("user"), run])
        length(LK.query_answers(ld, goal; limit=1)) == 1 ||
            return ["ef1_run/1 has no answer"]
        return readlines(out)
    end
end

@testset "S13ERRFIX1: swipl's answers" begin
    got = ef1_answers(first.(_EF1_ROWS))
    @test length(got) == length(_EF1_ROWS)
    @testset "$goal" for (i, (goal, want)) in enumerate(_EF1_ROWS)
        @test get(got, i, "missing") == want
    end
end
