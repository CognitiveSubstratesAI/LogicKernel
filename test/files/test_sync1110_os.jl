# ORIGINAL: white-box rows of S13TGTI: the changes of os/pl-file.c (the counted references of the input contexts) and os/pl-prologflag.c (setGCCode)
# from V10.1.21 to af9e2e7e (11.1.0). The reference counts are C-internal and the flag is new at the target, so swipl 10.1.20 answers none of
# them: every expected value is read from the C function named in the testset (`git show af9e2e7e:src/os/<file>`).
# test/files/test_sync1110_os.jl: NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TO = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_toa(x::Symbol) = lk_sym(_TO, x)

function _to_engine()
    gd = LK.setupProlog(_TO)
    ld = LK.PL_local_data{_TO}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end
_to_refs(s) = s.references[]

@testset "tgo1: seen/0 after set_input/1 and after see/1 keeps the references of user_input (pl_see, pop_input_context)" begin
    gd, ld = _to_engine()
    mktempdir() do dir
        path = joinpath(dir, "in")
        write(path, "ab")
        user = LK.Suser_input(ld)
        @test LK.Scurin(ld) === user
        r0 = _to_refs(user)
        for _ in 1:3
            s = LK.Sopen_file(path, "r")[1]::LK.IOSTREAM
            LK.setStandardStream(ld, LK.SNO_CURRENT_INPUT, s)       # set_input/1
            @test _to_refs(user) == r0 - 1
            @test LK.pl_seen(ld)
            @test LK.Scurin(ld) === user && _to_refs(user) == r0
        end
        f = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, f, _toa(Symbol(path)))
        for _ in 1:3
            @test LK.pl_see(ld, f)
            s = LK.Scurin(ld)
            @test s !== user && _to_refs(s) >= 1 && _to_refs(user) == r0
            @test LK.pl_seen(ld)
            @test LK.Scurin(ld) === user && _to_refs(user) == r0
        end
    end
end

@testset "tgo2: an input context holds its stream; a closed one gives user_input (push_input_context, pop_input_context)" begin
    gd, ld = _to_engine()
    mktempdir() do dir
        path = joinpath(dir, "in")
        write(path, "ab")
        user = LK.Suser_input(ld)
        s = LK.Sopen_file(path, "r")[1]::LK.IOSTREAM
        LK.setStandardStream(ld, LK.SNO_CURRENT_INPUT, s)
        rs, ru = _to_refs(s), _to_refs(user)
        @test LK.push_input_context(ld, _toa(:see)) && _to_refs(s) == rs + 1
        LK.setStandardStream(ld, LK.SNO_CURRENT_INPUT, user)
        @test LK.pop_input_context(ld)
        @test LK.Scurin(ld) === s && _to_refs(s) == rs && _to_refs(user) == ru

        LK.push_input_context(ld, _toa(:see))
        LK.setStandardStream(ld, LK.SNO_CURRENT_INPUT, user)
        LK.Sclose(s)
        @test LK.pop_input_context(ld) && LK.Scurin(ld) === user && _to_refs(user) == ru + 1
        # nothing saved: Sinput
        @test !LK.pop_input_context(ld)
        @test LK.Scurin(ld) === LK.process_stream(ld, LK.SNO_USER_INPUT)
    end
end

@testset "tgo3: the flag gc_code (setGCCode)" begin
    gd, ld = _to_engine()
    level() = LK.gcCodeLevel(gd.modules.gc_sync)
    key, value = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    set(v) = begin
        LK.PL_put_atom(ld, key, _toa(:gc_code))
        LK.PL_put_atom(ld, value, _toa(v))
        LK.set_prolog_flag(gd, ld, key, value, LK.FF_NOCREATE | LK.FT_FROM_VALUE)
    end
    @test level() == LK.GC_CODE_CLAUSE                          # initPrologFlags: "clause"
    for (v, l) in (
        (:module, LK.GC_CODE_MODULE), (:procedure, LK.GC_CODE_PROCEDURE),
        (Symbol("false"), LK.GC_CODE_FALSE), (:clause, LK.GC_CODE_CLAUSE)
    )
        @test set(v) && level() == l
    end
    @test !set(Symbol("true")) && level() == LK.GC_CODE_CLAUSE
    @test LK.PL_exception(ld, 0) != 0                           # domain_error(gc_code, true)
    LK.PL_clear_exception(ld)
end
