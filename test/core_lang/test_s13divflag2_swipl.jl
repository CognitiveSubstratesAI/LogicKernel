# ORIGINAL: S13DIVFLAG2 — the Prolog flags the command line sets where upstream's `initPrologFlags` reads `GD->options` and the mask that
# `setEarlyDefines` wrote (pl-init.c:1507, pl-prologflag.c:2548, 2592, 2620): `file_name_case_handling` (`-D`), `xpce` (`--pce`, `--no-pce`),
# `shared_table_space` (`--shared-table-space`). Every expected value is the answer of swipl 10.1.20 (asked live as well when `swipl` is on
# PATH). The flag `abi_version`, which the setup defines, is in test_flaggap1_swipl.jl.
# Then one program: the current locale is the thread's own (pl-locale.c `LD->locale.current`, pl-thread.c copy_local_data), and the errors of
# char_type/2 and code_type/2 both name char_type/2 (pl-ctype.c do_char_type).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))      # `fatal_text`: the process end, behind the halt seam

const _DF2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _DF2_SWIPL =
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
const _DF2_FLAGS = ("file_name_case_handling", "xpce", "shared_table_space")

# the options, and swipl's values of `_DF2_FLAGS` after them (`none`: the flag does not exist)
const _DF2_ROWS = [
    (String[], ["case_sensitive", "none", "1073741824"]),
    (
        ["-Dfile_name_case_handling=case_insensitive"],
        ["case_insensitive", "none", "1073741824"]
    ),
    (
        ["-Dfile_name_case_handling=case_preserving"],
        ["case_preserving", "none", "1073741824"]
    ),
    # a repeated define: the last one wins; `-D name=value` in two arguments
    (
        [
            "-Dfile_name_case_handling=case_preserving", "-D",
            "file_name_case_handling=case_sensitive"
        ],
        ["case_sensitive", "none", "1073741824"]
    ),
    (["--pce"], ["case_sensitive", "true", "1073741824"]),
    (["--no-pce"], ["case_sensitive", "false", "1073741824"]),
    (["--pce=false"], ["case_sensitive", "false", "1073741824"]),
    (["--shared-table-space=1m"], ["case_sensitive", "none", "1048576"])
]

"A flag's value as swipl's `write/1` shows it, `none` where the database has no such flag."
function df2_value(gd, name::String)::String
    f = LK.current_prolog_flag(gd, name)
    f === nothing && return "none"
    return (f.flags & LK.FT_MASK) == LK.FT_INTEGER ? string(f.i) : String(sym_text(f.a))
end

"A database and an engine started with the options `opts`, and the answer of `PL_initialise!`."
function df2_start(opts::Vector{String})
    gd = LK.PL_global_data{_DF2}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_DF2}(gd)
    for sno in (LK.SNO_USER_INPUT, LK.SNO_USER_OUTPUT, LK.SNO_USER_ERROR)
        LK.set_standard_stream!(ld, sno, IOBuffer())
    end
    ok = LK.PL_initialise!(
        gd, ld, vcat(["swipl", "-f", "none", "-F", "none"], opts, ["-t", "halt"])
    )
    return gd, ld, ok
end

@testset "the flags the command line sets are swipl's" begin
    for (opts, want) in _DF2_ROWS
        gd, ld, ok = df2_start(opts)
        @test (opts, ok) == (opts, true)
        @test (opts, [df2_value(gd, n) for n in _DF2_FLAGS]) == (opts, want)
        # the mask the engine reads is the flag's
        @test LK.truePrologFlag(ld, LK.PLFLAG_FILE_CASE) == (want[1] == "case_sensitive")
        @test LK._current_file_name_case_handling(gd) == want[1]
        # the flag stays read-only
        @test (
            LK.current_prolog_flag(gd, "file_name_case_handling").flags & LK.FF_READONLY
        ) != 0
    end
end

@testset "an early define with a value it does not take ends the start (pl-init.c setEarlyDefines, fatalError)" begin
    for value in ("=foo", "")                              # swipl: "Invalid value for -Dfile_name_case_handling: foo", status 134
        gd, _, ok = df2_start(["-Dfile_name_case_handling" * value])
        @test ok === false
        @test gd.halt_exited == [134]
        @test !gd.initialised
    end
end

if _DF2_SWIPL !== nothing
    @testset "the pinned values are swipl's (live)" begin
        # no goal that autoloads: with file names in lower case swipl looks for library/index.pl, which an installation has as INDEX.pl
        goal =
            "forall(($(join(("F = " * f for f in _DF2_FLAGS), " ; "))), " *
            "(current_prolog_flag(F, X) -> writeln(X) ; writeln(none)))"
        for (opts, want) in _DF2_ROWS
            cmd = `$_DF2_SWIPL $opts -q -f none -F none -g $goal -g halt`
            @test (opts, readlines(pipeline(cmd; stdin=devnull))) == (opts, want)
        end
    end
end

const _DF2_PL = raw"""
s13df2_row(N, R) :- catch(t(N, R0), E, R0 = raised(E)), !, term_to_atom(R0, R).
s13df2_row(_, failed).
err(G, F-C) :- catch(G, error(F, context(C, _)), true).
sub(G, R) :- thread_self(M), thread_create((once(G), thread_send_message(M, got(G))), I, []), thread_join(I), thread_get_message(got(G)), arg(1, G, R).
in_child(R) :- locale_create(X, "C", [alias(s13_a), decimal_point('#')]), set_locale(X), current_locale(A), sub(here(B), B), R = [A, B].
here(L) :- current_locale(L).
t(01, R) :- current_locale(R).
t(02, R) :- sub(in_child(X), X), current_locale(L), R = [X, L].
t(03, R) :- locale_create(_, "C", [alias(s13_b)]), set_locale(s13_b), sub(here(A), A), set_locale(default), sub(here(B), B), R = [A, B].
t(04, R) :- locale_property(current_locale, alias(A)), R = A.
t(05, R) :- err(code_type(_, _), R).
t(06, R) :- err(code_type(a, foo), R).
t(07, R) :- err(char_type(a, 3), R).
t(08, R) :- err(code_type(ab, alpha), R).
"""

const _DF2_EXPECTED = String[
    "default",
    "[[s13_a,s13_a],default]",
    "[s13_b,default]",
    "default",
    "instantiation_error-char_type/2",
    "type_error(char_type,foo)-char_type/2",
    "type_error(char_type,3)-char_type/2",
    "type_error(character,ab)-(system:code_type/2)"
]

# the answer of s13df2_row(N, R) as text
function df2_row(gd, ld, n::Int)::String
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(_DF2, :s13df2_row)), 2, LK.MODULE_user(gd)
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

@testset "a thread's own current locale; the errors of code_type/2 == swipl 10.1.20" begin
    mktempdir() do dir
        path = joinpath(dir, "s13df2.pl")
        write(path, _DF2_PL)
        if _DF2_SWIPL !== nothing
            goal = "consult('$path'), forall(between(1, 8, N), (s13df2_row(N, R), write(R), nl)), halt"
            cmd = `$_DF2_SWIPL -q -f none -F none -g $goal -t halt`
            @test readlines(pipeline(cmd; stdin=devnull)) == _DF2_EXPECTED
        end
        gd = LK.PL_global_data{_DF2}()
        ld = LK.PL_local_data{_DF2}(gd)
        st, _ = LK.load_file!(gd, ld, path)
        @test st === :ok
        for n in 1:8
            @test (n, df2_row(gd, ld, n)) == (n, _DF2_EXPECTED[n])
        end
        # white box: the end of a thread releases its reference (pl-setup.c freePrologLocalData)
        l = ld.locale_current
        n0 = l.references[]
        other = LK._bare_local_data(gd)
        other.locale_current = LK.acquireLocale(l)
        LK.freePrologLocalData!(other)
        @test other.locale_current === nothing && l.references[] == n0
    end
end
