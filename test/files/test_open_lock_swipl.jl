# ORIGINAL: a differential of open/4's lock(Lock) and wait(Bool) options (pl-file.c openStream, pl-stream.c Sopen_file) against swipl at the pin
# test/files/test_open_lock_swipl.jl — test_open_lock_swipl.pl holds the rows, each a predicate `tN(R)`; the kernel consults it and
# enumerates every solution of every tN/1, and its lines are compared with test_open_lock_swipl.out (44 rows t0-t43). The .out is
# swipl 10.1.20's own (18168e62). When `swipl` is on PATH the .out is checked against a live run as well. The driver and the row
# runner are those of test_seek_swipl.jl; the rows run in a fresh directory that holds the directory `lk_lock_dir` (t27 opens it).
# Below the differential, the white box of `Sopen_file(path, how)`: what a Prolog program cannot see (the stream's SIO_ADVLOCK flag,
# the errno of each refusal, no file created by a refused mode string, no descriptor left open by a failed lock).
#
# NAMED TEST GAP (CROSS-PROCESS LOCKS): the harness is ONE process, and an fcntl record lock never conflicts with the locks of its own
# process. So no row here can see the behaviour of a lock held by ANOTHER process: with a second process holding `lock(write)` on F,
# swipl answers `open(F, append, _, [lock(write), wait(false)])` and `open(F, append, _, [lock(read), wait(false)])` with
# `error(permission_error(lock, source_sink, F), context(system:open/4, 'Resource temporarily unavailable'))` (EAGAIN), `lock(none)`
# opens fine, and a blocking `wait(true)` open waits until the other process closes. The mutants that only this behaviour kills are
# NOT in tools/mutants/S13STRM1.py: F_SETLK against F_SETLKW (the `wait ? F_SETLKW : F_SETLK` choice), the flip of `wait ? 'l' : 'L'` in
# openStream (a flipped letter changes nothing in one process: both letters take the lock at once), `wait` ignored (`b8 isa Bool &&
# (wait = b8)` in openStream) or `c == 'L' && (wait = false)` left out of Sopen_file, and the EINTR retry of `_fcntl_lock_file`. Path to close: a second Julia process that takes the lock (a `run` of this file with a helper argument).
# UNVERIFIED on the kernel: gate decides
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the rows go through open/4's options on the term layer, the lock atoms and the wait flag are read from terms: src/pl-fli.jl, src/os/pl-file.jl, src/os/pl-stream.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(x) = lk_sym(_TL, Symbol(x))

_lock_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function _lock_enc(t::_TL, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _lock_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _lock_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _lock_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_lock_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _LOCK_PL = joinpath(@__DIR__, "test_open_lock_swipl.pl")
const _LOCK_OUT = joinpath(@__DIR__, "test_open_lock_swipl.out")

_lock_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_LOCK_PL, String))])

# run `f` in a fresh directory that holds the directory the rows use (`lk_lock_dir`; the file `lk_lock_f1` is the rows' own)
function _lock_in_fixture_dir(f::Function)
    return mktempdir() do d
        cd(d) do
            mkdir("lk_lock_dir")
            f(d)
        end
    end
end

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function _lock_kernel_lines(path::String, names::Vector{String})::Vector{String}
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _lock_enc(ball::_TL)]
    for name in names
        append!(out, _lock_row(gd, ld, name))
    end
    return out
end

# the solutions of the row `name`/1, as `enc` lines (a Julia exception is not caught here)
function _lock_row(gd, ld, name::String)::Vector{String}
    proc = LK.isCurrentProcedure(sym_key(_tls(name)), 1, LK.MODULE_user(gd))
    if proc === nothing || !LK.isDefinedProcedure(gd, proc)
        return String["$name undefined"]
    end
    sols = String[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()
    LK.putSlotValue!(ld, a + 1, mk_var(_TL, LK.fresh_var_keys!(1)), pvm)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        n = 0
        while (n += 1) <= 100
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    try
                        _lock_enc(
                            mk_expr(_TL, _TL[_tls(name), lk_answers(ld, (a:a)...)...])
                        )
                    catch e
                        "export-error " * first(sprint(showerror, e), 80)
                    end
                )
                rc == LK.PL_S_LAST && break
            elseif rc == LK.PL_S_EXCEPTION
                push!(sols, "exception")
                break
            else
                break
            end
        end
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
    return String["$name" * join(" " .* sols)]
end

const _LOCK_DRIVER = raw"""
enc(T) :- enc(T, [], _).
enc(V, S0, S) :- var(V), !, ( vidx(S0, V, 0, I) -> S = S0 ; length(S0, I), append(S0, [V], S) ), format("V~w", [I]).
enc(T, S, S) :- T == [], !, write(nil).
enc(T, S, S) :- atom(T), !, atom_codes(T, Cs), format("a~w", [Cs]).
enc(T, S, S) :- string(T), !, string_codes(T, Cs), format("s~w", [Cs]).
enc(T, S, S) :- integer(T), !, format("i~w", [T]).
enc(T, S, S) :- rational(T, N, D), !, format("q~wr~w", [N, D]).
enc(T, S, S) :- float(T), !, format("f~w", [T]).
enc(T, S0, S) :- compound_name_arity(T, N, A),
    ( N == [] -> write('c[]') ; atom_codes(N, Cs), format("c~w", [Cs]) ),
    format("/~w(", [A]), encargs(1, A, T, S0, S), write(')').
encargs(I, A, _, S, S) :- I > A, !.
encargs(I, A, T, S0, S) :- arg(I, T, X), enc(X, S0, S1), ( I < A -> write(',') ; true ),
    I1 is I+1, encargs(I1, A, T, S1, S).
vidx([X|_], V, I, I) :- X == V, !.
vidx([_|Xs], V, I0, I) :- I1 is I0+1, vidx(Xs, V, I1, I).
fz_pred(N) :-
    format("~w", [N]), functor(G, N, 1),
    catch(findnsols(100, G, G, Gs), _, Gs = [exception]),
    forall(member(S, Gs), ( S == exception -> write(' exception') ; write(' '), enc(S) )), nl.
fz_run(File, Ns) :-
    catch(( consult(File), S = ok ), E, S = exc(E)),
    ( S == ok -> writeln(ok) ; S = exc(B), write('exc '), enc(B), nl ),
    forall(member(N, Ns), fz_pred(N)).
"""
function _lock_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _LOCK_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

@testset "LOCK: open/4 lock(Lock) and wait(Bool) == swipl's answers (the .out)" begin
    @test filesize(_LOCK_PL) > 0
    names = _lock_names()
    expected = String.(readlines(_LOCK_OUT))
    # not a vacuous agreement: the .out has a line per row, and the error terms are in it
    @test length(names) == 44
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    has(w) = count(l -> occursin(_lock_codes(w), l), expected)
    @test has("existence_error") >= 8
    @test has("domain_error") >= 7
    @test has("type_error") >= 3
    @test has("Bad file descriptor") >= 6

    kl = _lock_in_fixture_dir(_ -> _lock_kernel_lines(_LOCK_PL, names))
    @test length(kl) == length(expected)
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "LOCK DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        sw = _lock_in_fixture_dir(d -> _lock_swipl_lines(_LOCK_PL, names))
        @test sw == expected                                       # the .out is swipl's, still
    end
end

# ── white box (pl-stream.c Sopen_file): expected values are read off the C, as no Prolog program sees these ───────────

# the descriptors this process holds (the listing's own descriptor is in both counts)
_lock_nfds() = length(readdir("/proc/self/fd"))

@testset "LOCK: Sopen_file's `l`/`L` letters, the flag SIO_ADVLOCK and the errno of each refusal" begin
    @test LK._fcntl_locks_available() ==
        ((Sys.islinux() || Sys.isapple()) && Sys.WORD_SIZE == 64)
    avail = LK._fcntl_locks_available()
    mktempdir() do d
        cd(d) do
            f = joinpath(d, "lk_lock_wb")
            write(f, "abc")
            # a lock the descriptor can hold: the stream and 0, the flag set (a build without the locks closes the file again, EINVAL)
            for how in ("rlr", "rLr", "wlw", "wLw", "alw", "ulw", "wblw", "wlwb", "wlwm600")
                write(f, "abc")                                    # "r" needs the file; the others open it again
                s, err = LK.Sopen_file(f, how)
                if avail
                    @test (how, err, s isa LK.IOSTREAM) == (how, 0, true)
                    s isa LK.IOSTREAM &&
                        @test (how, s.flags & LK.SIO_ADVLOCK != 0) == (how, true)
                    s isa LK.IOSTREAM && LK.Sclose(s)
                else
                    @test (how, err, s) == (how, LK.EINVAL, nothing)
                end
            end
            # the same modes without `l` take no lock: the flag is clear
            write(f, "abc")
            for how in ("r", "rr", "w", "a", "u")
                s, err = LK.Sopen_file(f, how)
                @test (how, err) == (how, 0)
                s isa LK.IOSTREAM && @test (how, s.flags & LK.SIO_ADVLOCK) == (how, 0)
                s isa LK.IOSTREAM && LK.Sclose(s)
            end
            # a lock the descriptor cannot hold (a read lock on a descriptor open for writing, a write lock on one open for reading): EBADF
            # from `fcntl`; the open of a mode that creates a file has created it, and the failed call leaves no stream
            for how in ("rlw", "rLw")
                write(f, "abc")
                s, err = LK.Sopen_file(f, how)
                @test (how, s, err) == (how, nothing, avail ? LK.EBADF : LK.EINVAL)
            end
            for how in ("wlr", "alr", "ulr", "wLr")
                rm(f; force=true)
                s, err = LK.Sopen_file(f, how)
                @test (how, s, err) == (how, nothing, avail ? LK.EBADF : LK.EINVAL)
                @test (how, isfile(f)) == (how, true)              # the open created it; the failed lock does not delete it
            end
            # `l`/`L` without `r`/`w` after it, a letter other than those, or a second `l` with nothing after: EINVAL before any open
            for how in ("wl", "wL", "wlx", "wLx", "wlrl")
                rm(f; force=true)
                s, err = LK.Sopen_file(f, how)
                @test (how, s, err) == (how, nothing, LK.EINVAL)
                @test (how, ispath(f)) == (how, false)
            end
        end
    end
end

@testset "LOCK: a refused or closed lock open leaves no descriptor open" begin
    mktempdir() do d
        f = joinpath(d, "lk_lock_leak")
        write(f, "abc")
        # one of each first: the runtime opens what it needs once (the listing, a stat cache), which is not a leak
        s, _ = LK.Sopen_file(f, "wlw")
        s isa LK.IOSTREAM && LK.Sclose(s)
        LK.Sopen_file(f, "wlr")
        n0 = _lock_nfds()
        for _ in 1:20
            LK.Sopen_file(f, "wlr")                                 # EBADF: the file is closed again
            LK.Sopen_file(f, "wl")                                  # EINVAL before the open
            LK.Sopen_file(f, "wLr")
        end
        @test _lock_nfds() == n0
        for _ in 1:20
            s, _ = LK.Sopen_file(f, "wlw")
            s isa LK.IOSTREAM && LK.Sclose(s)
        end
        @test _lock_nfds() == n0
    end
end
