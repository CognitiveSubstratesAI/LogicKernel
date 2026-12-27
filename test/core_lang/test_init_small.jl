# ORIGINAL: INIT2 — pl-init.c `PL_is_initialised` (:1394-1406) with its field `GD->initialised` (set at :1668, cleared at :989, read at
# the head of `PL_initialise` :1488), and pl-prologflag.c `initPrologFlags` defining `agc_margin` from `GD->atoms.margin` (:2612).
# test/core_lang/test_init_small.jl — on every term type. Expected values are hand-derived from the C (swipl has no Prolog-visible
# `PL_is_initialised`, and its `agc_margin` flag is 10000 only because `initAtoms` sets `GD->atoms.margin = 10000` under O_ATOMGC; KNOWN
# DIFFERENCE: the kernel's margin is 0, step S13G1B sets 10000):
#   * a new database is not initialised: `PL_is_initialised` answers false (:1396 else branch: `return false`), `argc` 0 and no argv here;
#   * after `PL_initialise!` (the tail sets the field :1668) it answers true, `argc` the number of the arguments (`os_argc`, :1501-1503)
#     and `argv` the vector (`os_argv`, the same vector C hands out);
#   * a second `PL_initialise!` on the same database answers true at once (:1488-1489) and keeps the first arguments;
#   * `initPrologFlags!` defines `agc_margin` from the margin of the table (default 0; a margin set before it is the flag's value).
# UNVERIFIED on the kernel when this file was written: gate decides (re-running `initPrologFlags!` on a booted copy is the one test
# setup no earlier file uses).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _IS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database of term type `T` with its local data and the three standard streams, the halt seam off (as test_firstboot_swipl.jl)."
function _is_db(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    gd.halt_exit = false
    ld = LK.PL_local_data{T}(gd)
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer())
    LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, IOBuffer())
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, IOBuffer())
    return gd, ld
end

"The integer value of the flag `name` of `gd` (`PL_current_prolog_flag`, `PL_INTEGER`)."
_is_int_flag(gd::LK.PL_global_data{T}, name::String) where {T} =
    LK.PL_current_prolog_flag(gd, LK.mk_sym(T, Symbol(name)), :integer)

_IS_ARGV = String["swipl", "-f", "none", "-F", "none", "-t", "halt"]

@testset "PL_is_initialised: false before, true after PL_initialise" begin
    gd, ld = _is_db(_IS)
    @test gd.initialised === false
    @test LK.PL_is_initialised(gd) == (false, 0, String[])          # pl-init.c:1396-1405: not initialised, out-parameters untouched
    ok = LK.PL_initialise!(gd, ld, _IS_ARGV)
    @test ok
    @test gd.initialised === true                                    # :1668
    init, argc, argv = LK.PL_is_initialised(gd)
    @test init === true
    @test argc == 7 == length(_IS_ARGV)                              # os_argc: swipl, -f, none, -F, none, -t, halt
    @test argv == _IS_ARGV                                           # os_argv
    @test argv === gd.cmdline.os_argv                                # the pointer C hands out, not a copy
end

@testset "PL_initialise on an initialised system answers true at once (:1488)" begin
    gd, ld = _is_db(_IS)
    @test LK.PL_initialise!(gd, ld, _IS_ARGV)
    other = String["swipl", "-g", "true", "-t", "halt"]
    @test LK.PL_initialise!(gd, ld, other)                           # returns before :1501: the arguments stay the first call's
    @test LK.PL_is_initialised(gd)[2:3] == (7, _IS_ARGV)
end

@testset "a second database of the same type has its own field" begin
    gd, ld = _is_db(_IS)
    @test LK.PL_initialise!(gd, ld, _IS_ARGV)
    gd2 = LK.PL_global_data{_IS}()                                   # another copy of the template: not initialised
    @test LK.PL_is_initialised(gd2)[1] === false
    @test LK.PL_is_initialised(gd)[1] === true
end

@testset "agc_margin is gd.atoms.margin" begin
    gd, _ = _is_db(_IS)
    @test gd.atoms.margin == 0                                       # initAtoms (pl-atom.c, O_ATOMGC: 10000; S13G1B)
    @test _is_int_flag(gd, "agc_margin") == 0                        # pl-prologflag.c:2612 reads GD->atoms.margin
    gd.atoms.margin = 4242                                           # a margin that is not the constant
    LK.initPrologFlags!(gd)
    @test _is_int_flag(gd, "agc_margin") == 4242
    gd.atoms.margin = 0                                              # `agc_margin 0` disables atom GC (test_atom_api_swipl.jl:342)
    LK.initPrologFlags!(gd)
    @test _is_int_flag(gd, "agc_margin") == 0
end
