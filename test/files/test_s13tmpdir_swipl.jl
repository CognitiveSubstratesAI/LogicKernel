# ORIGINAL: a differential of tmp_directory/2 (os/pl-files.c, os/pl-os.c of 10.1.21, swipl-devel 01dbb5e14)
# test/files/test_s13tmpdir_swipl.jl — one program (test_s13tmpdir_swipl.pl: rows t(Name, Line)), the kernel's lines compared with
# test_s13tmpdir_swipl.out, written by swipl 11.1.0 (af9e2e7e); a swipl on PATH before 10.1.21 has no tmp_directory/2: no live run.
# The second and third testsets are white-box: the kind of an entry of the registry, and what the halt removes (swipl 11.1.0,
# asked with nested temporary directories, leaves only the one that holds a file of the user).
# NOT RUN on the kernel when written (edit-only): every expectation on the kernel is UNVERIFIED: gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TMD = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _TMD_PL = joinpath(@__DIR__, "test_s13tmpdir_swipl.pl")
const _TMD_OUT = joinpath(@__DIR__, "test_s13tmpdir_swipl.out")
const _TMD_NROWS = 21

"The kernel's lines `NAME ANSWER` of the rows, and the database."
function _tmd_kernel(::Type{T}) where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, ball = LK.load_file!(gd, ld, _TMD_PL)
    @test st === :ok && ball === nothing
    lines = String[]
    for i in 1:_TMD_NROWS
        name = "t" * lpad(i, 2, '0')
        g = LK.mk_expr(
            T, T[lk_sym(T, :t), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
        )
        q = LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
        n = 0
        for a in LK.query_answers(ld, q)
            n += 1
            push!(lines, name * " " * LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        n == 0 && push!(lines, name * " NOROW")
    end
    return lines, gd
end

@testset "tmp_directory/2 == swipl 11.1.0's answers (the .out), through a program" begin
    want = readlines(_TMD_OUT)
    @test length(want) == _TMD_NROWS
    @test count(contains(" yes("), want) == 12 && count(contains(" ex("), want) == 8
    got, gd = _tmd_kernel(_TMD)
    for (g, w) in zip(got, want)
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
    # delete_directory/1 took its directories out of the registry; t16's directory is there, and t10's, which delete_file/1 removed
    dirs = [n for (n, k) in gd.os_tmp_files if k == LK.TMP_DIRECTORY]
    @test length(dirs) == 2 && count(isdir, dirs) == 1
    LK.RemoveTemporaryFiles(gd)                             # the halt
    @test !any(ispath, dirs) && isempty(gd.os_tmp_files)
end

@testset "the registry: TemporaryDirectory, ForgetTemporaryDirectory, DeleteTemporaryFile (pl-os.c)" begin
    gd = LK.PL_global_data{_TMD}()
    ld = LK.PL_local_data{_TMD}(gd)
    d = LK.TemporaryDirectory(ld, "wb")
    @test d == string(LK.tmp_dir(ld), "/swipl_wb_", Libc.getpid(), "_1")
    @test isdir(d) && (filemode(d) & 0o777) == 0o700        # mkdir(temp, 0700)
    n, _ = LK.TemporaryFile(ld, "wb", "", false)
    f, io = LK.TemporaryFile(ld, "wb", "", true)
    close(io)
    @test gd.os_tmp_files == Dict(d => LK.TMP_DIRECTORY, n => LK.TMP_NAME, f => LK.TMP_FILE)
    @test LK.temporary_kind(gd, d) == LK.TMP_DIRECTORY &&
        LK.temporary_kind(gd, "/none") == 0
    # a directory is no temporary file: neither removed nor forgotten
    @test !LK.DeleteTemporaryFile(gd, d) && isdir(d) && haskey(gd.os_tmp_files, d)
    # only a directory is forgotten
    LK.ForgetTemporaryDirectory(gd, f)
    LK.ForgetTemporaryDirectory(gd, "/none")
    @test length(gd.os_tmp_files) == 3
    LK.ForgetTemporaryDirectory(gd, d)
    @test isdir(d) && !haskey(gd.os_tmp_files, d)
    LK.RemoveTemporaryFiles(gd)
    @test isdir(d) && !ispath(f)                            # a forgotten one stays
    rm(d)
    # no such parent: the errno, and no entry
    @test LK.TemporaryDirectory(ld, "no/such") === LK.ENOENT && isempty(gd.os_tmp_files)
end

@testset "remove_tmp_entries: files first, then the directories until no more can go (pl-os.c)" begin
    mktempdir() do top
        t = Dict{String, Int}()
        # ten directories, each in the one before, and a file in each: any order of the table must do
        d = top
        for i in 1:10
            d = joinpath(d, "d$i")
            mkdir(d)
            t[d] = LK.TMP_DIRECTORY
            touch(joinpath(d, "f"))
            t[joinpath(d, "f")] = isodd(i) ? LK.TMP_FILE : LK.TMP_NAME
        end
        t[joinpath(top, "never made")] = LK.TMP_NAME
        kept = joinpath(top, "kept")
        mkdir(kept)
        touch(joinpath(kept, "user"))
        t[kept] = LK.TMP_DIRECTORY
        LK.remove_tmp_entries(t)
        @test readdir(top) == ["kept"] && readdir(kept) == ["user"]
    end
end
