# ORIGINAL: S13ODBC3, pins the DIVERGES of `odbc_set_connection` in packages/odbc/odbc.jl: the culprit of the
# `access_mode` and
# `cursor_type` domain errors is the option's atom. Both errors are raised before the driver library is looked up, so no
# libodbc is needed. NOT RUN when written (edit-only): gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE - built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

const _OD_LD = _rdb(Tuple{_R, Union{Nothing, _R}}[]).ld

# `odbc_set_connection` of the option `name(value)` on a connection with no handle: (answer, the pending error)
function _od_set(name::Symbol, value::String)
    ld = _OD_LD
    fid = LK.PL_open_foreign_frame(ld)
    st = LK.odbc_state{_R}()
    cn = LK.odbc_connection{_R}(
        LK.CON_MAGIC, nothing, nothing, C_NULL, nothing, UInt32(0), 0, LK.SQLULEN(0),
        LK.ENC_UNKNOWN, 0, nothing, 1
    )
    option = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_term(
        LK._query_gd(ld), ld, option,
        LK.PL_FUNCTOR, LK._odbc_functor(ld, name, 1),
        LK.PL_CHARS, codeunits(value)
    )
    ok = LK.odbc_set_connection(ld, st, cn, option)
    error = nothing
    ex = LK.PL_exception(ld, 0)
    if ex != 0
        formal = LK.PL_new_term_ref(ld)
        a = LK.PL_new_term_ref(ld)
        @test LK._PL_get_arg(ld, 1, ex, formal)
        na = LK.PL_get_name_arity(ld, formal)
        args = String[]
        for i in 1:na[2]
            LK._PL_get_arg(ld, i, formal, a)
            push!(args, LK.text_string(LK.PL_get_text(ld, a, LK.CVT_ATOMIC)))
        end
        error = (LK.sym_text(na[1]), args)
        LK.PL_clear_exception(ld)
    end
    LK.PL_discard_foreign_frame(ld, fid)
    return (ok, error)
end

@testset "odbc_set_connection domain errors [$(nameof(_R))]" begin
    @test _od_set(:access_mode, "frob") ==
        (false, ("domain_error", ["access_mode", "frob"]))
    @test _od_set(:cursor_type, "frob") ==
        (false, ("domain_error", ["cursor_type", "frob"]))
end
