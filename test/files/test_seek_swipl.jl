# ORIGINAL: a differential of seek/4, set_stream_position/2 and set_end_of_stream/1 (os/pl-file.c) against swipl at the pin
# test/files/test_seek_swipl.jl — test_seek_swipl.pl holds the rows, each a predicate `tN(R)`; the kernel consults it and
# enumerates every solution of every tN/1, and its lines are compared with test_seek_swipl.out (four rows pin the
# kernel's refusal instead, `_SEEK_REFUSED`). The .out is swipl 10.1.20's own
# (18168e62: two byte-identical runs from fresh directories). When `swipl` is on PATH the .out is checked against a live
# run as well. The driver and the row runner are those of test_lb2b_swipl.jl. Below the differential: what a Prolog
# program cannot see (pl-stream.c: the stream's fields, errno, the buffer), and the streams a program cannot make here.
# UNVERIFIED on the kernel: gate decides
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(x) = lk_sym(_TL, Symbol(x))

_seek_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function _seek_enc(t::_TL, seen::Vector{UInt64}=UInt64[])::String
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _seek_codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _seek_codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _seek_codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([_seek_enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _SEEK_PL = joinpath(@__DIR__, "test_seek_swipl.pl")
const _SEEK_OUT = joinpath(@__DIR__, "test_seek_swipl.out")

_seek_names() =
    unique([String(m[1]) for m in eachmatch(r"^(t\d+)\(R\) :-"m, read(_SEEK_PL, String))])

# run `f` in a fresh directory that holds the rows' two input files
function _seek_in_fixture_dir(f::Function)
    return mktempdir() do d
        cd(d) do
            write("lk_seek_in", "abcdefghij\nklmno\npq")       # 19 bytes
            write("lk_seek_u8", "aé漢z\nbb")                    # 10 bytes
            f(d)
        end
    end
end

# the kernel's lines: `ok` (the program loaded), then each row's name and solutions
function _seek_kernel_lines(path::String, names::Vector{String})::Vector{String}
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, ball = LK.load_file!(gd, ld, path)
    out = [st === :ok ? "ok" : "exc " * _seek_enc(ball::_TL)]
    for name in names
        append!(out, _seek_row(gd, ld, name))
    end
    return out
end

# the solutions of the row `name`/1, as `enc` lines (a Julia exception, a refusal included, is not caught here)
function _seek_row(gd, ld, name::String)::Vector{String}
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
                        _seek_enc(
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

const _SEEK_DRIVER = raw"""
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
function _seek_swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        write(
            f,
            _SEEK_DRIVER * ":- initialization((fz_run('$path', [" * join(names, ",") *
            "]), halt)).\n"
        )
        read(pipeline(`swipl -q $f`; stdin=devnull, stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# KNOWN DIFFERENCE, pinned (checklist item: docs/architecture.md, the SEEK block, "Known-difference checklist item
# (SEEK rows)"): the kernel refuses these four rows by name. Each pin is the row and the `(what, step)` of the
# NotPortedError it raises; the culprit is `nothing`. swipl's answer to each row is its line of the .out, which the live
# run below still checks.
const _SEEK_UTF16 = ("Sgetcode: encoding ENC_UTF16BE", "UTF-8 only (R1, user 2026-10-07)")
const _SEEK_NUL = (
    "an atom containing the character 0 (a Symbol cannot hold it)", "the term interface"
)
const _SEEK_REFUSED = [
    # swipl: r(2, '$stream_position'(2,1,0,4), 25958)    (get_code/2 of a UTF-16BE stream)
    ("t21", _SEEK_UTF16),
    # swipl: 2-25958                                     (get_code/2 of a UTF-16BE stream)
    ("t22", _SEEK_UTF16),
    # swipl: 4-'ab\0\0c'                                  (the file's text, with the character 0, as an atom)
    ("t35", _SEEK_NUL),
    # swipl: 'ab\0\0'                                     (the file's text, with the character 0, as an atom)
    ("t90", _SEEK_NUL)
]

# the NotPortedError the row `name`/1 raises, as `(culprit, what, step)`, in a database of its own; a row that raises
# none gives its lines, and any other exception is thrown
function _seek_refusal(path::String, name::String)
    try
        return _seek_kernel_lines(path, [name])
    catch e
        e isa LK.NotPortedError || rethrow()
        return (e.culprit, e.what, e.step)
    end
end

@testset "SEEK: seek/4, set_stream_position/2, set_end_of_stream/1 == swipl's answers (the .out)" begin
    @test filesize(_SEEK_PL) > 0
    names = _seek_names()
    expected = String.(readlines(_SEEK_OUT))
    # not a vacuous agreement: the .out has a line per row, and the error terms are in it
    @test length(names) == 99
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    has(w) = count(l -> occursin(_seek_codes(w), l), expected)
    @test has("raised") == 43
    for w in ("domain_error", "instantiation_error", "type_error", "existence_error",
        "permission_error", "seek_method", "stream_position", "stream_or_alias",
        "offset out of range", "Invalid argument", "requested stream has wrong mode")
        @test (w, has(w) >= 1) == (w, true)
    end

    refused = first.(_SEEK_REFUSED)
    @test length(unique(refused)) == 4 && all(n -> n in names, refused)
    compared = filter(n -> !(n in refused), names)
    @test length(compared) == 95
    keep = vcat(1, [i + 1 for i in eachindex(names) if !(names[i] in refused)])
    kl = _seek_in_fixture_dir(_ -> _seek_kernel_lines(_SEEK_PL, compared))
    @test length(kl) == length(keep)
    for i in eachindex(kl)
        @test (keep[i], kl[i]) == (keep[i], expected[keep[i]])
    end
    for (n, (what, step)) in _SEEK_REFUSED
        got = _seek_in_fixture_dir(_ -> _seek_refusal(_SEEK_PL, n))
        @test (n, got) == (n, (nothing, what, step))
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "SEEK DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked). It runs in tools/run_tests.sh and CI."
    else
        sw = _seek_in_fixture_dir(d -> _seek_swipl_lines(_SEEK_PL, names))
        @test sw == expected                                       # the .out is swipl's, still
    end
end

# ── a pipe's stream, which a row cannot open here ───────────────────────────────────────────────

_a(s) = "a" * _seek_codes(s)
_c(name, args...) = "c" * _seek_codes(name) * "/$(length(args))(" * join(args, ",") * ")"

# the answers of `p(S, R)` with `S` bound to the stream `s`: the rows' helpers, then `p(S, R) :- <body>.` A stream is
# known to one database (its `context` indexes that database's stream table), so calls on one stream pass the same `gd`,
# each with a predicate name of its own
function _seek_with_stream(
    s, body::String; gd=LK.PL_global_data{_TL}(), name::String="p"
)::Vector{String}
    helpers = String(first(split(read(_SEEK_PL, String), "% --- ")))
    return mktempdir() do d
        path = joinpath(d, "p.pl")
        write(path, (name == "p" ? helpers : "") * "$name(S, R) :- $body.\n")
        ld = LK.PL_local_data{_TL}(gd)
        st, _ = LK.load_file!(gd, ld, path)
        @test st === :ok
        proc = LK.isCurrentProcedure(sym_key(_tls(name)), 2, LK.MODULE_user(gd))
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 2)
        @test LK.PL_unify_stream(ld, a, s)
        pvm = LK.PutVarMap()
        # `putSlotValue!` takes a slot, and term reference `t` is slot `t + 1`: R is `a + 1`, so its slot is `a + 2`
        LK.putSlotValue!(ld, a + 2, mk_var(_TL, LK.fresh_var_keys!(1)), pvm)
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        sols = String[]
        try
            rc = LK.PL_next_solution(gd, ld, qid)
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(sols, _seek_enc(first(lk_answers(ld, a + 1))))
            else
                push!(sols, "no answer: $rc")
            end
        finally
            LK.PL_close_query(ld, qid)
            LK.PL_close_foreign_frame(ld, fid)
        end
        return sols
    end
end

# expected values: swipl 10.1.20 (18168e62) on the pipes of a process_create/3 of `cat`, queried by hand — the stream
# written '<S>' here. The set_end_of_stream/1 row is a KNOWN DIFFERENCE (the DIVERGES line of pl_set_end_of_stream1_va).
@testset "SEEK: a pipe cannot be repositioned" begin
    pipe = Base.link_pipe!(Pipe())
    input = LK.Sopen_julia_io(pipe.out, "r", false)
    output = LK.Sopen_julia_io(pipe.in, "w", false)
    err3(name, formal...) = _c("raised", _c(name, formal...), _a("Illegal seek"))
    gdin = LK.PL_global_data{_TL}()
    @test _seek_with_stream(input, "err(seek(S, 0, bof, _), S, R)"; gd=gdin) ==
        [err3("permission_error", _a("reposition"), _a("stream"), _a("<S>"))]
    LK.Sclearerr(input)
    @test _seek_with_stream(
        input, "err(set_stream_position(S, '\$stream_position'(0,1,0,0)), S, R)";
        gd=gdin, name="q"
    ) == [err3("existence_error", _a("stream"), _a("<S>"))]
    # swipl: raised(existence_error(stream, '<S>'), 'Invalid argument') (ftruncate's EINVAL)
    @test _seek_with_stream(output, "err(set_end_of_stream(S), S, R)") == [
        _c("raised",
            _c("permission_error", _a("set_end_of_stream"), _a("stream"), _a("<S>")),
            _a("not a file"))
    ]
    close(pipe)
end

# ── white box (pl-stream.c): expected values are read off the C, as no Prolog program sees these fields ───────────

_seek_mem(text::String) = LK.Sopenmem(
    Ref{Union{Nothing, Vector{UInt8}}}(Vector{UInt8}(codeunits(text))),
    Ref(ncodeunits(text)), "r"
)
_seek_str(mode::String) = LK.Sopen_string(Vector{UInt8}(codeunits("abc")), 3, mode)

@testset "SEEK: S__seterror records the first errno only" begin
    s = _seek_mem("abc")
    @test LK.S__seterror(s, LK.ESPIPE) == 0
    @test s.io_errno == 29 && LK.Sferror(s) == 1
    @test LK.S__seterror(s, LK.EBADF) == 0                       # SIO_FERR is set: nothing changes
    @test s.io_errno == 29
end

# a string stream has no seek: Stell64 marks it with EINVAL first (it asks for the position to try the buffer), so
# Sseek64's own ESPIPE reaches the caller (errno) but not io_errno
@testset "SEEK: a string stream cannot seek; io_errno is kept when SIO_FERR is set" begin
    r = _seek_str("r")
    @test r.position === nothing && !LK.S_has_seek(r)
    @test LK.Sseek64_errno(r, Int64(1), LK.SIO_SEEK_SET) == (-1, LK.ESPIPE)
    @test r.io_errno == LK.EINVAL && LK.Sferror(r) == 1
    w = _seek_str("w")                                           # no input buffered: no Stell64 first
    @test LK.Sseek64_errno(w, Int64(1), LK.SIO_SEEK_SET) == (-1, LK.ESPIPE)
    @test w.io_errno == LK.ESPIPE && LK.Sferror(w) == 1
    k = _seek_str("w")
    LK.S__seterror(k, 7)
    @test LK.Sseek64(k, Int64(1), LK.SIO_SEEK_SET) == -1
    @test k.io_errno == 7
    t = _seek_str("r")
    @test LK.Stell64(t) == -1 && t.io_errno == LK.EINVAL
    u = _seek_str("r")
    @test LK.Stell(u) == -1 && u.io_errno == LK.EINVAL
end

@testset "SEEK: a target inside the read buffer moves bufp only; one outside empties the buffer" begin
    s = _seek_mem("abcdefghij")
    @test LK.S_has_seek(s)
    @test LK.Sgetcode(s) == Int('a')
    extent = s.limitp
    @test extent - s.buffer == 10
    for (pos, whence, at) in ((0, LK.SIO_SEEK_SET, 0), (9, LK.SIO_SEEK_SET, 9),
        (-5, LK.SIO_SEEK_CUR, 4), (3, LK.SIO_SEEK_CUR, 7))
        @test LK.Sseek64(s, Int64(pos), whence) == 0
        @test (s.limitp, s.bufp - s.buffer, s.position.byteno) == (extent, at, at)
    end
    @test LK.Sseek(s, 10, LK.SIO_SEEK_SET) == 0                  # one past the buffer's last byte
    @test s.limitp == s.buffer && s.bufp == s.buffer
    @test LK.Stell(s) == 10 && LK.Sgetcode(s) == -1
    LK.Sclose(s)
end

@testset "SEEK: S__seek_update clears the end of file and marks line and column unknown" begin
    s = _seek_mem("abc")
    s.encoding = LK.ENC_UTF16BE
    s.flags |= LK.SIO_FEOF | LK.SIO_FEOF2
    @test (s.flags & (LK.SIO_NOLINENO | LK.SIO_NOLINEPOS)) == 0
    LK.S__seek_update(s, Int64(12))
    @test (s.flags & (LK.SIO_FEOF | LK.SIO_FEOF2)) == 0
    @test (s.flags & LK.SIO_NOLINENO) != 0 && (s.flags & LK.SIO_NOLINEPOS) != 0
    @test (s.position.byteno, s.position.charno) == (12, 6)      # charno: byte ÷ unit
    t = _seek_str("r")                                           # no position record: no column flags
    LK.S__seek_update(t, Int64(2))
    @test (t.flags & (LK.SIO_NOLINENO | LK.SIO_NOLINEPOS)) == 0
end

@testset "SEEK: Stell64 without a position record counts the buffer" begin
    r = LK.Sopen_julia_io(IOBuffer("abcdefghij"), "r", false)
    r.position = nothing
    @test LK.Sgetcode(r) == Int('a') && LK.Sgetcode(r) == Int('b')
    @test LK.Stell64(r) == 2
    w = LK.Sopen_julia_io(IOBuffer(), "w", false)
    w.position = nothing
    for ch in "xyz"
        LK.Sputcode(Int(ch), w)
    end
    @test LK.Stell64(w) == 3
    LK.Sclose(r)
    LK.Sclose(w)
end

@testset "SEEK: Sunit_size, per encoding" begin
    s = _seek_mem("")
    sizes = Dict(LK.ENC_UTF16BE => 2, LK.ENC_UTF16LE => 2, LK.ENC_WCHAR => 4)
    @test length(instances(LK.IOENC)) > length(sizes)
    for enc in instances(LK.IOENC)
        s.encoding = enc
        @test (enc, LK.Sunit_size(s)) == (enc, get(sizes, enc, 1))
    end
end

# the Julia IO's seek has no C of its own: what lseek(2) does on a file and a pipe, and the bounds the DIVERGES line
# of Sseek_julia_io states for a buffer
@testset "SEEK: Sseek_julia_io on a buffer, a file, a pipe and a closed file" begin
    seekio(h, pos, whence) = LK.Sseek_julia_io(h, Int64(pos), whence)
    b = LK.Sjulia_io(IOBuffer("abc"), false)
    @test seekio(b, 3, LK.SIO_SEEK_SET) == (3, 0)
    @test seekio(b, 4, LK.SIO_SEEK_SET) == (-1, LK.EINVAL)
    @test seekio(b, -1, LK.SIO_SEEK_SET) == (-1, LK.EINVAL)
    @test position(b.io) == 3
    @test seekio(b, -3, LK.SIO_SEEK_END) == (0, 0)
    @test seekio(b, 2, LK.SIO_SEEK_CUR) == (2, 0)
    @test seekio(b, 0, 9) == (-1, LK.EINVAL)
    mktempdir() do d
        path = joinpath(d, "f")
        write(path, "abc")
        io = open(path, "r")
        f = LK.Sjulia_io(io, false)
        @test seekio(f, -1, LK.SIO_SEEK_END) == (2, 0)
        @test seekio(f, -3, LK.SIO_SEEK_CUR) == (-1, LK.EINVAL) && position(io) == 2
        @test seekio(f, 10, LK.SIO_SEEK_SET) == (10, 0)          # past the end, as lseek allows
        @test seekio(f, 1, LK.SIO_SEEK_END) == (4, 0)
        close(io)
        @test seekio(f, 0, LK.SIO_SEEK_SET) == (-1, LK.EBADF)
    end
    pipe = Base.link_pipe!(Pipe())
    @test seekio(LK.Sjulia_io(pipe.out, false), 0, LK.SIO_SEEK_SET) == (-1, LK.ESPIPE)
    close(pipe)
end

@testset "SEEK: Sread_pending and Spending" begin
    buf = zeros(UInt8, 16)
    s = _seek_mem("ab\ncd")
    @test LK.Spending(s) == 0
    @test LK.Sread_pending(s, buf, 16, 0) == 0                   # nothing buffered, not asked to wait
    @test LK.Sread_pending(s, buf, 3, LK.SIO_RP_BLOCK) == 3
    @test String(buf[1:3]) == "ab\n"
    p = s.position
    @test (p.charno, p.lineno, p.linepos) == (3, 2, 0)
    @test LK.Spending(s) == 2
    @test LK.Sread_pending(s, buf, 16, LK.SIO_RP_NOPOS) == 2
    @test String(buf[1:2]) == "cd"
    @test (p.charno, p.lineno, p.linepos) == (3, 2, 0)           # SIO_RP_NOPOS
    @test LK.Spending(s) == 0
    @test LK.Sread_pending(s, buf, 16, LK.SIO_RP_BLOCK) == 0     # end of file
    LK.Sclose(s)
    e = _seek_mem("")
    e.flags |= LK.SIO_FEOF2ERR
    @test LK.Sread_pending(e, buf, 16, LK.SIO_RP_BLOCK) == 0
    @test LK.Sread_pending(e, buf, 16, LK.SIO_RP_BLOCK) == -1    # past the end, reported as an error
    LK.Sclose(e)
end
