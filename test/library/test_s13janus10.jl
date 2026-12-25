# ORIGINAL: S13JANUS10 — library(janus) as a static extension: its row, and the look for libpython (DIVERGES).
# NOT RUN when written (edit-only). Needs packages/swipy/janus_run.jl (S13JANUS7) in the tree; no case here calls Python.
# TERM TYPES PER CHUNK: ALL — packages/swipy/janus_run.jl, included by src/LogicKernel.jl
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _J10 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _j10_engine()
    gd = LK.setupProlog(_J10)
    ld = LK.PL_local_data{_J10}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

@testset "library(janus) is the static extension `janus` [$(nameof(_J10))]" begin
    rows = [e for e in LK.static_extensions if e[1] == "janus"]
    @test length(rows) == 1 && rows[1][2] === LK.install_janus_library
end

@testset "libpython is looked for, and named when missing (DIVERGES) [$(nameof(_J10))]" begin
    _, ld = _j10_engine()
    absent = ("libpython_s13janus10_absent.so.1", "libpython_s13janus10_gone.so.1")
    # the first name that loads is enough, wherever it stands
    @test LK.py_find_library(ld, (absent[1], "libc.so.6"))
    @test ld.exception_term == 0
    @test !LK.py_find_library(ld, absent)
    @test ld.exception_term != 0
    f = LK.PL_new_term_ref(ld)
    @test LK.PL_get_arg(ld, 1, ld.exception_term, f)
    name, arity = LK.PL_get_name_arity(ld, f)
    @test lk_eq(name, LK.mk_sym(_J10, :shared_object)) && arity == 2
    action = LK.PL_new_term_ref(ld)
    @test LK.PL_get_arg(ld, 1, f, action)
    name, arity = LK.PL_get_name_arity(ld, action)
    @test lk_eq(name, LK.mk_sym(_J10, :open)) && arity == 0
    msg = LK.PL_new_term_ref(ld)
    @test LK.PL_get_arg(ld, 2, f, msg)
    text = String(copy(Vector{UInt8}(LK.PL_get_chars(ld, msg, LK.CVT_ATOM))))
    @test startswith(
        text, "library(janus) needs the system library $(absent[1]), $(absent[2]): "
    )
end
