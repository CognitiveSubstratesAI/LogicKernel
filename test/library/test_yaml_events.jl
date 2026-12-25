# ORIGINAL: the error term of the emitter's failure branch (packages/yaml/yaml4pl.c emit_event), `yaml_emit_error` of
# packages/yaml/yaml4pl.jl. No oracle: the expected values are read off yaml4pl.c. The event terms are tested through
# yaml_emit_event/2 in test_s13yaml_swipl.jl.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _YE_T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _YE_LD = LK.PL_local_data{_YE_T}(LK.PL_global_data{_YE_T}())

# The pending error(Formal, _) as (Formal's name, [its arguments: an atomic's text, a compound's name/arity, else ?]); clears it.
function _ye_exc(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.PL_new_term_ref(ld)
    a = LK.PL_new_term_ref(ld)
    r = nothing
    if LK._PL_get_arg(ld, 1, ex, f)
        na = LK.PL_get_name_arity(ld, f)
        if na !== nothing
            args = String[]
            for i in 1:na[2]
                LK._PL_get_arg(ld, i, f, a)
                txt = LK.PL_get_text(ld, a, LK.CVT_ATOMIC)
                if txt !== nothing
                    push!(args, LK.text_string(txt))
                else
                    nb = LK.PL_get_name_arity(ld, a)
                    push!(
                        args, nb === nothing ? "?" : string(LK.sym_text(nb[1]), "/", nb[2])
                    )
                end
            end
            r = (LK.sym_text(na[1]), args)
        end
    end
    LK.PL_clear_exception(ld)
    return r
end

@testset "yaml_emit_error: error(yaml_error(Code, Problem), _) (yaml4pl.c emit_event's failure branch)" begin
    ld = _YE_LD
    fid = LK.PL_open_foreign_frame(ld)
    @test LK.yaml_emit_error(ld, 7, "did not find expected <document start>") === false
    @test _ye_exc(ld) == ("yaml_error", ["7", "did not find expected <document start>"])
    @test LK.yaml_emit_error(ld, 0, "") === false
    @test _ye_exc(ld) == ("yaml_error", ["0", ""])
    LK.PL_discard_foreign_frame(ld, fid)
end
