# ORIGINAL: a white-box row for FLAGENC-5 (tools/mutants/FLAGENC.py): no swipl-devel counterpart.
# test/core_lang/test_open_unicode_atoms_wb.jl: pl-stream.c:3545, `s->unicode_atoms = initUnicodeAtoms()` of Snew, which reads LD. Here `Snew` reads the engine in
# the task's slot, and open/4 is given the engine that runs: the two differ when a process has two databases, and the flag is the running engine's.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _OU = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "open/4 takes the flag unicode_atoms of the engine that runs, not of the one in the slot (FLAGENC-5)" begin
    before = LK.GLOBAL_LD()
    ld, other = map(1:2) do _
        gd = LK.PL_global_data{_OU}()
        l = LK.PL_local_data{_OU}(gd)
        l.GD = gd
        LK.PL_open_foreign_frame(l)
        l
    end
    ld.unicode_atoms = LK.S_UATOMS_REJECT
    @test other.unicode_atoms == LK.S_UATOMS_ACCEPT
    path = joinpath(mktempdir(), "e")
    write(path, "")
    # open(Path, read, _, [type(Type)]) on the engine `l`: the mode the stream has
    function mode_of(l, type::Symbol)
        file, mode, opts, o = (LK.PL_new_term_ref(l) for _ in 1:4)
        LK.PL_put_atom(l, file, lk_sym(_OU, Symbol(path)))
        LK.PL_put_atom(l, mode, lk_sym(_OU, :read))
        LK.PL_put_atom(l, o, lk_sym(_OU, type))
        LK.PL_cons_functor(l, o, LK._err_functor(l, :type, 1), o)
        LK.PL_put_nil(l, opts)
        LK.PL_cons_list(l, opts, o, opts)
        s = LK.openStream(l, file, mode, opts)
        @test s isa LK.IOSTREAM
        m = s.unicode_atoms
        LK.Sclose(s)
        return m
    end
    try
        LK.TLD_set_LD(other)
        @test mode_of(ld, :text) == LK.S_UATOMS_REJECT
        @test mode_of(ld, :binary) == LK.S_UATOMS_ACCEPT        # Snew: `if ( (flags&SIO_TEXT) )`
        LK.TLD_set_LD(ld)
        @test mode_of(other, :text) == LK.S_UATOMS_ACCEPT
    finally
        LK.TLD_set_LD(before)
    end
end
