# ORIGINAL: white-box rows for three mutants whose targets ran past the job's limit: no swipl-devel counterpart.
# test/core_lang/test_s13mut14_refs_wb.jl: the atom references of a stream's file name and alias and of an input context. Every load of a file pushes an
# input context, so under S13AGCR3-I1 the counts of the loader's atoms fall below zero: this file loads nothing and boots nothing (`setupProlog`).
# A reference count is read from the C of the pin 18168e629eab; the same changes against swipl are rows a1, f1 and i1 of test_s13agcr3_swipl.jl.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _M14R = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _m14_new()
    gd = LK.setupProlog(_M14R)
    ld = LK.PL_local_data{_M14R}(gd)
    ld.GD = gd
    return gd, ld
end

"The atom `name` with a reference of the test's own (no fault can bring the count below 0), and a function that reads the count."
function _m14_held(ld, name::Symbol)
    a = lk_sym(_M14R, name)
    w = LK._atom_word!(ld, a)
    LK.PL_register_atom(ld, a)
    p = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))
    return a, () -> Int(LK.ATOM_REF_COUNT(@atomic p.references))
end

_m14_stream() = LK.Sopen_string(Vector{UInt8}("abc"), 3, "r")

@testset "the file name of a stream is held until it is taken away (S13AGCR3-F2)" begin
    gd, ld = _m14_new()
    s = _m14_stream()
    a, refs = _m14_held(ld, :m14_file)
    n = refs()
    @test LK.setFileNameStream(ld, gd, s, a)
    @test refs() == n + 1                                   # pl-file.c setFileNameStream: PL_register_atom(name)
    @test LK.setFileNameStream(ld, gd, s, nothing)
    @test refs() == n
end

@testset "one alias of a stream is held until it is taken away (S13AGCR3-A2)" begin
    gd, ld = _m14_new()
    s = _m14_stream()
    a, refs = _m14_held(ld, :m14_alias)
    n = refs()
    LK.PL_LOCK(gd, LK.L_FILE)                               # as the callers of both do
    try
        LK.aliasStream(ld, gd, s, a)
        @test refs() == n + 1
        LK.unaliasStream(ld, gd, s, a)
        @test refs() == n                                   # pl-file.c unaliasStream: PL_unregister_atom(name)
    finally
        LK.PL_UNLOCK(gd, LK.L_FILE)
    end
end

@testset "an input context holds its type until it is popped (S13AGCR3-I1)" begin
    _, ld = _m14_new()
    a, refs = _m14_held(ld, :m14_context)
    n = refs()
    @test LK.push_input_context(ld, a)
    @test refs() == n + 1                                   # pl-file.c push_input_context: PL_register_atom(type)
    @test LK.pop_input_context(ld)
    @test refs() == n
end
