# ORIGINAL: S13FIXD2 — answers of small programs of the core language that differed from swipl 11.1.0's: the rows of
# test_s13fixd2_swipl.pl, consulted by the kernel, against swipl's answers, captured in test_s13fixd2_swipl.out (af9e2e7e:
# `swipl -q -f none -F none -g go,halt test_s13fixd2_swipl.pl`, in an empty directory). They run in order.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — `gnd_value_key` is the reference term type's, the frames and the reader are every type's: src/pl-wam.jl, src/pl-read.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"The answer of row `id`, as `answer_atom/2` gives it; `raised` or `failed` when it gives none."
function _fd_row(gd, ld, id::String)::String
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

@testset "s13fixd2 rows == swipl 11.1.0" begin
    expected = readlines(joinpath(@__DIR__, "test_s13fixd2_swipl.out"))
    @test length(expected) == 10
    gd = LK.PL_global_data{_R}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_R}(gd)
    ld.GD = gd
    # a copy, so that nothing is written next to the test file
    f = joinpath(realpath(mktempdir()), "s13fixd2.pl")
    write(f, read(joinpath(@__DIR__, "test_s13fixd2_swipl.pl"), String))
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    cd(dirname(f)) do                                   # the rows write files and load them
        for line in expected
            id, answer = split(line, ' '; limit=2)
            @test "$id $(_fd_row(gd, ld, String(id)))" == "$id $answer"
        end
    end
end
