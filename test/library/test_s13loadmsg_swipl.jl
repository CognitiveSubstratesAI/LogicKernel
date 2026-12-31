# ORIGINAL: what is printed when library(lists) or library(thread) is the first library loaded and the flag `autoload`
# is false (s13loadmsg_rows.pl is the program of both sides).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LM = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# swipl 11.1.0 compiling its library from source, as the kernel's home without .qlf files does (a copy of the
# installation's lib/swipl with the .qlf files removed):
#   swipl --home=COPY -f none -F none -q -g "consult(s13loadmsg_rows), s13lm_line(W,L), writeln(L), halt"
# listing.pl's five `:- setting` lines are read while library(error) is half loaded. The installation, which loads
# .qlf files, prints nothing (`[]`). No line says "Non-module file already loaded" in either.
const _LM_MUST_BE = "existence_error(procedure,error:must_be/2)"
const _LM_FIVE = "[" * join(fill(_LM_MUST_BE, 5), ",") * "]"
const _LM_SWIPL = Dict(
    "lists" => "lists $(_LM_FIVE)-[a,b]", "thread" => "thread $(_LM_FIVE)-1",
    # switching the flag off loads no library(apply_macros)
    "macros" => "macros false"
)

function _lm_line(::Type{T}, which::String)::String where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "s13loadmsg_rows.pl"))
    st === :ok && ball === nothing || return "not loaded"
    g = LK.mk_expr(
        T, T[lk_sym(T, :s13lm_line), lk_sym(T, Symbol(which)), lk_var(T, UInt64(1))]
    )
    for a in LK.query_answers(ld, g)
        return LK.sym_text(LK.child(a, 3))
    end
    return "no answer"
end

@testset "messages of a first library load with autoload false == swipl" begin
    for w in ("lists", "thread", "macros")
        @test _lm_line(_LM, w) == _LM_SWIPL[w]
    end
end
