# ORIGINAL: a differential of pl-zip.c's predicates (zip_open_stream/3, zip_clone/2, zip_close_/2, zip_lock/1, zip_unlock/1, zipper_goto/2,
# zipper_open_current/3, zip_file_info_/3) against swipl at the pin; test/core_lang/test_prof_swipl.jl's harness
# test/core_lang/test_zip1_swipl.jl — through a PROGRAM: test_zip1_swipl.pl holds the rows, each a predicate `tN(R)`; the kernel consults it and
# enumerates every solution of every row, and its lines are compared with test_zip1_swipl.out — swipl 10.1.20's own (the pin's), printed by the
# driver below. When `swipl` is on PATH the .out is checked against a live run as well. The rows tN hand a term that is no zipper, or a bad
# option list or stream, to the predicates: the answers are the pin's for such arguments. KERNEL-ONLY testsets: the rows `kN` ('$rc_handle'/1 fails
# here, the pin succeeds), the rows `kwN` (zip_open_stream/3 on an output stream makes a zipper), the rows `kiN` (zip_file_info_/3), `knN` (zip_clone/2) and
# `kaN` ('$rc_handle'/1 with a database set up by the test), and the Julia-level calls of the entry points of the resource database (zip_open_archive,
# zip_open_archive_mem, SopenZIP: a write and a read-back round trip). UNTESTED when written: nothing compiled (lane F, pl-zip).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tls(::Type{T}, x) where {T} = lk_sym(T, Symbol(x))

_codes(s::String) = "[" * join(Int.(collect(s)), ",") * "]"
function enc(t::T, seen::Vector{UInt64}=UInt64[])::String where {T}
    k = kind(t)
    if k === VAR
        i = findfirst(==(var_key(t)), seen)
        if i === nothing
            push!(seen, var_key(t))
            i = length(seen)
        end
        return "V$(i - 1)"
    elseif k === SYM
        return is_nil(t) ? "nil" : "a" * _codes(sym_text(t))
    elseif k === GND
        v = lk_value(t)
        v isa AbstractString && return "s" * _codes(String(v))
        v isa Integer && return "i$v"
        v isa Rational && return "q$(numerator(v))r$(denominator(v))"
        v isa AbstractFloat && return "f$(v)"
        return "?$(typeof(v))"
    end
    h = child(t, 1)
    return (is_nil(h) ? "c[]" : "c" * _codes(sym_text(h))) * "/$(nchildren(t) - 1)(" *
           join([enc(child(t, i), seen) for i in 2:nchildren(t)], ",") * ")"
end

const _ZP_PL = joinpath(@__DIR__, "test_zip1_swipl.pl")
const _ZP_OUT = joinpath(@__DIR__, "test_zip1_swipl.out")

# the rows' names, in the order of the program (`t` for the swipl rows, `k` for the kernel-only rows, `kr` for the refusals)
_zp_names(prefix::String) =
    unique([
        String(m[1]) for m in
        eachmatch(Regex("^(" * prefix * "\\d+)\\(R\\) :-", "m"), read(_ZP_PL, String))
    ])
# the kernel's lines: `ok` (the program loaded), then each row's name and solutions; `setup` runs
# after the load, before the rows. Returns the lines and the run's local data (the last row's
# query stays open after a named refusal: the data is thrown away).
function kernel_run(
    ::Type{T}, path::String, names::Vector{String}, setup::Function=(gd, ld) -> nothing
)::Tuple{Vector{String}, LK.PL_local_data{T}} where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    # PL_warning starts the tracer under `debug_on_error` (pl-init.c vwarning), whose prompt reads the end of file and exits with status 4: swipl 11.0.4
    # does so too for these rows (`Not open for reading`), and answers them with the flag off
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_DEBUG_ON_ERROR)
    st, ball = LK.load_file!(gd, ld, path)
    setup(gd, ld)
    out = [st === :ok ? "ok" : "exc " * enc(ball::T)]
    for name in names
        proc = LK.isCurrentProcedure(sym_key(_tls(T, name)), 1, LK.MODULE_user(gd))
        if proc === nothing || !LK.isDefinedProcedure(gd, proc)
            push!(out, "$name undefined")
            continue
        end
        sols = String[]
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 1)
        pvm = LK.PutVarMap()
        LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), pvm)
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        n = 0
        notported = false
        while (n += 1) <= 100
            rc = try
                LK.PL_next_solution(gd, ld, qid)
            catch e
                e isa LK.NotPortedError || rethrow()
                notported = true
                break
            end
            if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
                push!(
                    sols,
                    try
                        enc(mk_expr(T, T[_tls(T, name), lk_answers(ld, (a:a)...)...]))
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
        if notported
            push!(out, "$name notported")    # the query stays open: the caller drops `ld`
            return out, ld
        end
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        push!(out, "$name" * join(" " .* sols))
    end
    return out, ld
end
# the driver swipl runs to print its lines (the .out is its output)
const DRIVER = raw"""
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
function swipl_lines(path::String, names::Vector{String})::Vector{String}
    out = mktempdir() do d
        f = joinpath(d, "drv.pl")
        run = ":- initialization((fz_run('$path', [" * join(names, ",") * "]), halt)).\n"
        write(f, DRIVER * run)
        read(pipeline(`swipl -q $f`; stderr=devnull), String)
    end
    return String.(split(chomp(out), '\n'; keepempty=false))
end

# ONE extractor for both sides: how many times a line holds an atom (as `enc` writes it)
_zp_count(lines, word) = sum(l -> length(findall(_codes(word), l)), lines; init=0)

@testset "ZIP1: pl-zip.c's predicates on non-zippers and bad options == the .out" begin
    names = _zp_names("t")
    expected = String.(readlines(_ZP_OUT))
    # not a vacuous agreement: the .out has `ok` and a line per row, and the rows' evidence
    @test names == ["t$i" for i in 0:70]
    @test length(expected) == length(names) + 1 && expected[1] == "ok"
    @test all(i -> startswith(expected[i + 1], names[i] * " "), eachindex(names))
    body = expected[2:end]
    words = (
        "type_error", "instantiation_error", "domain_error", "existence_error", "zipper",
        "bool", "list", "stream", "encoding", "stream_option", "type", "blob"
    )
    for w in words
        @test _zp_count(body, w) >= 1
    end
    @test _zp_count(body, "zipper") >= 30
    kl, ld = kernel_run(_TL, _ZP_PL, names)
    @test length(kl) == length(expected)
    for w in words
        @test _zp_count(kl[2:min(end, length(expected))], w) == _zp_count(body, w)
    end
    for i in eachindex(kl)
        @test (i, kl[i]) == (i, expected[i])
    end

    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "ZIP1 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the .out was checked)."
    else
        @test swipl_lines(_ZP_PL, names) == expected      # the .out is swipl's, still
    end
end

_a(s) = "a" * _codes(s)
_c(f, args...) = "c" * _codes(f) * "/$(length(args))(" * join(args, ",") * ")"
_row(name, sols...) = name * join(" " .* [_c(name, s) for s in sols])

# the kernel opens no resource database: '$rc_handle'/1 fails (the pin answers the zipper blob
# of its boot archive)
@testset "ZIP1: '\$rc_handle'/1 fails (kernel-only: the pin succeeds)" begin
    names = _zp_names("k")
    @test names == ["k0", "k1"]
    kl, ld = kernel_run(_TL, _ZP_PL, names)
    @test kl == ["ok", _row("k0", _a("failed")), _row("k1", _a("no"))]
end

# S13Y: zip_open_stream/3 on an output stream makes a zipper writer (zipOpen2_64 over the stream, pl-zip.c 585-630): the call succeeds and the
# answer is a blob of type zipper, as the pin's (the comment at the rows kw0-kw2 in test_zip1_swipl.pl)
@testset "ZIP1: zip_open_stream/3 on an output stream makes a zipper (kernel-only rows)" begin
    names = _zp_names("kw")
    @test names == ["kw0", "kw1", "kw2"]
    kl, ld = kernel_run(_TL, _ZP_PL, names)
    @test kl == ["ok", (_row(n, _a("yes")) for n in names)...]
end

# S13AA: what zip_open_stream/3 puts in the zipper it makes (pl-zip.c 585-630): the stream as its input, `ZIP_STREAM`, the path `<stream>`, the
# writer (no reader) for an output stream, and `close_parent(true)` as ZIP_CLOSE_STREAM_ON_CLOSE (the flag is clear for the default and for false)
@testset "ZIP1: zip_open_stream/3 fills the zipper it makes (gd.zippers)" begin
    for (row, flag) in (("kw0", 0), ("kw1", 0), ("kw2", LK.ZIP_CLOSE_STREAM_ON_CLOSE))
        kl, ld = kernel_run(_TL, _ZP_PL, [row])
        @test kl == ["ok", _row(row, _a("yes"))]
        gd = LK._query_gd(ld)
        @test length(gd.zippers) == 1
        z = gd.zippers[1]
        @test z.path == "<stream>"
        @test z.input_type == LK.ZIP_STREAM
        @test z.input isa LK.IOSTREAM
        @test z.writer !== nothing && z.reader === nothing
        @test z.flags == flag
        @test z.serial == 1
    end
end

# S13AR: zip_file_info_/3 (pl-zip.c 1143-1175) on the reader zipper of an archive of three entries: the rows ki0-ki17 of the .pl, every expected value swipl
# 10.1.20's own (queried). The info is info(CSize, USize, Extra, Comment, Time, Offset) of the current entry; the time is a float (the rows answer which of the two
# given times it is, or `other`), the offset is the entry's place in the central directory minus the directory's own offset (0, 56, 113). UNVERIFIED by a run when
# written: the compressed sizes of b.txt (6) and c.txt (3) are zlib's (the kernel's deflate against it), the first thing to read if the testset fails (ki1-ki4, ki7, ki16).
@testset "ZIP1: zip_file_info_/3 answers the current entry of a reader zipper (kernel-only rows ki)" begin
    names = _zp_names("ki")
    @test names == ["ki$i" for i in 0:17]
    kl, ld = kernel_run(_TL, _ZP_PL, names)
    err(e...) = _c("err", e...)
    pe = err(
        _c("permission_error", _a("open_current"), _a("zipper"), _c("blob", _a("zipper")))
    )
    info(n, cs, us, x, cm, tm, od) =
        _c("i", _a(n), "i$cs", "i$us", _a(x), "s" * _codes(cm), _a(tm), "i$od")
    ia = info("a.txt", 2, 2, "", "hello", "a", 0)
    ib = info("b.txt", 6, 50, "", "h\u00e9llo", "b", 56)
    ic = info("c.txt", 3, 1, "", "", "other", 113)
    @test kl == [
        "ok",
        _row("ki0", _a("failed")),
        _row("ki1", ia),
        _row("ki2", ib),
        _row("ki3", _c("l", ia, ib, ic)),
        _row("ki4", ic),
        _row("ki5", _a("failed")),
        _row("ki6", _c("r", _a("yes"), _a("no"), _a("no"))),
        _row("ki7", _c("r", _a("yes"), _a("no"))),
        _row("ki8", _c("r", ia, pe)),
        _row("ki9", pe),
        _row("ki10", _a("yes")),
        _row("ki11", _c("r", _a("ab\u0001"), "s" * _codes("cm"))),
        _row("ki12", _a("\u00e9\u0002")),
        _row("ki13", _c("r", _a("\u00e4.txt"), "i5")),
        _row("ki14", _c("r", _a("yes"), "i36")),
        _row("ki15", _c("r", "i1", "i1")),
        _row(
            "ki16", _c("r", (_a(x) for x in ("no", "no", "no", "no", "no", "no", "yes"))...)
        ),
        _row("ki17", _a("failed"))
    ]
end

# S13AR: zip_file_info_/3 does not move the zipper (pl-zip.c 1143-1175 has no zacquire): after rows that call it the reader zipper (the second zipper of a row:
# the first is the writer that made the archive) is still ZIP_IDLE with no owner (ki1, ki9), ZIP_SCAN after a zipper_goto (ki2), ZIP_IDLE after a `next` past the end (ki4)
@testset "ZIP1: zip_file_info_/3 leaves the state and the owner of the zipper alone" begin
    for (row, state) in (
        ("ki1", LK.ZIP_IDLE), ("ki9", LK.ZIP_IDLE), ("ki2", LK.ZIP_SCAN),
        ("ki4", LK.ZIP_IDLE)
    )
        kl, ld = kernel_run(_TL, _ZP_PL, [row])
        zs = LK._query_gd(ld).zippers
        @test length(zs) == 2
        @test (row, zs[2].state) == (row, state)
        @test (row, zs[2].lock_count) == (row, 0)
        @test (row, zs[2].reader !== nothing) == (row, true)
    end
end

# S13AR: zip_clone/2 (pl-zip.c 640-672): every zipper a Prolog goal makes (a writer, a reader over a stream, a closed one, one at an entry) is
# permission_error(clone, zipper, Z): the rows kn0-kn3 of the .pl, swipl 10.1.20's own (queried)
@testset "ZIP1: zip_clone/2 refuses a zipper that is not a memory zipper with a reader (kernel-only rows kn)" begin
    names = _zp_names("kn")
    @test names == ["kn$i" for i in 0:3]
    kl, ld = kernel_run(_TL, _ZP_PL, names)
    pe = _c(
        "err", _c("permission_error", _a("clone"), _a("zipper"), _c("blob", _a("zipper")))
    )
    @test kl == ["ok", (_row(n, pe) for n in names)...]
end

# the bytes of an archive of stored entries, [name => data, ...]: the local headers, the central directory and the end record (no CRC: the reader of
# the directory does not check it)
function _zp_memzip(entries)::Vector{UInt8}
    le(v, n) = UInt8[(v >> (8 * i)) & 0xff for i in 0:(n - 1)]
    out = UInt8[]
    cdir = UInt8[]
    for (name, data) in entries
        nb = Vector{UInt8}(codeunits(name))
        db = Vector{UInt8}(codeunits(data))
        off = length(out)
        append!(
            out, UInt8[0x50, 0x4b, 3, 4, 20, 0, 0, 0, 0, 0, 0, 0, 0xcf, 0x50, 0, 0, 0, 0],
            le(length(db), 4), le(length(db), 4), le(length(nb), 2), UInt8[0, 0], nb, db
        )
        append!(
            cdir,
            UInt8[0x50, 0x4b, 1, 2, 20, 0, 20, 0, 0, 0, 0, 0, 0, 0, 0xcf, 0x50, 0, 0, 0, 0],
            le(length(db), 4), le(length(db), 4), le(length(nb), 2),
            UInt8[0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], le(off, 4), nb
        )
    end
    return vcat(
        out, cdir,
        UInt8[0x50, 0x4b, 5, 6, 0, 0, 0, 0],
        le(length(entries), 2), le(length(entries), 2),
        le(length(cdir), 4), le(length(out), 4), UInt8[0, 0]
    )
end

# the name of the entry a reader is at, by minizip's own call
function _zp_cur_name(u)::String
    info = LK.unz_file_info64()
    fname = zeros(UInt8, 256)
    extra = zeros(UInt8, 1025)
    comment = zeros(UInt8, 1025)
    @test LK.unzGetCurrentFileInfo64(
        u, info, fname, UInt(255), extra, UInt(1024), comment, UInt(1024)
    ) == LK.UNZ_OK
    return String(fname[1:(findfirst(==(0x00), fname) - 1)])
end

# S13AR: the success path of zip_clone/2 (pl-zip.c 640-672) needs a ZIP_MEMORY zipper, which no Prolog goal makes here (swipl: `'$rc_handle'(H), zip_clone(H, C)`
# succeeds with a distinct zipper blob): the zipper is built by hand over the bytes of an archive. The clone copies the fields (`*clone = *z`), gets its own blob and
# number, no owner, no locks, no mapped file, and its OWN reader (unzClone): a `next` on the clone leaves the entry of the original alone.
@testset "ZIP1: zip_clone/2 clones a memory zipper (hand-built ZIP_MEMORY zipper)" begin
    bytes = _zp_memzip(["a.txt" => "AB", "b.txt" => "CDE", "c.txt" => "F"])
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    ctx = LK.foreign_context{_TL}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    fid = LK.PL_open_foreign_frame(ld)
    z = LK.zipper{LK.PL_local_data{_TL}}("mem", UInt64(0), 0)
    z.reader = LK.unzOpen2_64(LK.ZMemStream(bytes), LK.ZMemSource())
    @test z.reader !== nothing
    z.input = LK.ZMemStream(bytes)
    z.input_type = LK.ZIP_MEMORY
    z.state = LK.ZIP_SCAN
    z.flags = LK.ZIP_RELEASE_ON_CLOSE
    z.owner = 7
    z.lock_count = 2
    z.mapped_file = LK.mapped_file(Ptr{UInt8}(0), Ptr{UInt8}(0))
    a = LK.PL_new_term_refs(ld, 2)
    @test LK.unify_zipper(ld, a, z)
    @test z.serial == 1
    @test LK.pl_zip_clone2_va(ld, a, 2, ctx) == LK.FTRUE
    c = LK.get_zipper(ld, a + 1)
    @test c !== nothing && c !== z
    @test c.serial == 2 && c.serial != z.serial     # its own blob
    @test gd.zippers == LK.AbstractZipper[z, c]
    @test c.reader !== nothing && c.reader !== z.reader
    @test c.path == "mem" && c.writer === nothing
    @test c.input === z.input && c.input_type == LK.ZIP_MEMORY
    @test c.state == LK.ZIP_SCAN && c.flags == LK.ZIP_RELEASE_ON_CLOSE   # copied
    @test c.owner == 0 && c.lock_count == 0                             # reset
    @test c.mapped_file === nothing                                     # I'm just a clone
    @test z.owner == 7 && z.lock_count == 2 && z.mapped_file !== nothing    # the original is as it was
    @test _zp_cur_name(z.reader) == "a.txt" && _zp_cur_name(c.reader) == "a.txt"
    # `next` on the clone moves the clone's reader only
    b = LK.PL_new_term_refs(ld, 2)
    @test LK.unify_zipper(ld, b, c)
    LK.PL_put_atom(ld, b + 1, mk_sym(_TL, :next))
    @test LK.pl_zipper_goto2_va(ld, b, 2, ctx) == LK.FTRUE
    @test _zp_cur_name(c.reader) == "b.txt"
    @test _zp_cur_name(z.reader) == "a.txt"
    # a zipper that is no memory zipper, or has no reader, is not cloned (the permission error is raised)
    for (kind, reader) in (
        (LK.ZIP_FILE, LK.unzOpen2_64(LK.ZMemStream(bytes), LK.ZMemSource())),
        (LK.ZIP_MEMORY, nothing)
    )
        y = LK.zipper{LK.PL_local_data{_TL}}("y", UInt64(0), 0)
        y.input_type = kind
        y.reader = reader
        d = LK.PL_new_term_refs(ld, 2)
        @test LK.unify_zipper(ld, d, y)
        @test LK.pl_zip_clone2_va(ld, d, 2, ctx) == LK.FFALSE
        @test LK.PL_exception(ld, 0) != 0
        LK.PL_clear_exception(ld)
    end
    LK.PL_close_foreign_frame(ld, fid)
end

# S13AT: '$rc_handle'/1 (pl-zip.c 1179-1195) with a resource database: `PL_set_resource_db_mem` makes the archive of the test (one entry, as swipl's boot archive
# has) the database. The rows ka0-ka11 of the .pl, every expected value swipl 10.1.20's own (queried): the handle is a zipper blob and the same one on a second
# call, a bound argument that is no such blob fails, and the rows that move a zipper move a clone of the database.
@testset "ZIP1: '\$rc_handle'/1 answers the zipper of the resource database (kernel rows ka)" begin
    names = _zp_names("ka")
    @test names == ["ka$i" for i in 0:11]
    bytes = _zp_memzip(["a.txt" => "AB"])
    kl, ld = kernel_run(
        _TL, _ZP_PL, names,
        (gd, ld) -> @test LK.PL_set_resource_db_mem(ld, bytes, length(bytes))
    )
    @test kl == [
        "ok",
        _row("ka0", _a("yes")),
        _row("ka1", _a("same")),
        _row("ka2", _a("yes")),
        _row("ka3", _a("failed")),
        _row("ka4", _a("failed")),
        _row("ka5", _a("locked")),
        _row("ka6", _a("distinct")),
        _row("ka7", _a("info6")),
        _row("ka8", _a("failed")),
        _row("ka9", _a("moved")),
        _row("ka10", _a("failed")),
        _row("ka11", _a("yes"))
    ]
    # the database zipper itself was never moved: idle, no owner, the lock of ka5 released; the handle is kept as the atom of its blob
    gd = LK._query_gd(ld)
    db = gd.resources_DB
    @test db isa LK.zipper
    @test db.state == LK.ZIP_IDLE
    @test db.owner == 0 && db.lock_count == 0
    @test gd.resources_handle !== nothing
    @test db.serial == 1                        # the first zipper of the run
    # the database and nine clones (ka2, ka6 twice, ka7, ka8, ka9, ka10, ka11 twice), every one a memory zipper
    @test length(gd.zippers) == 10
    @test all(z -> z.input_type == LK.ZIP_MEMORY && z.reader !== nothing, gd.zippers)
end

# '$rc_handle'/1 with a database that has no handle yet: a bound argument that is no zipper fails and keeps the handle unset; a variable then gets the blob
@testset "ZIP1: '\$rc_handle'/1 stores the handle at the first successful unify only" begin
    bytes = _zp_memzip(["a.txt" => "AB"])
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    ctx = LK.foreign_context{_TL}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    fid = LK.PL_open_foreign_frame(ld)
    @test LK.pl_rc_handle1_va(ld, LK.PL_new_term_refs(ld, 1), 1, ctx) == LK.FFALSE     # no database
    @test gd.resources_handle === nothing
    @test LK.PL_set_resource_db_mem(ld, bytes, length(bytes))
    t = LK.PL_new_term_refs(ld, 1)
    LK.PL_put_atom(ld, t, mk_sym(_TL, :foo))
    @test LK.pl_rc_handle1_va(ld, t, 1, ctx) == LK.FFALSE                          # an atom is no zipper
    @test gd.resources_handle === nothing
    t1 = LK.PL_new_term_refs(ld, 1)
    @test LK.pl_rc_handle1_va(ld, t1, 1, ctx) == LK.FTRUE
    h = gd.resources_handle
    @test h !== nothing
    @test LK.get_zipper(ld, t1) === gd.resources_DB
    t2 = LK.PL_new_term_refs(ld, 1)
    @test LK.pl_rc_handle1_va(ld, t2, 1, ctx) == LK.FTRUE                          # the stored atom
    @test gd.resources_handle === h
    @test LK.get_zipper(ld, t2) === gd.resources_DB
    LK.PL_close_foreign_frame(ld, fid)
end

# S13AL: zip_close_/2 on a real zipper (pl-zip.c 676-698): the comment check, the ZIP_CLOSE acquire, close_zipper (the rows kc0-kc10 of the .pl)
@testset "ZIP1: zip_close_/2 closes a zipper (kernel-only rows kc)" begin
    names = _zp_names("kc")
    @test names == ["kc$i" for i in 0:10]
    kl, ld = kernel_run(_TL, _ZP_PL, names)
    te(t, v) = _c("te", _a(t), v)
    @test kl == [
        "ok",
        _row("kc0", _a("closed")),
        _row("kc1", _a("closed")),
        _row("kc2", _a("closed")),
        _row("kc3", te("string", _c("f", _a("x")))),
        _row("kc4", te("string", "i42")),
        _row("kc5", _c("pe", _a("close"), _a("zipper"))),
        _row("kc6", _a("closed")),
        _row("kc7", _a("closed")),              # S13AY: the close hook of pl-file.c ran in Sclose (swipl 10.1.20: closed)
        _row("kc8", _a("open")),
        _row("kc9", "i22"),
        _row("kc10", _c("r", _a("open"), _a("closed")))     # swipl 10.1.20: r(open, closed), both sides
    ]
end

# S13AY (audit D-1612 option A): the close hook of pl-file.c. A stream the engine registered (`getStreamContext(ld, s)`) holds the engine;
# `Sclose` runs `freeStream` through the hook registered by initIO, which forgets the stream and the engine; a stream registered by the
# database alone (`ld === nothing`) has nothing to run: its entry stays (the C with a NULL hook target).
@testset "ZIP1: the close hook (initIO) runs freeStream in a raw Sclose, once per process" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    ld2 = LK.PL_local_data{_TL}(LK.PL_global_data{_TL}())             # a second initIO: still one hook
    @test count(h -> h === LK._freeStream_hook, LK.close_hooks) == 1
    mk() = LK.Snew(nothing, LK.SIO_NBUF | LK.SIO_OUTPUT | LK.SIO_TEXT, LK.Snullfunctions)
    s = mk()
    @test s.ld === nothing && s.context == 0
    ctx = LK.getStreamContext(ld, s)
    @test ctx != 0 && s.ld === ld && gd.stream_table[ctx] === s
    @test LK.getStreamContext(ld2, s) == ctx && s.ld === ld          # registered once: the first engine stays
    @test LK.Sclose(s) == 0
    @test gd.stream_table[ctx] === nothing && s.ld === nothing       # the hook forgot it, inside Sclose
    t = mk()                                                         # the database alone: no engine, no hook target
    ctx2 = LK.getStreamContext(gd, t)
    @test ctx2 != 0 && t.ld === nothing
    @test LK.Sclose(t) == 0
    @test gd.stream_table[ctx2] === t
    u = mk()                                                         # a stream no engine knows
    @test LK.Sclose(u) == 0 && u.ld === nothing && u.context == 0
end

# S13AL: a zipper whose entry is open (ZIP_READ_ENTRY) is closed LATER (the delay of pl-zip.c 690-692: `Sclose_zip_entry` closes it); an idle one is
# closed now: close_zipper dropped its path and the state is ZIP_CLOSE either way
@testset "ZIP1: zip_close_/2 delays the close of a zipper with an open entry, closes an idle one now" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    ctx = LK.foreign_context{_TL}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 2)
    z = LK.zipper{LK.PL_local_data{_TL}}("p", UInt64(0), 0)
    z.state = LK.ZIP_READ_ENTRY
    @test LK.unify_zipper(ld, a, z)
    LK.PL_put_atom(ld, a + 1, mk_sym(_TL, :c))
    @test LK.pl_zip_close2_va(ld, a, 2, ctx) == LK.FTRUE
    @test z.state == LK.ZIP_CLOSE
    @test z.path == "p"                         # delayed: close_zipper did not run
    b = LK.PL_new_term_refs(ld, 2)
    y = LK.zipper{LK.PL_local_data{_TL}}("q", UInt64(0), 0)
    @test LK.unify_zipper(ld, b, y)
    LK.PL_put_variable(ld, b + 1)               # an unbound comment is allowed
    @test LK.pl_zip_close2_va(ld, b, 2, ctx) == LK.FTRUE
    @test y.state == LK.ZIP_CLOSE
    @test y.path === nothing                    # close_zipper ran
    LK.PL_close_foreign_frame(ld, fid)
end

# S13AO: zip_lock/1 and zip_unlock/1 on a real zipper (pl-zip.c 706-726): the rows kl0-kl8 of the .pl, every expected value swipl 10.1.20's own (queried)
@testset "ZIP1: zip_lock/1 and zip_unlock/1 count the locks of a zipper (rows kl)" begin
    names = _zp_names("kl")
    @test names == ["kl$i" for i in 0:8]
    kl, ld = kernel_run(_TL, _ZP_PL, names)
    pe = _c(
        "err", _c("permission_error", _a("unlock"), _a("zipper"), _c("blob", _a("zipper")))
    )
    @test kl == [
        "ok",
        _row("kl0", _a("ok")),
        _row("kl1", pe),
        _row("kl2", pe),
        _row("kl3", pe),
        _row("kl4", pe),
        _row("kl5", pe),
        _row("kl6", _a("ok")),
        _row("kl7", _a("held")),
        _row(
            "kl8",
            _c(
                "err",
                _c(
                    "permission_error", _a("close"), _a("zipper"),
                    _c("blob", _a("zipper"))
                )
            )
        )
    ]
end

# S13AO: what the two predicates leave in the zipper: the owner and the count (zlock: owner = the thread, lock_count 1, then +1 for the same thread;
# zunlock: -1, and the owner is released when the count reaches 0)
@testset "ZIP1: zip_lock/1 and zip_unlock/1 leave the owner and the lock count in the zipper" begin
    kl, ld = kernel_run(_TL, _ZP_PL, ["kl7"])         # two locks, one unlock: held once
    @test kl == ["ok", _row("kl7", _a("held"))]
    z = LK._query_gd(ld).zippers[1]
    @test z.lock_count == 1
    @test z.owner != 0
    kl, ld = kernel_run(_TL, _ZP_PL, ["kl0"])         # one lock, one unlock: free
    z = LK._query_gd(ld).zippers[1]
    @test z.lock_count == 0
    @test z.owner == 0
    kl, ld = kernel_run(_TL, _ZP_PL, ["kl4"])         # an entry owns the zipper with no lock; the refused unlock leaves it so
    z = LK._query_gd(ld).zippers[1]
    @test z.lock_count == 0
end

# S13AO: zipper_goto/2 on a reader zipper over an input stream that holds an archive of three entries (pl-zip.c 972-1043): the rows kg0-kg19 of the .pl, every
# expected value swipl 10.1.20's own (queried). The archive is written by the kernel's own entry streams (UNVERIFIED by a run: if the testset fails, read
# kg1 first: it needs the reader over an input stream to find three entries)
@testset "ZIP1: zipper_goto/2 walks the entries of a reader zipper (kernel-only rows kg)" begin
    names = _zp_names("kg")
    @test names == ["kg$i" for i in 0:19]
    kl, ld = kernel_run(_TL, _ZP_PL, names)
    r(xs...) = _c("r", (_a(x) for x in xs)...)
    err(e...) = _c("err", e...)
    @test kl == [
        "ok",
        _row("kg0", _a("failed")),
        _row("kg1", r("yes", "yes", "yes", "no")),
        _row("kg2", r("no", "yes")),
        _row("kg3", err(_c("domain_error", _a("zipper_goto"), _a("bar")))),
        _row("kg4", _a("true")),
        _row("kg5", _a("true")),
        _row("kg6", _a("failed")),
        _row("kg7", err(_c("type_error", _a("string"), _c("f", _a("x"))))),
        _row("kg8", err(_a("instantiation_error"))),
        _row("kg9", err(_c("type_error", _a("zipper_goto"), _c("f", _a("x"))))),
        _row("kg10", err(_c("type_error", _a("zipper_goto"), "i1"))),
        _row("kg11", err(_a("instantiation_error"))),
        _row("kg12", err(_c("existence_error", _a("zip_entry"), "i0"))),
        _row("kg13", err(_c("type_error", _a("integer"), _a("foo")))),
        _row("kg14", err(_a("instantiation_error"))),
        _row("kg15", r("yes", "yes", "yes")),
        _row("kg16", _a("yes")),
        _row("kg17", _a("failed")),
        _row("kg18", _a("true")),
        _row("kg19", _c("ex", _a("zip_entry"), "i0"))
    ]
end

# S13AO: what zipper_goto/2 leaves in the zipper (the reader is the second zipper of a row: the first is the writer that made the archive): ZIP_SCAN after a
# found entry, a domain error and a refused name (the acquire ran, nothing released it); ZIP_IDLE after the end of the list, an unknown name, a refused
# offset and the type error of a term that is no `first`/`next`/`file`/`offset`
@testset "ZIP1: zipper_goto/2 leaves the zipper in ZIP_SCAN, or releases it" begin
    for (row, state) in (
        ("kg4", LK.ZIP_SCAN), ("kg3", LK.ZIP_SCAN), ("kg7", LK.ZIP_SCAN),
        ("kg1", LK.ZIP_IDLE), ("kg6", LK.ZIP_IDLE), ("kg12", LK.ZIP_IDLE),
        ("kg9", LK.ZIP_IDLE), ("kg10", LK.ZIP_IDLE), ("kg19", LK.ZIP_IDLE)
    )
        kl, ld = kernel_run(_TL, _ZP_PL, [row])
        zs = LK._query_gd(ld).zippers
        @test length(zs) == 2
        @test zs[2].reader !== nothing
        @test (row, zs[2].state) == (row, state)
    end
end

# S13AO: zipper_open_current/3 on the reader zipper of an archive of five entries (pl-zip.c 1060-1138): the rows ko0-ko16 of the .pl, every expected value swipl
# 10.1.20's own (queried). UNVERIFIED by a run: the kernel's reader (inflate of a deflated entry, the stored entry, the 5000-byte entries over two reads
# of the entry buffer, the BOM) is the first thing to read if the testset fails (ko8-ko13)
@testset "ZIP1: zipper_open_current/3 opens an entry stream on the current entry (kernel-only rows ko)" begin
    names = _zp_names("ko")
    @test names == ["ko$i" for i in 0:16]
    kl, ld = kernel_run(_TL, _ZP_PL, names)
    err(e...) = _c("err", e...)
    pe = err(
        _c("permission_error", _a("open_current"), _a("zipper"), _c("blob", _a("zipper")))
    )
    @test kl == [
        "ok",
        _row("ko0", _a("AB")),
        _row("ko1", _a("C")),
        _row("ko2", _a("AB")),
        _row("ko3", pe),
        _row("ko4", pe),
        _row("ko5", pe),
        _row("ko6", _c("r", _a("AB"), _a("C"), _a("AB"))),
        _row("ko7", _a("failed")),
        _row("ko8", _a("AB")),
        _row("ko9", _a("\uFEFFAB")),
        _row("ko10", _a("\u00ef\u00bb\u00bfAB")),
        _row("ko11", _a("same")),
        _row("ko12", _a("same")),
        _row("ko13", _a("same")),
        _row("ko14", _c("r", _a("read"), _a("octet"))),
        _row("ko15", _c("r", _a("iso_latin_1"), _a("text"))),
        _row("ko16", err(_c("domain_error", _a("stream_option"), _c("type", _a("bar")))))
    ]
end

# S13AO: after ko6 (open, close, goto, open, close ...) the reader zipper (the second zipper of the row) is ZIP_IDLE with no owner and the flag
# ZIP_RELEASE_ON_CLOSE set; a writer zipper (ko7) never got the flag
@testset "ZIP1: zipper_open_current/3 sets ZIP_RELEASE_ON_CLOSE; a closed entry releases the zipper" begin
    kl, ld = kernel_run(_TL, _ZP_PL, ["ko6"])
    z = LK._query_gd(ld).zippers[2]
    @test z.state == LK.ZIP_IDLE
    @test z.owner == 0
    @test (z.flags & LK.ZIP_RELEASE_ON_CLOSE) != 0
    kl, ld = kernel_run(_TL, _ZP_PL, ["ko7"])
    z = LK._query_gd(ld).zippers[1]
    @test (z.flags & LK.ZIP_RELEASE_ON_CLOSE) == 0
end

# S13AM: zipper_open_new_file_in_zip/4 is the body of pl-zip.c 889-945 (the rows ke0-ke25 of the .pl; every expected value but ke24's is swipl 10.1.20's own,
# queried, so the testset is a differential on the pinned answers). UNVERIFIED by a run when written: the byte counts of ke16-ke22 (the kernel's deflate
# against zlib's, minizip's headers) and the stream properties of ke19 are the first thing to read if the testset fails.
@testset "ZIP1: zipper_open_new_file_in_zip/4 opens an entry stream (kernel-only rows ke)" begin
    names = _zp_names("ke")
    @test names == ["ke$i" for i in 0:25]
    kl, ld = kernel_run(_TL, _ZP_PL, names)
    err(e...) = _c("err", e...)
    te(t, v) = err(_c("type_error", _a(t), v))
    de(t, v) = err(_c("domain_error", _a(t), v))
    pe(a) = err(_c("permission_error", _a(a), _a("zipper"), _c("blob", _a("zipper"))))
    ie = err(_a("instantiation_error"))
    @test kl == [
        "ok",
        _row("ke0", te("zipper", _a("foo"))),
        _row("ke1", ie),
        _row("ke2", de("zip_level", "i0")),
        _row("ke3", de("zip_method", _a("bar"))),
        _row("ke4", de("zip_level", "i10")),
        _row("ke5", te("integer", _a("x"))),
        _row("ke6", te("float", _a("x"))),
        _row("ke7", te("bool", _a("maybe"))),
        _row("ke8", te("string", _c("f", _a("x")))),
        _row("ke9", ie),
        _row("ke10", te("list", _a("notalist"))),
        _row("ke11", te("atom", "i1")),
        _row("ke12", te("string", _c("f", _a("x")))),
        _row("ke13", ie),
        _row("ke14", pe("new_file")),
        _row("ke15", pe("close")),
        _row("ke16", "i110"),
        _row("ke17", "i197"),
        _row("ke18", "i114"),
        _row("ke19", _c("r", _a("stream"), _a("write"), _a("binary"))),
        _row("ke20", "i117"),
        _row("ke21", "i136"),
        _row("ke22", "i198"),
        _row("ke23", _a("true")),
        _row("ke24", _a("opened")),
        _row(
            "ke25",
            _c(
                "r", _c("l", "i0", "i0", "i2", "i5", "i0", "i0", "i0"),
                _c("l", "i8", "i2", "i6", "i5", "i3", "i0", "i5"),
                _c("l", "i8", "i6", "i3", "i5", "i20", "i0", "i3"), _a("differ")
            )
        )
    ]
end

# S13AM: what the call leaves in the zipper (pl-zip.c 936-944): the state ZIP_WRITE_ENTRY (the acquire) and the flag ZIP_RELEASE_ON_CLOSE (set only when minizip
# opened the entry); a closed entry puts the zipper back to ZIP_IDLE (`Sclose_zip_entry`: the flag is set, so `zrelease`)
@testset "ZIP1: an open entry holds the zipper in ZIP_WRITE_ENTRY with ZIP_RELEASE_ON_CLOSE; closing it releases the zipper" begin
    kl, ld = kernel_run(_TL, _ZP_PL, ["ke24"])
    @test kl == ["ok", _row("ke24", _a("opened"))]
    z = LK._query_gd(ld).zippers[1]
    @test z.state == LK.ZIP_WRITE_ENTRY
    @test (z.flags & LK.ZIP_RELEASE_ON_CLOSE) != 0
    @test z.writer !== nothing
    kl, ld = kernel_run(_TL, _ZP_PL, ["ke16"])
    z = LK._query_gd(ld).zippers[1]
    @test z.state == LK.ZIP_CLOSE                # the entry closed (released to idle), then zip_close_/2
    @test z.path === nothing                     # close_zipper ran
    # a refused option leaves the zipper alone: no entry was acquired
    kl, ld = kernel_run(_TL, _ZP_PL, ["ke13"])
    z = LK._query_gd(ld).zippers[1]
    @test z.state == LK.ZIP_IDLE
    @test (z.flags & LK.ZIP_RELEASE_ON_CLOSE) == 0
end

# S13AM: the option table of pl-zip.c 876-885, the strlen of a char * (`_zip_cstr`)
@testset "ZIP1: zip_new_file_options and _zip_cstr" begin
    @test [(o.name, o.type) for o in LK.zip_new_file_options] == [
        (:extra, LK.OPT_STRING), (:comment, LK.OPT_STRING), (:time, LK.OPT_DOUBLE),
        (:method, LK.OPT_ATOM), (:level, LK.OPT_INT), (:zip64, LK.OPT_BOOL)
    ]
    @test LK._zip_cstr(UInt8[0x61, 0x00, 0x62]) == UInt8[0x61]
    @test LK._zip_cstr(UInt8[0x00]) == UInt8[]
    @test LK._zip_cstr(UInt8[]) == UInt8[]
    b = UInt8[0x61, 0x62]
    @test LK._zip_cstr(b) === b                  # no NUL: the vector itself
end

# S13AT: the Julia-level testsets of zip_open_archive, zip_open_archive_mem and SopenZIP follow the last kernel-row testset below.

# get_zipper: no term is a zipper; rc_strerror and the RC_* flags of pl-zip.h
@testset "ZIP1: get_zipper; rc_strerror; the RC_* flags; the tables of registration, options" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, mk_sym(_TL, :foo))
    @test LK.get_zipper(ld, t) === nothing
    # S13Y: a zipper the 3-argument `unify_zipper` gave its blob is found by it (the payload is its number in `gd.zippers`)
    z = LK.zipper{LK.PL_local_data{_TL}}("p", UInt64(0), 0)
    t2 = LK.PL_new_term_ref(ld)
    @test LK.unify_zipper(ld, t2, z)
    @test z.serial == 1
    @test gd.zippers == LK.AbstractZipper[z]
    @test LK.get_zipper(ld, t2) === z
    # a second zipper is the second slot
    z2 = LK.zipper{LK.PL_local_data{_TL}}("q", UInt64(0), 0)
    t3 = LK.PL_new_term_ref(ld)
    @test LK.unify_zipper(ld, t3, z2)
    @test z2.serial == 2 && LK.get_zipper(ld, t3) === z2 && LK.get_zipper(ld, t2) === z
    # S13AA: a blob numbered past `gd.zippers` (slot 3 of two) names no zipper: type_error(zipper, T), never an index error
    z3 = LK.zipper{LK.PL_local_data{_TL}}("r", UInt64(0), 3)
    t4 = LK.PL_new_term_ref(ld)
    @test LK.unify_zipper(gd, ld, t4, z3, LK.zipper[])
    @test length(gd.zippers) == 2
    @test LK.get_zipper(ld, t4) === nothing
    @test LK.rc_strerror(0) == "Unknown resource error"
    @test LK.rc_strerror(7) == "Unknown resource error"
    flags = (LK.RC_RDONLY, LK.RC_WRONLY, LK.RC_CREATE, LK.RC_TRUNC, LK.RC_RDWR)
    @test flags == (1, 2, 4, 8, 3)
    @test all(x -> x isa Int, flags)
    got = [(e.predicate_name, e.arity) for e in LK.PL_predicates_from_zip]
    @test got == [
        ("zip_open_stream", 3), ("zip_clone", 2), ("zip_close_", 2), ("zip_lock", 1),
        ("zip_unlock", 1), ("zipper_open_new_file_in_zip", 4), ("zipper_goto", 2),
        ("zipper_open_current", 3), ("zip_file_info_", 3),
        ("\$rc_handle", 1)
    ]
    @test all(e -> e.flags == LK.PL_FA_VARARGS, LK.PL_predicates_from_zip)
    @test [(o.name, o.type) for o in LK.zip_open_stream_options] ==
        [(:close_parent, LK.OPT_BOOL)]
    @test [(o.name, o.type) for o in LK.zipopen3_options] == [
        (:type, LK.OPT_ATOM), (:encoding, LK.OPT_ATOM), (:bom, LK.OPT_BOOL),
        (:release, LK.OPT_BOOL), (:reposition, LK.OPT_BOOL)
    ]
end

# ── S13AT: zip_open_archive_mem, zip_open_archive and SopenZIP (pl-zip.c 1328-1465) — Julia-level, no Prolog goal reaches them. No swipl oracle: the C functions
# are not predicates; the expected values follow the C text. Archives with a full entry are written by the kernel's own writer (`_zp_memzip` has crc 0).
function _zp_readall(s)::String
    io = IOBuffer()
    while (c = LK.Sgetcode(s)) >= 0
        write(io, Char(c))
    end
    return String(take!(io))
end
# the compressed and the uncompressed size of the entry a reader is at
function _zp_cur_sizes(u)::Tuple{Int, Int}
    info = LK.unz_file_info64()
    fname = zeros(UInt8, 256)
    extra = zeros(UInt8, 1025)
    comment = zeros(UInt8, 1025)
    @test LK.unzGetCurrentFileInfo64(
        u, info, fname, UInt(255), extra, UInt(1024), comment, UInt(1024)
    ) == LK.UNZ_OK
    return (Int(info.compressed_size), Int(info.uncompressed_size))
end
# a line of /proc/self/maps names `path`: the file is mapped now (Linux only)
_zp_mapped(path::String)::Bool =
    any(
        l -> endswith(l, path) || endswith(l, path * " (deleted)"),
        eachline("/proc/self/maps")
    )

@testset "ZIP1: zip_open_archive_mem opens a byte vector as a ZIP_MEMORY zipper (pl-zip.c 1385-1412)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    bytes = _zp_memzip(["a.txt" => "AB"])
    r = LK.zip_open_archive_mem(ld, bytes, LK.RC_RDONLY)
    @test r isa LK.zipper
    @test r.reader !== nothing && r.writer === nothing
    @test r.input isa LK.ZMemStream
    @test r.input_type == LK.ZIP_MEMORY
    @test r.flags == LK.ZIP_CLOSE_STREAM_ON_CLOSE
    @test r.path === nothing && r.mapped_file === nothing
    @test r.state == LK.ZIP_IDLE
    @test r.owner == 0 && r.lock_count == 0
    @test _zp_cur_name(r.reader) == "a.txt"
    @test LK.zip_close_archive(r) == 0
    # a vector that is not a `Vector{UInt8}` is copied and read the same
    r2 = LK.zip_open_archive_mem(ld, view(bytes, 1:length(bytes)), LK.RC_RDONLY)
    @test r2 isa LK.zipper && r2.input_type == LK.ZIP_MEMORY
    @test _zp_cur_name(r2.reader) == "a.txt"
    @test LK.zip_close_archive(r2) == 0
    # a region minizip cannot read: NULL (nothing)
    @test LK.zip_open_archive_mem(ld, UInt8[1, 2, 3], LK.RC_RDONLY) === nothing
    @test LK.zip_open_archive_mem(ld, UInt8[], LK.RC_RDONLY) === nothing
    @test LK.zip_open_archive_mem(ld, bytes[1:(end - 22)], LK.RC_RDONLY) === nothing     # the end record lost
    # assert((flags&RC_RDONLY))
    @test_throws AssertionError LK.zip_open_archive_mem(ld, bytes, 0)
    @test_throws AssertionError LK.zip_open_archive_mem(ld, bytes, LK.RC_WRONLY)
    # RC_RDWR holds the read bit
    r3 = LK.zip_open_archive_mem(ld, bytes, LK.RC_RDWR)
    @test r3 isa LK.zipper
    @test LK.zip_close_archive(r3) == 0
end

@testset "ZIP1: zip_open_archive writes an archive, SopenZIP writes entries and reads them back (pl-zip.c 1328-1383, 1423-1465)" begin
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    fid = LK.PL_open_foreign_frame(ld)
    dir = mktempdir()
    tmp = joinpath(dir, "rt.zip")
    # the writer: zipOpen2_64 over the file; input type ZIP_FILE, no input, the path kept
    w = LK.zip_open_archive(ld, tmp, 0)
    @test w isa LK.zipper
    @test w.writer !== nothing && w.reader === nothing
    @test w.input_type == LK.ZIP_FILE && w.input === nothing
    @test w.path == tmp && w.mapped_file === nothing
    @test w.state == LK.ZIP_IDLE
    s = LK.SopenZIP(ld, w, "x.txt", LK.RC_WRONLY)
    @test s isa LK.IOSTREAM
    @test w.state == LK.ZIP_WRITE_ENTRY
    @test (w.flags & LK.ZIP_RELEASE_ON_CLOSE) != 0
    @test LK.Sfputs(Vector{UInt8}("hello"), s) != -1
    @test LK.Sclose(s) == 0
    @test w.state == LK.ZIP_IDLE
    # a second entry with a directory in its name; a second SopenZIP while the first entry is open is a permission error and answers NULL
    s = LK.SopenZIP(ld, w, "y/z.txt", LK.RC_WRONLY)
    @test s isa LK.IOSTREAM
    @test LK.SopenZIP(ld, w, "q.txt", LK.RC_WRONLY) === nothing
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    @test w.state == LK.ZIP_WRITE_ENTRY
    @test LK.Sfputs(Vector{UInt8}("world!"), s) != -1
    @test LK.Sclose(s) == 0
    @test w.state == LK.ZIP_IDLE
    # a compressible entry: deflated at level 6, so its compressed size is far below its size
    s = LK.SopenZIP(ld, w, "big.txt", LK.RC_WRONLY)
    @test s isa LK.IOSTREAM
    @test LK.Sfputs(Vector{UInt8}("a"^1000), s) != -1
    @test LK.Sclose(s) == 0
    @test LK.zip_close_archive(w) == 0
    @test w.writer === nothing && w.path === nothing
    @test isfile(tmp) && filesize(tmp) > 0

    # the reader: the file is mapped, and opened through zip_open_archive_mem
    r = LK.zip_open_archive(ld, tmp, LK.RC_RDONLY)
    @test r isa LK.zipper
    @test r.reader !== nothing && r.writer === nothing
    @test r.input_type == LK.ZIP_MEMORY
    @test r.input isa LK.ZMemStream
    @test r.mapped_file !== nothing
    @test r.path == tmp
    @test (r.flags & LK.ZIP_CLOSE_STREAM_ON_CLOSE) != 0
    mapped_now = isfile("/proc/self/maps") ? _zp_mapped(realpath(tmp)) : true
    @test mapped_now
    s = LK.SopenZIP(ld, r, "y/z.txt", LK.RC_RDONLY)
    @test s isa LK.IOSTREAM
    @test r.state == LK.ZIP_READ_ENTRY
    @test (r.flags & LK.ZIP_RELEASE_ON_CLOSE) != 0
    # an entry is open: a second open is refused (permission error, NULL), the entry stays open
    @test LK.SopenZIP(ld, r, "x.txt", LK.RC_RDONLY) === nothing
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    @test r.state == LK.ZIP_READ_ENTRY
    @test _zp_readall(s) == "world!"
    @test LK.Sclose(s) == 0
    @test r.state == LK.ZIP_IDLE
    # a name that is not there (names are case sensitive): NULL with no error, the zipper stays in ZIP_SCAN; the next open goes on from ZIP_SCAN
    @test LK.SopenZIP(ld, r, "no/such/entry", LK.RC_RDONLY) === nothing
    @test LK.PL_exception(ld, 0) == 0
    @test r.state == LK.ZIP_SCAN
    @test LK.SopenZIP(ld, r, "X.TXT", LK.RC_RDONLY) === nothing
    @test LK.PL_exception(ld, 0) == 0
    s = LK.SopenZIP(ld, r, "x.txt", LK.RC_RDONLY)
    @test s isa LK.IOSTREAM
    @test _zp_readall(s) == "hello"
    @test LK.Sclose(s) == 0
    @test r.state == LK.ZIP_IDLE
    s = LK.SopenZIP(ld, r, "big.txt", LK.RC_RDONLY)
    @test s isa LK.IOSTREAM
    cs, us = _zp_cur_sizes(r.reader)
    @test us == 1000 && 0 < cs < 100                                       # deflated (level 0 would store the 1000 bytes)
    @test _zp_readall(s) == "a"^1000
    @test LK.Sclose(s) == 0
    @test LK.zip_close_archive(r) == 0
    @test r.mapped_file === nothing
    @test !(isfile("/proc/self/maps") && _zp_mapped(realpath(tmp)))          # the mapping is released

    # the same bytes through zip_open_archive_mem: no mapping, no path
    m = LK.zip_open_archive_mem(ld, read(tmp), LK.RC_RDONLY)
    @test m isa LK.zipper && m.mapped_file === nothing && m.path === nothing
    s = LK.SopenZIP(ld, m, "x.txt", LK.RC_RDONLY)
    @test s isa LK.IOSTREAM
    @test _zp_readall(s) == "hello"
    @test LK.Sclose(s) == 0
    @test LK.zip_close_archive(m) == 0

    # RC_RDWR takes the mapping branch too
    rw = LK.zip_open_archive(ld, tmp, LK.RC_RDWR)
    @test rw isa LK.zipper && rw.input_type == LK.ZIP_MEMORY &&
        rw.mapped_file !== nothing && rw.path == tmp
    @test LK.zip_close_archive(rw) == 0

    # files that cannot be opened: NULL; a mapping of a file minizip refuses is released
    @test LK.zip_open_archive(ld, joinpath(dir, "none.zip"), LK.RC_RDONLY) === nothing
    bad = joinpath(dir, "bad.zip")
    write(bad, fill(0xab, 100))
    @test LK.zip_open_archive(ld, bad, LK.RC_RDONLY) === nothing
    @test !(isfile("/proc/self/maps") && _zp_mapped(realpath(bad)))
    @test LK.zip_open_archive(ld, joinpath(dir, "no", "dir", "x.zip"), 0) === nothing
    LK.PL_close_foreign_frame(ld, fid)
    rm(dir; recursive=true, force=true)
end
