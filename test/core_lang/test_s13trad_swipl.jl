# ORIGINAL: S13TRAD's gate: the readers of `GD->options.traditional` and `PL_action(PL_ACTION_TRADITIONAL)`, swipl-devel 18168e629eab.
# test/core_lang/test_s13trad_swipl.jl
#   * EXPECTED VALUES, from `swipl -q -f none -F none` (10.1.20), with and without `--traditional`:
#       current_prolog_flag(double_quotes|back_quotes|traditional)  default [string,codes,false], traditional [codes,symbol_char,true]
#       current_op(P, T, system:'.') / system:(:=)                  default 100-yfx / 800-xfx, traditional none
#       term_to_atom(T, 'a \'+\' b')                                default syntax_error(operator_expected), traditional +(a,b)
#   * The flag is written directly into `gd.options` of an SWI-7 database, whose list constants stay `'[|]'` and `[]`: this file is about
#     the readers of the flag alone (`initPrologFlags!` and `initOperators!` are run again with it set). A database made for the option
#     (`traditional_global_data`) is test_s13trad2_swipl.jl's.
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
const _ST = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A database with `--traditional`'s flag set to `traditional`, and a local data of it."
function _st_dbs(traditional::Bool)
    gd = LK.PL_global_data{_ST}()
    ld = LK.PL_local_data{_ST}(gd)
    gd.options.traditional = traditional
    return gd, ld
end

_st_sym(name::String) = lk_sym(_ST, Symbol(name))

"The atom value of the Prolog flag `name` of `gd`."
_st_flag(gd, name::String) = LK.current_prolog_flag_atom(gd, _st_sym(name))

"The term `text` read into a fresh term reference, `nothing` where the read fails."
function _st_read(ld, text::String)
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_chars_to_term(ld, Vector{UInt8}(codeunits(text)), t) || return nothing
    return lk_answers(ld, t)[1]
end

@testset "initPrologFlags! reads the flag" begin
    for (traditional, dq, bq) in
        ((false, "string", "codes"), (true, "codes", "symbol_char"))
        gd, _ = _st_dbs(traditional)
        LK.initPrologFlags!(gd)
        # (`lk_eq`: the alternative term types have no `==`)
        @test lk_eq(_st_flag(gd, "double_quotes"), _st_sym(dq))
        @test lk_eq(_st_flag(gd, "back_quotes"), _st_sym(bq))
        f = LK.current_prolog_flag(gd, "traditional")
        @test f !== nothing && lk_eq(f.a, _st_sym("true")) === traditional
    end
end

@testset "module syntax flags" begin
    v7 = LK.DBLQ_STRING | LK.BQ_CODES | LK.O_RATIONAL_SYNTAX
    for traditional in (false, true)
        gd, _ = _st_dbs(traditional)
        m = LK.lookupModule(gd, _st_sym("s13trad_mod"))
        @test (m.flags & v7) == (traditional ? zero(v7) : v7)
        @test (m.flags & LK.M_CHARESCAPE) != 0
    end
end

@testset "initOperators! reads the flag" begin
    for traditional in (false, true)
        gd, _ = _st_dbs(traditional)
        sys = LK.MODULE_system(gd)
        for name in (".", ":=")                          # drop the definitions made at boot
            LK.defOperator!(
                gd, nothing, sys, _st_sym(name),
                name == "." ? LK.OP_YFX : LK.OP_XFX, Int16(0), true
            )
        end
        LK.initOperators!(gd)
        for (name, priority) in ((".", 100), (":=", 800))
            found, _, p = LK.currentOperator(gd, sys, _st_sym(name), LK.OP_INFIX)
            @test found === !traditional
            found && @test p == priority
        end
    end
end

@testset "a quoted atom as an operator (is_name_token)" begin
    plus = mk_expr(_ST, _ST[_st_sym("+"), _st_sym("a"), _st_sym("b")])
    gd, ld = _st_dbs(false)
    @test _st_read(ld, "a '+' b") === nothing           # a syntax error, as swipl's
    gd, ld = _st_dbs(true)
    r = _st_read(ld, "a '+' b")
    @test r !== nothing && lk_eq(r, plus)
end

@testset "PL_action(PL_ACTION_TRADITIONAL) is setTraditional()" begin
    gd, ld = _st_dbs(false)
    @test_throws LK.NotPortedError LK.PL_action(gd, ld, LK.PL_ACTION_TRADITIONAL)
    @test gd.options.traditional === false              # refused: nothing written
    was = gd.atoms.initialised
    try
        gd.atoms.initialised = false                    # GD->atoms.table == NULL
        @test LK.PL_action(gd, ld, LK.PL_ACTION_TRADITIONAL) === true
        @test gd.options.traditional === true
    finally
        gd.atoms.initialised = was
    end
end
