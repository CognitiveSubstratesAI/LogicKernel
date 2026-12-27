# ORIGINAL: GMP2's rows — pl-gmp.c `cleanupGMP` of swipl-devel 18168e629eab (lines 1215-1236), src/pl-gmp.jl `cleanupGMP!`. The C: `if ( GD->gmp.initialised )`
# then `GD->gmp.initialised = false` (1218), the allocator hand-back (`mp_set_memory_functions(smp_alloc, ...)`) and five `mpz_clear` of constants. The Julia
# does the flag; the rest has no object (DIVERGES block of `cleanupGMP!`). swipl cannot be asked about it from Prolog (nothing calls `cleanupGMP` outside
# `cleanupProlog`'s memory reclaim, pl-init.c:2057), so the expected values are hand-derived from the C lines named in each testset; the registration
# rows reuse GMPLIC1's probe format (evidence/GMPGAP1/probe_license.out lines 1-2) and boot/license.pl:173-174 (`license/2` is a plain `assertz`, no
# check for a second entry, so a second registration is a second clause).
# NOT RUN when written (edit-only lane, nothing compiled).
# test/core_lang/test_gmp2.jl — on every term type:
#   * cleanup on a never-initialised database: the flag is false before and after (the C's `if` is not taken), and the start that follows registers
#     the license once (the probe's two lines);
#   * the sequence initGMP! / cleanupGMP! / initGMP!: the flag reads true, false, true (the C sets it before the call and clears it in the cleanup);
#   * the license after a cleanup: the pair kept before it stays (the cleanup drops nothing), and the initGMP! after it keeps a second
#     one (the start's own call is that second registration when the flag was cleared; when it is set, the start adds none);
#   * the double cleanup: the second one finds the flag false and leaves everything as the first did;
#   * a started database: its flag is true after the start and false after `cleanupGMP!`.
#   * GAP-W3, Q1 (the GMP arena: mp_alloc, mp_realloc, mp_free, mp_cleanup, pl-gmp.c:169-345; DECLARED DIVERGENCE block of `initGMP!`): an `is/2` that builds a
#     big intermediate and then raises leaves the database able to evaluate big integers at once, with swipl 10.1.20's answers (probed, LC_ALL=C).
# Mutation-tested by tools/mutants/GMP2.py (the Q1 testset pins existing arithmetic: no GMP2 row mutates it, see evidence/GAP-W3/handoff.md).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _G2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# GMPLIC1's probe format (swipl 10.1.20 probe_license.out, its first two lines): one registration
const _G2_ONCE_OUT = "licensed_libgmp=['lgplv2+']\nlicensed_count=1\n"
# the same goal after two registrations of `PL_license("lgplv2+", "libgmp")`: two `assertz` clauses (boot/license.pl:173-174), `~q` writes the list without spaces
const _G2_TWICE_OUT = "licensed_libgmp=['lgplv2+','lgplv2+']\nlicensed_count=2\n"
const _G2_GOAL = "findall(L-C,license:licensed(L,C),Ls),findall(X,member(X-libgmp,Ls),G),length(Ls,N),format(\"licensed_libgmp=~q~nlicensed_count=~q~n\",[G,N])"

"""
A run of swipl's `main()` with the goal `goal` (default `_G2_GOAL`; as GMPLIC1's `_gl_run`): `(standard output, the database)`; `pre(gd, ld)` runs on the fresh
database before `PL_initialise!`. The three standard streams are buffers, installed before the start.
"""
function _g2_run(pre::Function=(gd, ld) -> nothing; goal::AbstractString=_G2_GOAL)
    gd = LK.PL_global_data{_G2}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_G2}(gd)
    bufs = (IOBuffer(), IOBuffer(), IOBuffer())
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, bufs[1])
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, bufs[2])
    LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, bufs[3])
    pre(gd, ld)
    ok = LK.PL_initialise!(
        gd, ld, String["swipl", "-f", "none", "-F", "none", "-g", goal, "-t", "halt"]
    )
    if ok && isempty(gd.halt_exited)
        rc = LK.query_loop(gd, ld, LK.mk_sym(_G2, Symbol("\$toplevel")), true)
        isempty(gd.halt_exited) && LK.PL_halt(gd, ld, rc == 1 ? 0 : 1)
    elseif !ok && isempty(gd.halt_exited)
        LK.PL_halt(gd, ld, 1)
    end
    LK.Sflush(uo)
    return String(take!(bufs[2])), gd
end

"The number of clauses of `license:licensed/2` in `gd`'s image."
function _g2_licensed_clauses(gd)
    rows = [
        r for r in LK.boot_image_predicates(gd) if
        r.module_name == "license" && r.name == "licensed" && r.arity == 2
    ]
    @assert length(rows) == 1
    return rows[1].number_of_clauses
end

@testset "cleanupGMP (pl-gmp.c:1216-1218): a database that never ran initGMP! is left as it is" begin
    gd = LK.PL_global_data{_G2}()
    @test gd.gmp_initialised === false
    @test LK.cleanupGMP!(gd) === nothing                 # `void`; the `if` is not taken
    @test gd.gmp_initialised === false
    @test _g2_licensed_clauses(gd) == 0
    # a cleanup before the start alters nothing the start sees: the start's initGMP! registers the license once
    @test !isempty(_G2_ONCE_OUT)
    out, gd2 = _g2_run((gd, ld) -> LK.cleanupGMP!(gd))
    @test out == _G2_ONCE_OUT
    @test gd2.gmp_initialised === true
    @test _g2_licensed_clauses(gd2) == 1
end

@testset "cleanupGMP (pl-gmp.c:1216-1219): the flag over initGMP! / cleanupGMP! / initGMP!" begin
    flags = Bool[]
    clauses = Int[]
    pending = Int[]
    out, gd = _g2_run() do gd, ld
        LK.initGMP!(gd, ld)                              # :1179 sets the flag, then the license
        push!(flags, gd.gmp_initialised)
        push!(clauses, _g2_licensed_clauses(gd))
        push!(pending, length(gd.foreign_pre_registered_licenses))
        LK.cleanupGMP!(gd)                               # :1218 clears the flag
        push!(flags, gd.gmp_initialised)
        push!(clauses, _g2_licensed_clauses(gd))
        push!(pending, length(gd.foreign_pre_registered_licenses))
        LK.initGMP!(gd, ld)                              # the flag is false again: runs again
        push!(flags, gd.gmp_initialised)
        push!(clauses, _g2_licensed_clauses(gd))
        push!(pending, length(gd.foreign_pre_registered_licenses))
    end
    @test flags == [true, false, true]
    # before the start PL_license only keeps the pair (pl-fli.c:6134-6140); registerForeignLicenses asserts them after GD->initialised (pl-init.c:1667-1668)
    @test clauses == [0, 0, 0]
    @test pending == [1, 1, 2]                           # the cleanup drops nothing; the second initGMP! keeps a second pair
    # the flag is true when the start comes: its own initGMP! adds nothing; two entries in all
    @test out == _G2_TWICE_OUT
    @test gd.gmp_initialised === true
    @test _g2_licensed_clauses(gd) == 2
end

@testset "cleanupGMP: after a cleanup the start's own initGMP! registers again" begin
    out, gd = _g2_run((gd, ld) -> (LK.initGMP!(gd, ld); LK.cleanupGMP!(gd)))
    @test out == _G2_TWICE_OUT                           # one entry from the pre-start initGMP!, one from the start
    @test gd.gmp_initialised === true
    @test _g2_licensed_clauses(gd) == 2
    # the control: without the cleanup the start adds nothing (initGMP!'s flag), one entry in all
    out1, gd1 = _g2_run((gd, ld) -> LK.initGMP!(gd, ld))
    @test out1 == _G2_ONCE_OUT
    @test _g2_licensed_clauses(gd1) == 1
end

@testset "cleanupGMP: a second cleanup finds the flag false" begin
    flags = Bool[]
    out, gd = _g2_run() do gd, ld
        LK.initGMP!(gd, ld)
        LK.cleanupGMP!(gd)
        push!(flags, gd.gmp_initialised)
        @test LK.cleanupGMP!(gd) === nothing
        push!(flags, gd.gmp_initialised)
        LK.cleanupGMP!(gd)
        push!(flags, gd.gmp_initialised)
        push!(flags, length(gd.foreign_pre_registered_licenses) == 1) # three cleanups, one pair still kept (pl-fli.c:6134-6140)
    end
    @test flags == [false, false, false, true]
    @test out == _G2_TWICE_OUT                           # the start registers the second entry
end

@testset "cleanupGMP: a started database" begin
    out, gd = _g2_run()
    @test out == _G2_ONCE_OUT
    @test gd.gmp_initialised === true
    LK.cleanupGMP!(gd)
    @test gd.gmp_initialised === false
    @test _g2_licensed_clauses(gd) == 1                  # the entry registered at the start stays
    LK.cleanupGMP!(gd)                                   # and a second cleanup is the same
    @test gd.gmp_initialised === false
    # a copy made afterwards starts from the template, not from this database's flag
    @test LK.PL_global_data{_G2}().gmp_initialised === false
end

# swipl 10.1.20, LC_ALL=C: `swipl -q -f none -F none -g '<goal>' -t halt`, the same text as `_G2_Q1_GOAL`
const _G2_Q1_GOAL = "catch(_ is 2**300+1/0,error(E,_),true),Z is 2**300+1,W is (3**500) mod 1000003,format(\"mp_err=~q~nmp_after=~q~nmp_mod=~q~n\",[E,Z,W])"
const _G2_Q1_OUT = "mp_err=evaluation_error(zero_divisor)\nmp_after=2037035976334486086268445688409378161051468393665936250636140449354381299763336706183397377\nmp_mod=765567\n"

@testset "Q1: a raised evaluation leaves no arena state (mp_alloc, mp_realloc, mp_free, mp_cleanup, pl-gmp.c:169-345)" begin
    # the C frees the interrupted evaluation's malloc blocks in mp_cleanup (AR_CLEANUP, pl-gmp.h:283); Julia has no block: the BigInt of `2**300`
    # is the GC's, the zero_divisor leaves, and the next evaluations (a big sum, a big power reduced by `mod`) answer as swipl does
    @test !isempty(_G2_Q1_OUT)
    out, gd = _g2_run(; goal=_G2_Q1_GOAL)
    @test out == _G2_Q1_OUT
    @test gd.gmp_initialised === true                    # the start's initGMP! ran; nothing in the evaluation touched the flag
    # the check against the oracle's value, from Julia's own BigInt (the middle line is 2^300 + 1)
    @test occursin(string(BigInt(2)^300 + 1), out)
    @test occursin("mp_mod=" * string(powermod(BigInt(3), 500, 1000003)), out)
end
