# ORIGINAL: S13DIVFLAG3 — the repairs of os/pl-glob.c, os/pl-os.c and os/pl-locale.c against swipl-devel 18168e629eab: the order of
# directory_files/2, the home directory asked once (`GD->os.myhome`), a variable longer than PATH_MAX, the flag `tmp_dir` of the engine, the
# clocks under the flag `mitigate_spectre`, `FreeMemory`'s limit, the generator's flag per engine, `ls_to_wcs`, the lock of the working directory.
# The program's expected values are the answers of swipl 10.1.20 (asked live as well when `swipl` is on PATH); the white-box rows say why.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _DF3 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _DF3_SWIPL =
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")

const _DF3_PL = raw"""
s13df3_row(N, R) :- catch(t(N, R0), E, R0 = raised(E)), !, term_to_atom(R0, R).
s13df3_row(_, failed).
err(G, F) :- catch(G, error(F, _), true).
big(N, V) :- numlist(1, N, L), findall(a, member(_, L), As), atomic_list_concat(As, V).
cut(T, R) :- X is T*50000, ( abs(X-round(X)) < 0.001 -> R = cut ; R = X ).
t(1, R) :- getenv('HOME', H), expand_file_name('~', A), setenv('HOME', '/tmp/s13df3'), expand_file_name('~', B), setenv('HOME', H), ( A == B -> R = same ; R = B ).
t(2, R) :- err(expand_file_name('$SNONE', _), R).
t(3, R) :- big(4090, V), setenv('SBIG', V), err(expand_file_name('$SBIG/abcdefgh', _), R).
t(4, R) :- big(5000, V), setenv('SHUGE', V), err(expand_file_name('$SHUGE', _), R).
t(5, R) :- thread_create(true, T), thread_join(T), set_prolog_flag(tmp_dir, '/var/tmp'), tmp_file(x, F), ( sub_atom(F, 0, _, _, '/var/tmp/swipl_x_') -> R = own ; R = F ).
t(6, R) :- set_prolog_flag(mitigate_spectre, true), get_time(T), cut(T, A), C is cputime, cut(C, B), statistics(process_cputime, P), cut(P, D), set_prolog_flag(mitigate_spectre, false), R = [A, B, D].
t(7, R) :- statistics(memory, R).
t(8, R) :- err(directory_files('/s13df3_no_such_directory', _), R).
t(9, R) :- err(directory_files('/dev/null', _), R).
"""

const _DF3_EXPECTED = String[
    "same",
    "existence_error(variable,'SNONE')",
    "representation_error(max_path_length)",
    "existence_error(variable,'SHUGE')",
    "own",
    "[cut,cut,cut]",
    "[0,-1]",
    "existence_error(file,'/s13df3_no_such_directory')",
    "existence_error(directory,'/dev/null')"
]

# the answer of s13df3_row(N, R) as text
function df3_row(gd, ld, n::Int)::String
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(_DF3, :s13df3_row)), 2, LK.MODULE_user(gd)
    )
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_int64(ld, a, n)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    out = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        String(sym_text(lk_answers(ld, a + 1)[1]))
    else
        "no answer"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

"A new database and an engine on it."
function df3_dbs()
    gd = LK.PL_global_data{_DF3}()
    return gd, LK.PL_local_data{_DF3}(gd)
end

@testset "home, variables, tmp_dir, clocks, directories == swipl 10.1.20" begin
    mktempdir() do dir
        path = joinpath(dir, "s13df3.pl")
        write(path, _DF3_PL)
        if _DF3_SWIPL !== nothing
            goal = "consult('$path'), forall(between(1, 9, N), (s13df3_row(N, R), write(R), nl)), halt"
            cmd = `$_DF3_SWIPL -q -f none -F none -g $goal -t halt`
            @test readlines(pipeline(cmd; stdin=devnull)) == _DF3_EXPECTED
        end
        gd, ld = df3_dbs()
        st, _ = LK.load_file!(gd, ld, path)
        @test st === :ok
        withenv("SBIG" => nothing, "SHUGE" => nothing) do
            for n in 1:9
                @test (n, df3_row(gd, ld, n)) == (n, _DF3_EXPECTED[n])
            end
        end
    end
end

@testset "the names of a directory come in the order readdir(3) gives" begin
    mktempdir() do dir
        for i in (7, 3, 11, 1, 9, 5, 12, 2, 10, 4, 8, 6)
            write(joinpath(dir, "f$i"), "")
        end
        names = LK._readdir_names(dir)
        @test names == readlines(`ls -U -a $dir`)               # the directory's own order (GNU ls -U)
        @test issubset([".", ".."], names) && length(names) == 14
        if _DF3_SWIPL !== nothing
            goal = "directory_files('$dir', L), forall(member(X, L), (write(X), nl)), halt"
            cmd = `$_DF3_SWIPL -q -f none -F none -g $goal -t halt`
            @test readlines(pipeline(cmd; stdin=devnull)) == names
        end
        @test LK._readdir_names(joinpath(dir, "none")) == Base.Libc.ENOENT
        @test LK._readdir_names(joinpath(dir, "f1")) == Base.Libc.ENOTDIR
    end
end

@testset "a byte outside UTF-8 is its own code point (PL_utf8_code_point)" begin
    bad = String(UInt8[0x61, 0xe9, 0x58])
    @test LK._glob_codes(bad) == [0x61, 0xe9, 0x58]
    @test LK._glob_codes("aé\0b") == [0x61, 0xe9]
    @test LK.utf8_path_lwr(bad) == "aéx"
    @test LK.utf8_path_lwr("ÀB/c") == "àb/c"
end

@testset "the home directories are kept in the database (GD->os.myhome, fred, fredshome)" begin
    gd, ld = df3_dbs()
    @test gd.os_myhome === nothing && gd.os_fred === nothing
    withenv("HOME" => "/s13/home") do
        @test LK.expandVars(ld, "~/x") == "/s13/home/x"
    end
    withenv("HOME" => "/s13/other") do
        @test LK.expandVars(ld, "~/x") == "/s13/home/x"
        gd2, ld2 = df3_dbs()
        @test LK.expandVars(ld2, "~/x") == "/s13/other/x"       # another database asks for itself
    end
    root = LK._getpwnam_dir(
        "root", LK._passwd_dir_offset(Sys.islinux(), Sys.isapple(), Sys.WORD_SIZE)
    )
    @test LK.expandVars(ld, "~root") == root && gd.os_fred == ("root", root)
    gd.os_fred = ("root", "/s13/root")                          # the second question is answered from the pair
    @test LK.expandVars(ld, "~root") == "/s13/root"
end

@testset "PL_cwd, is_cwd and PL_changed_cwd take L_OS; the directory table takes none (pl-os.c)" begin
    gd, ld = df3_dbs()
    m = gd.mutexes[LK.L_OS + 1]
    for f in (() -> LK.PL_cwd(ld), () -> LK.is_cwd(ld, "/"), () -> LK.PL_changed_cwd(ld))
        n0 = m.count
        f()
        @test m.count == n0 + 1
        @test !LK.holdsLock(gd, LK.L_OS)
    end
    n0 = m.count
    LK.canonicaliseDir(gd, "/")
    @test m.count == n0
end

@testset "the generator is seeded once per engine (LD->os.rand_initialised)" begin
    gd, ld = df3_dbs()
    other = LK._bare_local_data(gd)
    LK._PL_Random(ld)
    @test ld.os_rand_initialised && !other.os_rand_initialised
end

@testset "FreeMemory is the soft limit RLIMIT_DATA (swipl under ulimit -d 2000000: statistics(memory, [0,2048000000]))" begin
    lim = Ref((UInt64(0), UInt64(0)))
    @test ccall(:getrlimit, Cint, (Cint, Ref{NTuple{2, UInt64}}), LK.RLIMIT_DATA, lim) == 0
    soft, hard = lim[]
    want = UInt64(1) << 46                                      # far above what the process uses
    if hard >= want
        ccall(
            :setrlimit,
            Cint,
            (Cint, Ref{NTuple{2, UInt64}}),
            LK.RLIMIT_DATA,
            Ref((want, hard))
        )
        try
            @test LK.FreeMemory() == Int(want)
        finally
            ccall(
                :setrlimit,
                Cint,
                (Cint, Ref{NTuple{2, UInt64}}),
                LK.RLIMIT_DATA,
                Ref((soft, hard))
            )
        end
    end
end

# LK-ONLY: no locale of the host has such a string; read from pl-locale.c:94-107 (LSTR_MAX 16, `in` is the part not converted)
@testset "ls_to_wcs: 15 characters, and the message for what it cannot convert" begin
    @test LK.ls_to_wcs(UInt8[], ".") == ""
    @test LK.ls_to_wcs(Vector{UInt8}("a"^15), ".") == "a"^15
    mktemp() do _, io
        got = redirect_stderr(io) do
            (
                LK.ls_to_wcs(Vector{UInt8}("a"^16 * "bc"), "."),
                LK.ls_to_wcs(UInt8[0x61, 0xff, 0x62], ",")
            )
        end
        @test got == (".", ",")
        seekstart(io)
        @test read(io) == vcat(
            codeunits("Illegal locale string: bc\nIllegal locale string: "),
            UInt8[0xff, 0x62, 0x0a]
        )
    end
end
