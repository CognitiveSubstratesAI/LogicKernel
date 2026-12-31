# ORIGINAL: S13OWE2 — integers past the tagged range and past int64 through evaluation, comparison and format/2.
#   * The rows of test_s13owe2_swipl.pl, consulted by the kernel, against swipl 11.1.0's answers, captured in test_s13owe2_swipl.out
#     (af9e2e7e: `swipl -q -f none -F none -g go,halt test_s13owe2_swipl.pl`). They run in order in one database.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the rows go through the term type's integers and text: src/pl-gmp.jl, src/pl-arith.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"The answer of row `id`, as `answer_atom/2` gives it; `raised` or `failed` when it gives none."
function _ow_row(gd, ld, id::String)::String
    proc = LK.isCurrentProcedure(LK.sym_key(_rs("answer_atom")), 2, LK.MODULE_user(gd))
    proc === nothing && return "undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 2)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, _rs(id), pvm)
    LK.putSlotValue!(ld, a + 2, _rv(1), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        sym_text(lk_answer(ld, a + 1))
    elseif rc == LK.PL_S_EXCEPTION
        "raised"
    else
        "failed"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_discard_foreign_frame(ld, fid)
    return out
end

"A database with the text `src` consulted from a file `s13owe2.pl` in a directory of its own."
function _ow_consulted(src::String)
    gd = LK.PL_global_data{_R}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_R}(gd)
    ld.GD = gd
    f = joinpath(realpath(mktempdir()), "s13owe2.pl")
    write(f, src)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    return gd, ld
end

const _OW_SRC = read(joinpath(@__DIR__, "test_s13owe2_swipl.pl"), String)

@testset "s13owe2 rows == swipl 11.1.0" begin
    expected = readlines(joinpath(@__DIR__, "test_s13owe2_swipl.out"))
    @test length(expected) == count(startswith("row("), split(_OW_SRC, '\n'))
    gd, ld = _ow_consulted(_OW_SRC)
    for line in expected
        id, answer = split(line, ' '; limit=2)
        @test "$id $(_ow_row(gd, ld, String(id)))" == "$id $answer"
    end
end
