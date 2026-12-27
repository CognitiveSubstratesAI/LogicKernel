# ORIGINAL: LK-ONLY — the calls through `Base.invokelatest` that the audit let stand as barriers, each named by its file and its function
# (S13TGTMAN; a call whose callee or argument has a type that is known at run time only). A second one in a function of the list, or one of the
# list that is gone, fails; another function needs a row, that is a ruling, of its own. Only what is listed is read: the older places are not.
# No oracle: the rows are about our source text.
using Test

# (file, function, number of the calls, the C line it stands for, reason)
const NAMED_BARRIERS = (
    (
        "src/pl-idgset.jl",
        :idg_reader_exit,
        1,
        "pl-idgset.c idg_reader_exit: (*d->free)(d->ptr, d->ctx)",
        "a barrier: a deferred release is a function of any type, known at run time only"
    ),
    (
        "src/pl-thread.jl",
        :PL_set_engine,
        1,
        "pl-thread.c PL_set_engine: idleLocalSweep()",
        "a barrier: the term type of the engine the task leaves is known at run time only"
    )
)

"The name of the function a definition `ex` makes, or nothing."
function _nb_name(@nospecialize(ex))::Union{Nothing, Symbol}
    ex isa Expr && (ex.head === :function || ex.head === :(=)) || return nothing
    sig = ex.args[1]
    while sig isa Expr && (sig.head === :where || sig.head === :(::))
        sig = sig.args[1]
    end
    (sig isa Expr && sig.head === :call) || return nothing
    return sig.args[1] isa Symbol ? sig.args[1] : nothing
end

"The number of calls of `Base.invokelatest` in `ex`."
function _nb_calls(@nospecialize(ex))::Int
    ex isa Expr || return 0
    own = ex.head === :call && ex.args[1] == :(Base.invokelatest)
    return own + sum(_nb_calls, ex.args; init=0)
end

"The number of calls of `Base.invokelatest` in the functions `name` of the source `ex`."
function _nb_in(@nospecialize(ex), name::Symbol)::Int
    ex isa Expr || return 0
    _nb_name(ex) === name && return _nb_calls(ex)
    return sum(a -> _nb_in(a, name), ex.args; init=0)
end

@testset "the named barriers" begin
    @test length(NAMED_BARRIERS) == 2
    @test allunique(row[1:2] for row in NAMED_BARRIERS)
    for (file, name, n, _, reason) in NAMED_BARRIERS
        @test startswith(reason, "a barrier: ")
        text = read(joinpath(@__DIR__, "..", file), String)
        @test _nb_in(Meta.parseall(text), name) == n
    end
    # the reader itself: a call is seen in a long and in a short definition, and in no other function
    two = Meta.parseall(
        "function a(x::T) where {T}\n Base.invokelatest(f)\n Base.invokelatest(g, x)\nend\nb(x)::Int = Base.invokelatest(f)\n"
    )
    @test (_nb_in(two, :a), _nb_in(two, :b), _nb_in(two, :c)) == (2, 1, 0)
end
