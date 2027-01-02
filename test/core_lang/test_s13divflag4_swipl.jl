# ORIGINAL: S13DIVFLAG4 — the flags of the build and of the C compiler (pl-prologflag.c:2593-2606, :2790; pl-version.c:46; pl-alloc.c:1804),
# cleanupPrologFlags (pl-prologflag.c:3024), System and Sread_terminal (os/pl-os.c:2170, :2917), swipl-devel 18168e629eab.
# The program's expected values are the answers of swipl 10.1.20 (asked live as well when `swipl` is on PATH); the white-box rows say why.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _DF4 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _DF4_SWIPL =
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")

const _DF4_PL = raw"""
s13df4_row(N, R) :- catch(t(N, R0), E, R0 = raised(E)), !, term_to_atom(R0, R).
s13df4_row(_, failed).
f(F, V-A-T) :- current_prolog_flag(F, V), '$current_prolog_flag'(F, _, _, A, T).
rd(F, A) :- open(F, read, I), read_term(I, A, []), close(I).
sh(C, S-T) :- tmp_file(s13df4, F), atomic_list_concat([C, ' > ', F], G), shell(G, S), rd(F, T), delete_file(F).
t(1, R) :- maplist(f, [shared_object_extension, shared_object_search_path], R).
t(2, R) :- maplist(f, [c_cc, c_cxx, c_libs, c_libplso, c_ldflags, c_cflags], R).
t(3, R) :- maplist(f, [build_type, cmake_build_type], R).
t(4, R) :- f(malloc, R).
t(5, R) :- sh('echo "\'$0\'."', R).
t(6, R) :- set_prolog_flag(posix_shell, '/bin/bash'), sh('echo "\'$0\'."', R), set_prolog_flag(posix_shell, '/bin/sh').
t(7, R) :- sh('echo "$PROLOGCHILD."', R).
t(8, S-[T, U]) :- tmp_file(s13df4, F), tmp_file(s13df4, G), open('/dev/null', read, I), open(F, write, O), open(G, write, E),
    stream_property(I0, alias(user_input)), stream_property(O0, alias(user_output)), stream_property(E0, alias(user_error)),
    set_stream(I, alias(user_input)), set_stream(O, alias(user_output)), set_stream(E, alias(user_error)),
    shell('echo out.; echo err. >&2; cat', S),
    set_stream(I0, alias(user_input)), set_stream(O0, alias(user_output)), set_stream(E0, alias(user_error)),
    close(I), close(O), close(E), rd(F, T), rd(G, U).
"""

const _DF4_EXPECTED = String[
    "[so-read-atom,'LD_LIBRARY_PATH'-read-atom]",
    "['/usr/bin/cc'-write-atom,'/usr/bin/c++'-write-atom,''-write-atom,''-write-atom,''-write-atom,'-fPIC -pthread'-write-atom]",
    "['Release'-read-atom,'Release'-read-atom]",
    "ptmalloc-write-atom",
    "0-sh",
    "0-bash",
    "0-yes",
    "0-[out,err]"
]

# the answer of s13df4_row(N, R) as text
function df4_row(gd, ld, n::Int)::String
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(_DF4, :s13df4_row)), 2, LK.MODULE_user(gd)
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
function df4_dbs()
    gd = LK.PL_global_data{_DF4}()
    return gd, LK.PL_local_data{_DF4}(gd)
end

@testset "the flags of the build, shell/2 == swipl 10.1.20" begin
    mktempdir() do dir
        path = joinpath(dir, "s13df4.pl")
        write(path, _DF4_PL)
        if _DF4_SWIPL !== nothing
            goal = "consult('$path'), forall(between(1, 8, N), (s13df4_row(N, R), write(R), nl)), halt"
            cmd = `$_DF4_SWIPL -q -f none -F none -g $goal -t halt`
            @test readlines(pipeline(cmd; stdin=devnull)) == _DF4_EXPECTED
        end
        gd, ld = df4_dbs()
        st, _ = LK.load_file!(gd, ld, path)
        @test st === :ok
        for n in 1:8
            @test (n, df4_row(gd, ld, n)) == (n, _DF4_EXPECTED[n])
        end
    end
end

# KNOWN DIFFERENCE: swipl 10.1.20 answers the path of boot.prc for resource_database
@testset "the flag of the build that is left undefined" begin
    gd, _ = df4_dbs()
    @test LK.current_prolog_flag(gd, "resource_database") === nothing
end

@testset "initMalloc: glibc's malloc is known by mallinfo2, each database gets its flag" begin
    gd, ld = df4_dbs()
    LK.cleanupPrologFlags!(gd, ld)
    @test LK.initMalloc(gd) && LK.initPTMalloc(gd)
    @test String(sym_text(LK.current_prolog_flag(gd, "malloc").a)) == "ptmalloc"
end

@testset "cleanupPrologFlags! gives back the name and the value of each flag (freeSymbolPrologFlagTable)" begin
    gd, ld = df4_dbs()
    refs(a) = LK.ATOM_REF_COUNT((@atomic LK.fetchAtomArray(
        gd.atoms, LK.indexAtom(LK._atom_word!(ld, a))
    ).references))
    LK.setPrologFlag(gd, "zz_df4_flag", LK.FT_ATOM, "zz_df4_value")
    name, value = lk_sym(_DF4, :zz_df4_flag), lk_sym(_DF4, :zz_df4_value)
    f = LK.current_prolog_flag(gd, "zz_df4_flag")
    n, v = refs(name), refs(value)
    @test n >= 1 && v >= 1
    LK.cleanupPrologFlags!(gd, ld)
    @test refs(name) == n - 1 && refs(value) == v - 1
    @test (f.flags & LK.FT_MASK) == LK.FT_INTEGER               # clean_prolog_flag: an integer flag without value
    @test isempty(gd.prolog_flag.entries)
end

# LK-ONLY: the task that made the database is upstream's main thread, whose LD is always there
@testset "a reader that has the database only sees the flags of the calling task's engine" begin
    gd, ld = df4_dbs()
    LK._set_main_engine!(gd, ld)                                # info->thread_data = &PL_local_data (initPrologThreads)
    k = lk_sym(_DF4, :zz_df4_local)
    LK.setPrologFlag(gd, "zz_df4_local", LK.FT_ATOM, "global")
    g = LK.current_prolog_flag(gd, "zz_df4_local")
    f = LK.ensure_local_flag(ld, k, g)
    @test f !== g
    @test LK.GET_LD(gd) === ld && LK._flag_ld(gd) === ld        # the task that made the engine (S13MAINLD)
    @test LK.current_prolog_flag(gd, "zz_df4_local") === f
    # a task attached to no engine has no flags of its own
    @test fetch(@async (LK._flag_ld(gd), LK.current_prolog_flag(gd, "zz_df4_local"))) ===
        (nothing, g)
    @test LK.lookupFlag(gd, LK._atom_word!(ld, k), nothing) === g
end

# LK-ONLY: no program installs a hook; read from pl-os.c:2183-2193
@testset "Sread_terminal: an exception of the event hook goes to the stream" begin
    gd, ld = df4_dbs()
    in = LK.Suser_input(ld)
    calls = Ref(0)
    line = ld.read_source.position.lineno
    hook = @cfunction(
        $(
            function (::LK.IOSTREAM)
                calls[] += 1
                ld.read_source.position.lineno += 7
                LK.PL_raise_exception(
                    ld,
                    let t = LK.PL_new_term_ref(ld)
                        LK.PL_put_atom(ld, t, lk_sym(_DF4, :s13df4_boom))
                        t
                    end
                )
                return Cint(0)
            end
        ), Cint, (Ref{LK.IOSTREAM},))
    p = Pipe()
    Base.link_pipe!(p; reader_supports_async=false, writer_supports_async=true)
    old = ccall(:dup, Cint, (Cint,), 0)
    ccall(:dup2, Cint, (Cint, Cint), Base._fd(p.out), 0)        # descriptor 0: an empty pipe, so there is no input
    try
        GC.@preserve hook begin
            LK.PL_dispatch_hook(gd, Base.unsafe_convert(Ptr{Cvoid}, hook))
            @test LK.Sread_terminal(gd, ld, in, zeros(UInt8, 8), 1, 8) == -1
        end
    finally
        LK.PL_dispatch_hook(gd, C_NULL)
        ccall(:dup2, Cint, (Cint, Cint), old, 0)
        ccall(:close, Cint, (Cint,), old)
        close(p)
    end
    @test calls[] == 1
    @test ld.read_source.position.lineno == line                # LD->read_source = oldsrc
    @test LK.PL_exception(ld, 0) == 0                           # Sset_exception took it
    @test in.exception !== nothing && (in.flags & LK.SIO_FERR) != 0
end

# LK-ONLY: no program installs a hook; `oldsrc = LD->read_source` is written back after a read that was made
@testset "Sread_terminal: the source location is written back after the read" begin
    gd, ld = df4_dbs()
    in = LK.Suser_input(ld)
    calls = Ref(0)
    line = ld.read_source.position.lineno
    # the stream's own read takes the text from a buffer; descriptor 0, an empty pipe, is what the dispatch loop polls
    in.handle = LK.Sjulia_io(IOBuffer("x\n"), false)
    p = Pipe()
    Base.link_pipe!(p; reader_supports_async=false, writer_supports_async=true)
    hook = @cfunction(
        $(
            function (::LK.IOSTREAM)
                calls[] += 1
                ld.read_source.position.lineno += 7
                write(p.in, "x\n")                        # the input the dispatch loop waits for
                flush(p.in)
                return Cint(0)
            end
        ), Cint, (Ref{LK.IOSTREAM},))
    old = ccall(:dup, Cint, (Cint,), 0)
    ccall(:dup2, Cint, (Cint, Cint), Base._fd(p.out), 0)        # descriptor 0: an empty pipe, so there is no input
    try
        GC.@preserve hook begin
            LK.PL_dispatch_hook(gd, Base.unsafe_convert(Ptr{Cvoid}, hook))
            @test LK.Sread_terminal(gd, ld, in, zeros(UInt8, 8), 1, 8) == 2
        end
    finally
        LK.PL_dispatch_hook(gd, C_NULL)
        ccall(:dup2, Cint, (Cint, Cint), old, 0)
        ccall(:close, Cint, (Cint,), old)
        close(p)
    end
    @test calls[] == 1
    @test ld.read_source.position.lineno == line                # LD->read_source = oldsrc
end
