# ORIGINAL: S13ORDER2 - the order of the answers of the enumerations over a table, against swipl 11.0.4.
#   * ROWS: test_s13order2_swipl.pl is consulted by the kernel; every answer is compared with swipl's (test_s13order2_swipl.out).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TO2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_to2s(x) = lk_sym(_TO2, Symbol(x))

# the single answer of `name/1` of `user`, as text
function _to2_row(gd, ld, name::String)::String
    proc = LK.isCurrentProcedure(sym_key(_to2s(name)), 1, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_TO2, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        t = only(lk_answers(ld, (a:a)...))
        kind(t) === SYM ? sym_text(t) : "not an atom"
    elseif rc == LK.PL_S_EXCEPTION
        "exception"
    else
        "failed"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

# The module table as it lies: a module's place in the enumeration is its bucket, which is its name's atom handle hashed (pl-table.h
# pointerHashValue), or the next free one (printed when the o_modules row differs, to say which module takes a place of `print` or `user`).
function _to2_module_table(gd)
    kvs = gd.modules.order.kvs
    println(stderr, "  module table: size ", kvs.len)
    for i in 0:(kvs.len - 1)
        w = LK.htable_name(kvs, i)
        w == LK.NULL_KEY && continue
        m = gd.modules.modules[Int(LK.htable_value(kvs, i))]
        println(
            stderr,
            "  bucket ",
            i,
            " home ",
            LK.pointerHashValue(w, kvs.len),
            " handle ",
            w,
            " ",
            sym_text(m.name)
        )
    end
end

@testset "S13ORDER2: the rows == swipl 11.0.4, through a program" begin
    gd = LK.PL_global_data{_TO2}()
    ld = LK.PL_local_data{_TO2}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13order2_swipl.pl"))
    @test st === :ok
    expected = readlines(joinpath(@__DIR__, "test_s13order2_swipl.out"))
    @test length(expected) == 14
    for line in expected
        name, answer = split(line, ' '; limit=2)
        got = _to2_row(gd, ld, String(name))
        @test "$name $got" == "$name $answer"
        name == "o_modules" && got != answer && _to2_module_table(gd)
    end
    @test LK.live_states(ld) == 0       # every walk gave its state back, the ones cut off by memberchk/2 and once/1 too
end
