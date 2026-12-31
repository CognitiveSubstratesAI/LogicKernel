# ORIGINAL: white-box sets of the default encoding a process takes from its locale and of the close of a pipe — test/core_text/test_s13divstr9_swipl.jl —
# (os/pl-ctype.c init_locale, initEncoding; os/pl-prologflag.c:2778; os/pl-stream.c SinitStreams, Sclose_pipe).
# The names of the encodings are swipl 11.1.0's (af9e2e7e): `LC_ALL=<locale> swipl -g "prolog_flag(encoding,E),…"` prints the flag, the
# `encoding` property of the three standard streams, of a file opened for reading and the flag of a new thread: six times the same name.
# The rows of the last set are test_s13divstr9_swipl.pl, run by its all/1; the .out holds swipl's lines (os/pl-files.c MarkExecutable).
# NOT RUN: written edit-only
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# locale => what swipl says under it
const _D9_LOCALES = [
    "C" => "text", "POSIX" => "text", "C.UTF-8" => "utf8", "xx_YY" => "iso_latin_1"
]

_d9_flag(gd::LK.PL_global_data{T}) where {T} =
    sym_text(LK.current_prolog_flag_atom(gd, lk_sym(T, :encoding)))

@testset "S13DIVSTR9: the default encoding is the locale's (pl-ctype.c init_locale)" begin
    saved = [
        (c, LK._libc_setlocale(c, nothing)[1]) for
        c in (LK.LC_CTYPE, LK.LC_TIME, LK.LC_COLLATE)
    ]
    try
        for (locale, name) in _D9_LOCALES
            enc = withenv(() -> LK._first_encoding(), "LC_ALL" => locale)
            @test LK.encoding_name(enc) == name
        end
        @test LK._ANSI_LOCALE_READY[]                       # an ENC_ANSI conversion sets the locale no more
    finally
        for (c, l) in saved
            LK._libc_setlocale(c, l)
        end
    end
end

@testset "S13DIVSTR9: an engine, its standard streams and its database have the default encoding" begin
    gd = LK.PL_global_data{_TL}()
    own = LK.process_encoding()
    @test own === LK.process_encoding()
    @test LK.PL_local_data{_TL}(gd).encoding === own
    @test _d9_flag(gd) == LK.encoding_name(own)
    for (enc, name) in (
        LK.ENC_ANSI => "text", LK.ENC_ISO_LATIN_1 => "iso_latin_1", LK.ENC_UTF8 => "utf8"
    )
        ld = LK.PL_local_data{_TL}(gd, enc)
        @test ld.encoding === enc
        for i in (LK.SNO_USER_INPUT, LK.SNO_USER_OUTPUT, LK.SNO_USER_ERROR)
            @test (ld.IO_streams[i + 1]::LK.IOSTREAM).encoding === enc
        end
        db = LK.copy_global_data(LK.gd_template(_TL))
        @test _d9_flag(db) == "utf8"                        # the template's, whatever the locale it was booted in
        @test LK._init_encoding_flag!(db, enc) === db
        @test _d9_flag(db) == name
    end
    @test _d9_flag(LK.gd_template(_TL)) == "utf8"           # a copy's flag is its own
end

@testset "S13DIVSTR9: closing a pipe waits for the child and is no error (pl-stream.c Sclose_pipe)" begin
    mktempdir() do d
        path = joinpath(d, "f")
        write(path, "abc")
        # a handle whose descriptor is closed behind its back: the close of its IO fails
        broken(proc) = begin
            h = LK.Sjulia_io(open(path, "r"), true, proc)
            @test ccall(:close, Cint, (Cint,), LK.S__julia_fd(h)) == 0
            LK.Snew(h, LK.SIO_INPUT | LK.SIO_FBUF, LK.Siofunctions)
        end
        @test LK.S_close_wrapped(broken(nothing)) == -1     # a file: the stream's error
        fd, pid, err = LK.S__popen("sleep 0.2; exit 3", 'r')
        @test err == 0
        LK.close_ok(fd)
        @test LK.S_close_wrapped(broken(pid)) == 0          # a pipe: neither the close nor the exit status counts
        @test LK._waitpid(pid, LK._PROC_WNOHANG)[1] == -1   # the child was waited for
    end
    s, errno = LK.Sopen_pipe("cat >/dev/null; exit 4", "w")
    @test errno == 0
    pid = (s.handle::LK.Sjulia_io).proc::Cint
    @test LK.Sclose(s) == 0
    @test LK._waitpid(pid, LK._PROC_WNOHANG)[1] == -1
end

@testset "S13DIVSTR9: the file of a failed \$mark_executable/1 is the atom of the name's bytes (pl-files.c MarkExecutable)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, _ = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13divstr9_swipl.pl"))
    @test st === :ok
    want = split(chomp(read(joinpath(@__DIR__, "test_s13divstr9_swipl.out"), String)), '\n')
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_TL, :all)), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, a)
    rc = LK.PL_next_solution(gd, ld, qid)
    text = LK.PL_get_nchars(ld, a, UInt32(LK.CVT_ATOM | LK.REP_UTF8))
    @test text !== nothing
    got = split(String(copy(text[2]))[1:text[1]], '\n')
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    @test length(want) == 3
    @test got == want
end
