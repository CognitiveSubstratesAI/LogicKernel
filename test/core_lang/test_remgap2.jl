# ORIGINAL: white-box rows of the pl-file.c names REMGAP2 handled in src/os/pl-file.jl: dieIO, mbsnrtowcs, the predicate-name markers
# ($alias_stream/2, $stream_property/2, $stream_properties/2) and controlWrappedIO (a declared-equivalent candidate) — swipl cannot be asked for
# the C calls (dieIO, mbsnrtowcs: written from src/os/pl-file.c at the pin 18168e62); the predicate rows are swipl 10.1.20's
# answers, evidence/REMGAP2/probe_alias.pl and probe_fileno.pl (with their .out).
# test/core_lang/test_remgap2.jl
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/REMGAP2.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones (src/os/pl-file.jl is outside the ALL form: its path is not a `src/<file>.jl` name)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine without a boot: `(gd, ld)` with the foreign frame open."
function _rg_engine()
    gd = LK.setupProlog(_RG)
    ld = LK.PL_local_data{_RG}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"An input string stream on the text `txt` (ISO Latin-1, as `Sopen_string` opens it)."
_rg_in(txt::String)::LK.IOSTREAM =
    LK.Sopen_string(Vector{UInt8}(codeunits(txt)), length(codeunits(txt)), "r")

"`n` new term references, the first returned; each holds a fresh variable."
function _rg_vars(ld, n::Int)
    t = LK.PL_new_term_refs(ld, n)
    for i in 0:(n - 1)
        @test LK.PL_put_variable(ld, t + i)
    end
    return t
end

"The pending exception's formal as `(name, first argument text)`, and clear the exception."
function _rg_formal(ld)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    f = LK.PL_new_term_refs(ld, 2)
    @test LK._PL_get_arg(ld, 1, ex, f)                      # error(Formal, _)
    na = LK.PL_get_name_arity(ld, f)
    @test na !== nothing
    name = String(lk_name(na[1]))
    a1 = ""
    if na[2] >= 1 && LK._PL_get_arg(ld, 1, f, f + 1)
        a = LK.PL_get_atom(ld, f + 1)
        a === nothing || (a1 = String(lk_name(a)))
    end
    LK.PL_clear_exception(ld)
    return name, a1
end

"The names of the elements of the list `l` (the functor name of a compound, the atom itself)."
function _rg_names(ld, l::Int)
    names = String[]
    h = LK.PL_new_term_refs(ld, 1)
    tl = LK.PL_new_term_refs(ld, 1)
    lst = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_term(ld, lst, l)
    while LK.PL_get_list(ld, lst, h, tl)
        na = LK.PL_get_name_arity(ld, h)
        na === nothing || push!(names, String(lk_name(na[1])))
        @test LK.PL_put_term(ld, lst, tl)
    end
    return names
end

@testset "dieIO (pl-file.c:1474): close every stream, drop the stream and alias tables, standard streams only flushed" begin
    gd, ld = _rg_engine()
    @test ld.IO_initialised                                  # initIO ran with the local data
    sin, sout, serr = LK.Suser_input(ld), LK.Suser_output(ld), LK.Suser_error(ld)
    @test sin.context != 0 && sout.context != 0 && serr.context != 0   # initIO "add for enumeration"

    s = _rg_in("x")
    LK.getStreamContext(gd, s)
    LK.aliasStream(ld, gd, s, lk_sym(_RG, :remgap2_alias))
    @test !isempty(gd.stream_aliases)
    @test s.magic == LK.SIO_MAGIC
    # a standard stream is not closed by closeFiles, so its alias, alias names and file name stay for dieIO's own drops
    LK.aliasStream(ld, gd, sout, lk_sym(_RG, :remgap2_std_alias))
    LK.PL_register_atom(ld, lk_sym(_RG, :remgap2_std_file))   # seeded by hand: the reference `dieIO` gives back
    gd.stream_filenames[sout] = lk_sym(_RG, :remgap2_std_file)
    sctx = sout.context
    @test haskey(gd.stream_alias_names, sctx)
    @test haskey(gd.stream_filenames, sout)

    LK.dieIO(ld)

    @test !ld.IO_initialised                                 # GD->io_initialised = false
    @test s.magic != LK.SIO_MAGIC                            # closeFiles(true) closed it
    @test isempty(gd.stream_aliases)                         # destroyHTableWP(streamAliases)
    @test isempty(gd.stream_table)                           # destroyHTablePP(streamContext)
    @test !haskey(gd.stream_alias_names, sctx)               # delete the standard stream's context data ...
    @test !haskey(gd.stream_filenames, sout)                 # ... its file name
    @test sin.context == 0 && sout.context == 0 && serr.context == 0   # freeHeap(s->context), s->context = NULL
    # "Standard I/O is only flushed!": closeStream flushes the three, they are not closed
    @test sin.magic == LK.SIO_MAGIC && sout.magic == LK.SIO_MAGIC &&
        serr.magic == LK.SIO_MAGIC
    @test LK.PL_exception(ld, 0) == 0

    # a second call does nothing: `if ( GD->io_initialised )` is false
    t = _rg_in("y")
    LK.getStreamContext(gd, t)
    LK.aliasStream(ld, gd, t, lk_sym(_RG, :remgap2_alias2))
    LK.dieIO(ld)
    @test t.magic == LK.SIO_MAGIC
    @test length(gd.stream_table) == 1
    @test !isempty(gd.stream_aliases)
end

"The libc locale `LC_CTYPE` (glibc: category 0) set to `name`: the old one, or `nothing` when libc has no such locale."
function _rg_set_ctype(name::String)
    old = ccall(:setlocale, Ptr{UInt8}, (Cint, Ptr{UInt8}), 0, C_NULL)
    old_s = old == C_NULL ? "C" : unsafe_string(old)
    new = ccall(:setlocale, Ptr{UInt8}, (Cint, Cstring), 0, name)
    return new == C_NULL ? nothing : old_s
end

"`mbsnrtowcs(nothing, &us, nms, 0, &state)` over the bytes `bytes`: (count, bytes consumed)."
function _rg_mbsn(bytes::Vector{UInt8}, nms::Int)
    ps = zeros(UInt8, 16)                                    # mbstate_t, memset to 0
    src = Ref{Ptr{UInt8}}(pointer(bytes))
    GC.@preserve bytes begin
        n = LK.mbsnrtowcs(nothing, src, nms, 0, ps)
        return n, Int(src[] - pointer(bytes))
    end
end

@testset "mbsnrtowcs (pl-file.c:3010): count the multibyte characters of nms bytes, advance the source over them" begin
    bytes = Vector{UInt8}(codeunits("abc"))
    @test _rg_mbsn(bytes, 3) == (3, 3)
    @test _rg_mbsn(bytes, 2) == (2, 2)                       # `es = us+nms`: only nms bytes are read
    @test _rg_mbsn(bytes, 0) == (0, 0)                       # `while(us<es)` never runs: `*src = us`, count 0

    # the multibyte rows need a UTF-8 locale: C.UTF-8 on glibc
    old = _rg_set_ctype("C.UTF-8")
    if old === nothing
        @info "REMGAP2: libc has no C.UTF-8 locale, the multibyte rows of mbsnrtowcs were not run"
    else
        try
            u = Vector{UInt8}(codeunits("aé€"))              # 1 + 2 + 3 bytes, 3 characters
            @test _rg_mbsn(u, 6) == (3, 6)
            # cut inside the euro sign: `skip == (size_t)-2`, `*src = us` at the incomplete character, count what is complete
            @test _rg_mbsn(u, 4) == (2, 3)
            @test _rg_mbsn(u, 2) == (1, 1)                   # cut inside the é
            # a byte that starts no UTF-8 sequence: `skip == (size_t)-1`, the error count
            n, _ = _rg_mbsn(UInt8[0x61, 0xff, 0x62], 3)
            @test n == typemax(Csize_t)
        finally
            ccall(:setlocale, Ptr{UInt8}, (Cint, Cstring), 0, old)
        end
    end
end

@testset "PRED_IMPL-name markers: \$alias_stream/2, \$stream_property/2, \$stream_properties/2 answer as swipl 10.1.20" begin
    gd, ld = _rg_engine()
    ctx = LK.foreign_context{_RG}(LK.FRG_FIRST_CALL, UInt(0), nothing)

    # probe_alias.out a1: the alias user_input names a stream blob
    a = _rg_vars(ld, 2)
    @test LK.PL_put_atom(ld, a, lk_sym(_RG, :user_input))
    @test LK.pl_dalias_stream2_va(ld, a, 2, ctx) == LK.FTRUE
    @test LK.PL_get_stream(ld, a + 1, LK.SIO_INPUT) === LK.Suser_input(ld)
    # a2: an alias nothing has fails, no error
    a = _rg_vars(ld, 2)
    @test LK.PL_put_atom(ld, a, lk_sym(_RG, :nonesuch_alias))
    @test LK.pl_dalias_stream2_va(ld, a, 2, ctx) == LK.FFALSE
    @test LK.PL_exception(ld, 0) == 0
    # a3: not an atom, type_error(atom, 1)
    a = _rg_vars(ld, 2)
    @test LK.PL_put_integer(ld, a, 1)
    @test LK.pl_dalias_stream2_va(ld, a, 2, ctx) == LK.FFALSE
    @test _rg_formal(ld) == ("type_error", "atom")
    # a4: unbound, instantiation_error
    a = _rg_vars(ld, 2)
    @test LK.pl_dalias_stream2_va(ld, a, 2, ctx) == LK.FFALSE
    @test _rg_formal(ld) == ("instantiation_error", "")

    # q1..q4: the atom property `input` / `output` of the standard streams
    for (st, prop, want) in (
        (:user_input, :input, true),
        (:user_output, :input, false),
        (:user_output, :output, true)
    )
        p = _rg_vars(ld, 2)
        @test LK.PL_put_atom(ld, p, lk_sym(_RG, st))
        @test LK.PL_put_atom(ld, p + 1, lk_sym(_RG, prop))
        @test (LK.pl_dstream_property2_va(ld, p, 2, ctx) == LK.FTRUE) == want
    end
    p = _rg_vars(ld, 2)
    @test LK.PL_put_atom(ld, p, lk_sym(_RG, :nonesuch_stream))
    @test LK.PL_put_atom(ld, p + 1, lk_sym(_RG, :input))
    @test LK.pl_dstream_property2_va(ld, p, 2, ctx) == LK.FFALSE
    @test _rg_formal(ld) == ("existence_error", "stream")

    # n1, n2, l2: the property list of user_input has input, mode, alias, type, eof_action and buffer, and no `output`
    p = _rg_vars(ld, 2)
    @test LK.PL_put_atom(ld, p, lk_sym(_RG, :user_input))
    @test LK.pl_dstream_properties2_va(ld, p, 2, ctx) == LK.FTRUE
    names = _rg_names(ld, p + 1)
    for n in ("input", "mode", "alias", "type", "eof_action", "buffer")
        @test n in names
    end
    @test !("output" in names)
    p = _rg_vars(ld, 2)
    @test LK.PL_put_atom(ld, p, lk_sym(_RG, :nonesuch_stream))
    @test LK.pl_dstream_properties2_va(ld, p, 2, ctx) == LK.FFALSE
    @test _rg_formal(ld) == ("existence_error", "stream")
end

@testset "controlWrappedIO (pl-file.c:6030): a wrapped stream answers a control request as the plain stream does (declared-equivalent candidate)" begin
    gd, ld = _rg_engine()
    # the construct that replaces the function: `wrapIO` leaves `handle` and `functions` where they were (src/os/pl-stream.jl
    # `wrappedIO`); the requests that go through upstream's `control` read the stream itself: `_std_fileno` (file_no/1) and `Ssetenc`.
    sin = LK.Suser_input(ld)
    h, f = sin.handle, sin.functions
    fd0 = LK._std_fileno(ld, sin)
    @test fd0 == 0                                           # probe_fileno.out: before 0
    LK.wrapIO(gd, ld, sin, true)
    @test sin.wrapped !== nothing
    @test sin.handle === h && sin.functions === f
    @test LK._std_fileno(ld, sin) == fd0                     # probe_fileno.out: after 0 (set_prolog_IO wraps the input)
    @test LK.Ssetenc(sin, LK.ENC_UTF8) == 0
    @test sin.encoding == LK.ENC_UTF8

    # a stream that is no standard stream: no descriptor, wrapped or not
    s = _rg_in("x")
    @test LK._std_fileno(ld, s) == -1
    LK.wrapIO(gd, ld, s, true)
    @test LK._std_fileno(ld, s) == -1
    @test LK.closeStream(ld, s)                              # closeWrappedIO runs, the stream goes
    @test s.magic != LK.SIO_MAGIC
end
