# ORIGINAL: the repairs the sequences of calls found (s13oddio_common.jl): every stream has a locale (pl-stream.c Snew),
# and peek_string/3 on a wchar_t stream.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13oddio_common.jl"))

@testset "S13ODDIO repairs == swipl" begin
    _oio_check(8, 5)
end

# A FORCED DIFFERENCE (pl-file.jl pl_peek_string3_va): more characters asked than a wchar_t stream holds. We answer the
# characters there are; swipl 11.1.0 counts the bytes, so it has no defined answer to compare with.
@testset "S13ODDIO peek_string past the end of a wchar_t stream" begin
    gd = LK.PL_global_data{_OIO}()
    ld = LK.PL_local_data{_OIO}(gd)
    dir = mktempdir()
    file = joinpath(dir, "w.pl")
    write(
        file,
        """
        wpeek(L) :- open(w, write, W, [type(binary)]), maplist(put_byte(W), [97,0,0,0,98,0,0,0]), close(W),
            open(w, read, S, [encoding(wchar_t)]), peek_string(S, 50, X), close(S), string_length(X, L).
        """
    )
    st, ball = LK.load_file!(gd, ld, file)
    @test st === :ok && ball === nothing
    answers = cd(dir) do
        goal = LK.mk_expr(_OIO, _OIO[lk_sym(_OIO, :wpeek), lk_var(_OIO, UInt64(1))])
        [Int(lk_value(LK.child(a, 2))) for a in LK.query_answers(ld, goal)]
    end
    @test answers == [2]
end
