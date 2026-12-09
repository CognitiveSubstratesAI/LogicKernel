# ORIGINAL: CLAPROC2 white-box rows (audit D-1333 (a)) — pl-trace.c `set_max_len` (:893 at the pin 18168e62). LK-only: a `static` helper of
# `helpTrace`, so swipl cannot be asked; the expected values are HAND-WRITTEN from the C:
#     static void set_max_len(int *i, const char *s) { size_t len = strlen(s); if ( len > (int)*i ) *i = (int)len; }
# # UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# test/core_lang/test_set_max_len.jl — the function takes no term, so the three term types give the same rows (it is a plain `using` file):
#   * the width grows to the string's byte length and never shrinks, an equal length leaves it as it was;
#   * `strlen`'s length: the bytes before the first NUL, a multi-byte character counts its bytes (not its characters);
#   * the C comparison is `size_t > int`: a negative width is converted to a huge size_t, so it is never replaced (kept, not "fixed");
#   * the `helpTrace` use: the widths of the left and right key and comment columns after the table's rows (pl-trace.c:933-943).
# Mutation-tested by tools/mutants/CLAPROC2.py.
using Test, LogicKernel
const LK = LogicKernel

@testset "set_max_len (pl-trace.c:893)" begin
    w(i, s) = (r=Ref{Cint}(i); LK.set_max_len(r, s); r[])

    @testset "grows, never shrinks" begin
        @test w(0, "abc") == 3
        @test w(2, "abc") == 3
        @test w(3, "abc") == 3        # equal: unchanged
        @test w(5, "abc") == 5        # longer width kept
        @test w(0, "") == 0
        @test w(7, "") == 7
    end

    @testset "strlen's length" begin
        @test w(0, "ab\0cdef") == 2   # up to the first NUL
        @test w(0, "\0") == 0
        @test w(1, "\0abc") == 1
        @test w(0, "é") == 2     # one character, two UTF-8 bytes
        @test w(0, "éé") == 4
        @test w(3, "é") == 3     # 2 bytes does not exceed 3
    end

    @testset "size_t > int: a negative width is huge" begin
        @test w(-1, "abc") == -1      # (size_t)-1 is the largest: nothing is longer
        @test w(-1, "") == -1
        @test w(typemin(Cint), "abc") == typemin(Cint)
    end

    @testset "the return value is nothing and the width is the Ref's" begin
        r = Ref{Cint}(1)
        @test LK.set_max_len(r, "abcd") === nothing
        @test r[] == 4
    end

    @testset "helpTrace's four widths (pl-trace.c:933-943)" begin
        rows = (("+", "set spy point"), ("-", "clear spy point"),
            ("/c|e|r|f|u|a goal", "find goal at port"),
            (".", "repeat find"), ("c (ret, space)", "creep to next port"))
        lkw, lcw, rkw, rcw = (Ref{Cint}(0) for _ in 1:4)
        for k in 1:2:length(rows)
            LK.set_max_len(lkw, rows[k][1])
            LK.set_max_len(lcw, rows[k][2])
            if k + 1 <= length(rows)
                LK.set_max_len(rkw, rows[k + 1][1])
                LK.set_max_len(rcw, rows[k + 1][2])
            end
        end
        # left column: rows 1, 3, 5; right column: rows 2, 4
        @test lkw[] == length("/c|e|r|f|u|a goal")
        @test lcw[] == max(
            length("set spy point"),
            length("find goal at port"),
            length("creep to next port")
        )
        @test rkw[] == 1
        @test rcw[] == length("clear spy point")
    end
end
