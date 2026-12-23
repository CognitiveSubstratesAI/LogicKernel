# ORIGINAL: PLAT8's rows for src/wrap-gcc.jl — `main` of swipl-devel src/wrap-gcc.c at 18168e629eab (the pin). It is a build-time
# program of the PGO build (a compiler wrapper, not part of the swipl binary), so swipl 10.1.20 cannot be asked about it from
# Prolog: every expected value is hand-written from the C text, each testset names the lines it follows (wrap-gcc.c:49-93).
# test/core_lang/test_plat8.jl: no term type (file names, wait statuses and process calls only); the process calls are injected, plus
# a few rows that run the real `sh` and a real `rename` in a temporary directory.
#   * the usage error (54-57), the cut of the tag out of the name after `-o` (61-77: every occurrence, repeated until none is left),
#     the rewritten command line (the compiler sees the temporary name), the rename on status 0 only when a `-o` was seen (82-89),
#     the exit code (90), the signal re-sent to this process (91) and the `-1` of a stopped or odd status (92);
#   * the wait-status macros (glibc bits.h), the real compiler call (`sh` as the program), the real `rename`.
# Mutation-tested by tools/mutants/PLAT8.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# a driver: runs `wrapgcc_main` with recorders; answers (code, spawned argv list, renames, kills, error text)
function _p8_run(argv::Vector{String}, status::Int; rename_result=nothing)
    spawned = Vector{Vector{String}}()
    renames = Vector{Tuple{String, String}}()
    kills = Int[]
    errs = String[]
    code = LK.wrapgcc_main(
        argv,
        a -> (push!(spawned, copy(a)); status),
        (f, t) -> (push!(renames, (f, t)); rename_result),
        s -> (push!(kills, s); nothing),
        t -> (push!(errs, t); nothing)
    )
    return (code, spawned, renames, kills, join(errs))
end

@testset "PLAT8 wrap-gcc main: the usage error (wrap-gcc.c:54-57)" begin
    # UNVERIFIED on the kernel: gate decides
    for argv in (["wrap-gcc"], ["wrap-gcc", "_pgo"])
        code, spawned, renames, kills, err = _p8_run(argv, 0)
        @test code == 1                                                  # return 1
        @test err == "Usage: wrap-gcc pgo_tag /path/to/gcc args...\n"    # fprintf(stderr, "Usage: %s ...", argv[0])
        @test isempty(spawned) && isempty(renames) && isempty(kills)     # nothing ran
    end
    # three words are enough: the compiler is called with no arguments
    code, spawned, _, _, err = _p8_run(["wrap-gcc", "_pgo", "gcc"], 0)
    @test code == 0
    @test spawned == [["gcc"]]
    @test err == ""
    # the name in the message is argv[0], whatever it is
    _, _, _, _, err2 = _p8_run(["/opt/x/wrapper"], 0)
    @test err2 == "Usage: /opt/x/wrapper pgo_tag /path/to/gcc args...\n"
end

@testset "PLAT8 wrap-gcc main: the name after -o loses the tag (wrap-gcc.c:61-77)" begin
    # UNVERIFIED on the kernel: gate decides
    # one occurrence: the compiler writes `a.o`, then it is renamed to `a_pgo.o`
    code, spawned, renames, _, _ = _p8_run(
        ["wrap-gcc", "_pgo", "gcc", "-c", "-o", "a_pgo.o", "x.c"], 0
    )
    @test code == 0
    @test spawned == [["gcc", "-c", "-o", "a.o", "x.c"]]             # argv[i] = tempfile
    @test renames == [("a.o", "a_pgo.o")]                            # rename(tempfile, outfile)

    # every occurrence goes: a directory and a file name both carry the tag
    _, spawned, renames, _, _ = _p8_run(
        ["wrap-gcc", "_pgo", "gcc", "-o", "d_pgo/a_pgo.o"], 0
    )
    @test spawned == [["gcc", "-o", "d/a.o"]]
    @test renames == [("d/a.o", "d_pgo/a_pgo.o")]

    # the cut is repeated until none is left: cutting "ab" from "aabb" leaves "ab", cut again leaves ""
    _, spawned, renames, _, _ = _p8_run(["wrap-gcc", "ab", "gcc", "-o", "aabb"], 0)
    @test spawned == [["gcc", "-o", ""]]
    @test renames == [("", "aabb")]
    # the tag at the start, and at the very end
    _, spawned, _, _, _ = _p8_run(["wrap-gcc", "ab", "gcc", "-o", "abx"], 0)
    @test spawned == [["gcc", "-o", "x"]]
    _, spawned, _, _, _ = _p8_run(["wrap-gcc", "ab", "gcc", "-o", "xab"], 0)
    @test spawned == [["gcc", "-o", "x"]]
    # a tag that is the whole name
    _, spawned, _, _, _ = _p8_run(["wrap-gcc", "ab", "gcc", "-o", "ab"], 0)
    @test spawned == [["gcc", "-o", ""]]
    # the tag is matched as text: a longer or a partial occurrence stays
    _, spawned, _, _, _ = _p8_run(["wrap-gcc", "_pgo", "gcc", "-o", "a_pg.o"], 0)
    @test spawned == [["gcc", "-o", "a_pg.o"]]
    # a multibyte name: the bytes cut are those of the tag
    _, spawned, renames, _, _ = _p8_run(["wrap-gcc", "_é", "gcc", "-o", "ä_é.o"], 0)
    @test spawned == [["gcc", "-o", "ä.o"]]
    @test renames == [("ä.o", "ä_é.o")]

    # a name without the tag: the temporary name is the name, and the rename is still made (rename(a, a))
    _, spawned, renames, _, _ = _p8_run(["wrap-gcc", "_pgo", "gcc", "-o", "plain.o"], 0)
    @test spawned == [["gcc", "-o", "plain.o"]]
    @test renames == [("plain.o", "plain.o")]

    # only the word after "-o" is touched: other words that hold the tag stay
    _, spawned, _, _, _ = _p8_run(
        ["wrap-gcc", "_pgo", "gcc", "x_pgo.c", "-o", "a_pgo.o", "-I_pgo"], 0
    )
    @test spawned == [["gcc", "x_pgo.c", "-o", "a.o", "-I_pgo"]]

    # the tag is argv[2], the compiler argv[3]: neither is rewritten
    _, spawned, _, _, _ = _p8_run(["wrap-gcc", "_pgo", "g_pgo.cc", "-o", "a.o"], 0)
    @test spawned == [["g_pgo.cc", "-o", "a.o"]]

    # an empty tag: the kernel cuts nothing, the name is unchanged
    code, spawned, renames, _, _ = _p8_run(["wrap-gcc", "", "gcc", "-o", "a.o"], 0)
    @test code == 0
    @test spawned == [["gcc", "-o", "a.o"]]
    @test renames == [("a.o", "a.o")]
end

@testset "PLAT8 wrap-gcc main: which words are the -o (wrap-gcc.c:61-76)" begin
    # UNVERIFIED on the kernel: gate decides
    # two -o: both names are cut, the rename is for the last one (outfile and tempfile are overwritten)
    code, spawned, renames, _, _ = _p8_run(
        ["wrap-gcc", "_pgo", "gcc", "-o", "a_pgo.o", "-o", "b_pgo.o"], 0
    )
    @test code == 0
    @test spawned == [["gcc", "-o", "a.o", "-o", "b.o"]]
    @test renames == [("b.o", "b_pgo.o")]

    # a -o with nothing after it: no name, no rename; the exit code of the compiler decides
    code, spawned, renames, _, _ = _p8_run(["wrap-gcc", "_pgo", "gcc", "x.c", "-o"], 0)
    @test code == 0
    @test spawned == [["gcc", "x.c", "-o"]]
    @test isempty(renames)

    # "-o" after "-o" is the NAME (the dash_o branch is tested first): it holds no tag, the rename is (-o, -o)
    _, spawned, renames, _, _ = _p8_run(["wrap-gcc", "_pgo", "gcc", "-o", "-o"], 0)
    @test spawned == [["gcc", "-o", "-o"]]
    @test renames == [("-o", "-o")]
    # ... and the word after that name is no -o's argument
    _, spawned, renames, _, _ = _p8_run(
        ["wrap-gcc", "_pgo", "gcc", "-o", "-o", "x_pgo.c"], 0
    )
    @test spawned == [["gcc", "-o", "-o", "x_pgo.c"]]
    @test renames == [("-o", "-o")]

    # strcmp(argv[i], "-o") is an exact match: "-oa_pgo.o", "-O" and "--o" are no -o
    _, spawned, renames, _, _ = _p8_run(
        ["wrap-gcc", "_pgo", "gcc", "-oa_pgo.o", "-O", "--o", "x_pgo.o"], 0
    )
    @test spawned == [["gcc", "-oa_pgo.o", "-O", "--o", "x_pgo.o"]]
    @test isempty(renames)
end

@testset "PLAT8 wrap-gcc main: the compiler's status (wrap-gcc.c:78-93)" begin
    # UNVERIFIED on the kernel: gate decides
    # status 0 without -o: no rename, exit 0 (WIFEXITED, WEXITSTATUS = 0)
    code, _, renames, kills, _ = _p8_run(["wrap-gcc", "_pgo", "gcc", "-c", "x.c"], 0)
    @test code == 0 && isempty(renames) && isempty(kills)

    # the compiler's exit code is the result, and nothing is renamed even with a -o (status != 0)
    code, _, renames, kills, _ = _p8_run(
        ["wrap-gcc", "_pgo", "gcc", "-o", "a_pgo.o"], 1 << 8
    )
    @test code == 1 && isempty(renames) && isempty(kills)
    code, _, renames, _, _ = _p8_run(["wrap-gcc", "_pgo", "gcc", "-o", "a_pgo.o"], 77 << 8)
    @test code == 77 && isempty(renames)
    code, _, _, _, _ = _p8_run(["wrap-gcc", "_pgo", "gcc", "-c"], 255 << 8)
    @test code == 255

    # a signal: the signal is sent to this process (kill(getpid(), WTERMSIG)); main returns -1 when it came back
    code, _, renames, kills, _ = _p8_run(["wrap-gcc", "_pgo", "gcc", "-o", "a_pgo.o"], 9)
    @test code == -1
    @test kills == [9]
    @test isempty(renames)                                           # a killed compile is not moved into place
    code, _, _, kills, _ = _p8_run(["wrap-gcc", "_pgo", "gcc"], 11)
    @test code == -1 && kills == [11]
    code, _, _, kills, _ = _p8_run(["wrap-gcc", "_pgo", "gcc"], 126)  # 0x7e: the largest signal number
    @test code == -1 && kills == [126]

    # a stopped status (0x7f in the low bits) is neither exited nor signalled: -1 and no kill
    code, _, renames, kills, _ = _p8_run(
        ["wrap-gcc", "_pgo", "gcc", "-o", "a_pgo.o"], Int(0x137f)
    )
    @test code == -1 && isempty(kills) && isempty(renames)

    # a rename that fails: the message and exit 1 (wrap-gcc.c:83-88)
    code, spawned, renames, _, err = _p8_run(
        ["wrap-gcc", "_pgo", "gcc", "-o", "a_pgo.o"], 0;
        rename_result="No such file or directory"
    )
    @test code == 1
    @test err == "ERROR: moving a.o to a_pgo.o failed: No such file or directory\n"
    @test renames == [("a.o", "a_pgo.o")]
    @test length(spawned) == 1
end

@testset "PLAT8 wrap-gcc: the wait-status macros (glibc bits.h; wrap-gcc.c:90-91)" begin
    # UNVERIFIED on the kernel: gate decides
    @test LK._wait_wifexited(0) && LK._wait_wifexited(3 << 8) &&
        LK._wait_wifexited(255 << 8)
    @test !LK._wait_wifexited(9) && !LK._wait_wifexited(1) && !LK._wait_wifexited(Int(0x7f))
    @test LK._wait_wexitstatus(0) == 0
    @test LK._wait_wexitstatus(3 << 8) == 3
    @test LK._wait_wexitstatus(255 << 8) == 255
    @test LK._wait_wexitstatus((3 << 8) | 9) == 3                    # only bits 8-15
    @test !LK._wait_wifsignaled(0)                                   # exited
    @test !LK._wait_wifsignaled(3 << 8)
    @test LK._wait_wifsignaled(1) && LK._wait_wifsignaled(9) &&
        LK._wait_wifsignaled(Int(0x7e))
    @test !LK._wait_wifsignaled(Int(0x7f))                                # stopped, not signalled
    @test LK._wait_wifsignaled(0x80 | 9)                             # the core-dump bit does not matter
    @test LK._wait_wtermsig(9) == 9
    @test LK._wait_wtermsig(0x80 | 11) == 11                         # low seven bits
    @test LK._wait_wtermsig(3 << 8 | 15) == 15
end

@testset "PLAT8 wrap-gcc: the real compiler call, rename and signal text (wrap-gcc.c:78-89)" begin
    # UNVERIFIED on the kernel: gate decides
    @test LK._wrapgcc_spawn_wait(["sh", "-c", "exit 0"]) == 0
    @test LK._wrapgcc_spawn_wait(["sh", "-c", "exit 3"]) == 3 << 8
    @test LK._wrapgcc_spawn_wait(["sh", "-c", "exit 255"]) == 255 << 8
    @test LK._wrapgcc_spawn_wait(["sh", "-c", "kill -9 \$\$"]) == 9
    @test LK._wrapgcc_spawn_wait(["no-such-program-plat8-xyz"]) == 127 << 8
    # the arguments after the program reach it
    @test LK._wrapgcc_spawn_wait(["sh", "-c", "test \"\$1\" = abc", "name", "abc"]) == 0
    @test LK._wrapgcc_spawn_wait(["sh", "-c", "test \"\$1\" = abc", "name", "abd"]) ==
        1 << 8

    mktempdir() do d
        a = joinpath(d, "a.txt")
        b = joinpath(d, "b.txt")
        write(a, "x")
        @test LK._wrapgcc_rename(a, b) === nothing
        @test !isfile(a) && read(b, String) == "x"
        write(a, "y")
        @test LK._wrapgcc_rename(a, b) === nothing                   # rename(2) replaces the target
        @test read(b, String) == "y"
        @test LK._wrapgcc_rename(joinpath(d, "none"), b) == Libc.strerror(Libc.ENOENT)
        @test LK._wrapgcc_rename(joinpath(d, "none"), b) == "No such file or directory"

        # the text goes to the standard error
        f = joinpath(d, "err.txt")
        open(f, "w") do io
            redirect_stderr(io) do
                LK._wrapgcc_err("ERROR: text\n")
            end
        end
        @test read(f, String) == "ERROR: text\n"
    end
end

@testset "PLAT8 wrap-gcc main: the whole program on a real `sh` as the compiler (wrap-gcc.c:49-93)" begin
    # UNVERIFIED on the kernel: gate decides
    mktempdir() do d
        out = joinpath(d, "o_plat8.out")                             # a tag no mktempdir name can hold
        tmp = joinpath(d, "o.out")                                   # the tag cut out
        # sh -c 'echo built > "$2"' name -o <tmp>: writes the file it is told to
        script = "echo built > \"\$2\""
        code = LK.wrapgcc_main([
            "wrap-gcc", "_plat8", "sh", "-c", script, "name", "-o", out
        ])
        @test code == 0
        @test isfile(out) && strip(read(out, String)) == "built"     # moved into place under the name asked for
        @test !isfile(tmp)                                           # the temporary name is gone

        # a compile that fails leaves the old output as it was and reports the compiler's code
        write(out, "old")
        code = LK.wrapgcc_main([
            "wrap-gcc",
            "_plat8",
            "sh",
            "-c",
            "echo new > \"\$2\"; exit 4",
            "name",
            "-o",
            out
        ])
        @test code == 4
        @test read(out, String) == "old"                             # the rename was not made
        @test strip(read(tmp, String)) == "new"                      # the compiler's partial output stays under the temporary name
        rm(tmp)

        # no -o: nothing to move, the code is the compiler's
        @test LK.wrapgcc_main(["wrap-gcc", "_plat8", "sh", "-c", "exit 5"]) == 5
        @test LK.wrapgcc_main(["wrap-gcc", "_plat8", "sh", "-c", "exit 0"]) == 0
    end
    # the usage error through the real standard error
    mktempdir() do d
        f = joinpath(d, "err.txt")
        code = open(f, "w") do io
            redirect_stderr(io) do
                LK.wrapgcc_main(["wrap-gcc"])
            end
        end
        @test code == 1
        @test read(f, String) == "Usage: wrap-gcc pgo_tag /path/to/gcc args...\n"
    end
end
