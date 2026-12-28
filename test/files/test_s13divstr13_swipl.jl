# ORIGINAL: no upstream file; LogicKernel's own rows for src/os/pl-file.jl (S13DIVSTR13).
# The expected lines of the first set are swipl 11.1.0's: `swipl -q -f none -F none -g "all(T),write(T),halt" test_s13divstr13_swipl.pl`.
# The row of an incomplete UTF-8 character at the end of the file is in test_sync10121_stream.jl (st04): 10.1.21 changed its answer.
# NOT RUN when written.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _DS13_PL = joinpath(@__DIR__, "test_s13divstr13_swipl.pl")
const _DS13_OUT = joinpath(@__DIR__, "test_s13divstr13_swipl.out")

# the text of the atom that the predicate `name`/1 of the row program answers, run in a fresh directory
function _ds13_text(name::Symbol)::String
    gd = LK.PL_global_data{_TL}()
    ld = LK.PL_local_data{_TL}(gd)
    st, _ = LK.load_file!(gd, ld, _DS13_PL)
    st === :ok || return "not loaded"
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_TL, name)), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(_TL, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    try
        rc = mktempdir(d -> cd(() -> LK.PL_next_solution(gd, ld, qid), d))
        (rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST) || return "no answer: $rc"
        return sym_text(only(lk_answers(ld, (a:a)...)))
    finally
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
end

function _ds13_compare(got::String, want::Vector{<:AbstractString}, n::Int)
    lines = split(chomp(got), '\n')
    @test length(want) == n
    @test length(lines) == length(want)
    for (g, w) in zip(lines, want)
        @test g == w
    end
end

@testset "S13DIVSTR13: stream attributes, pending input and wait_for_input/3" begin
    _ds13_compare(_ds13_text(:all), split(chomp(read(_DS13_OUT, String)), '\n'), 58)
end

# The differences that stand, each at its `# DIVERGES:` line of pl-file.jl: peek_string/3 on UTF-16, an IRI whose hook fails
# (errno 0), the order of `$streams_properties'/2.
@testset "S13DIVSTR13: answers that are the kernel's own" begin
    want = [
        "peek_pair_len-ex(representation_error(code_point))",
        "peek_len-yes(\"a\")",
        "iri_no_errno-yes('$(Base.Libc.strerror(0))')",
        "order-yes(opened)",
        "order_all-yes(opened)",
        "closed_prop-ex(existence_error(stream,handle))"
    ]
    _ds13_compare(_ds13_text(:ours), want, 6)
end

# white box from here: no goal of plain Prolog reads the stream table, sets errno or closes a stream as a host does.

function _ds13_engine()
    gd = LK.PL_global_data{_TL}()
    return gd, LK.PL_local_data{_TL}(gd)
end

function _ds13_stream(ld, io, flags::UInt32)
    s = LK._std_stream(ld, io, flags | LK.SIO_LBUF)
    s.position = s.posbuf
    return s
end

# get_stream_handle's line: the blob names the stream by its number in the table, whose entry is empty after the close
@testset "S13DIVSTR13: a stream blob holds the stream's number in the table" begin
    gd, ld = _ds13_engine()
    s = _ds13_stream(ld, IOBuffer(), LK.SIO_OUTPUT)
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_stream_ref(ld, t, s)
    a = LK.PL_get_atom(ld, t)
    ref = LK._stream_ref_of(ld, a)
    @test ref.read == 0 && ref.write == s.context && s.context != 0
    @test LK.get_stream_handle(ld, a, LK.SH_ERRORS | LK.SH_UNLOCKED) === s
    @test LK.is_stream_blob(ld, t)
    LK.freeStream(ld, s)
    @test gd.stream_table[ref.write] === nothing
    @test LK.get_stream_handle(ld, a, LK.SH_UNLOCKED) === nothing
    @test LK.is_stream_blob(ld, t)                          # the blob stays one
end

# freeStream's and _freeStream_hook's lines: Sclose runs the hook, for the engine that registered the stream only
@testset "S13DIVSTR13: Sclose by a host forgets the stream" begin
    gd, ld = _ds13_engine()
    @test count(h -> h === LK._freeStream_hook, LK.close_hooks) == 1
    _ds13_engine()
    @test count(h -> h === LK._freeStream_hook, LK.close_hooks) == 1    # once for the process
    s = _ds13_stream(ld, IOBuffer(), LK.SIO_OUTPUT)
    LK.getStreamContext(ld, s)
    n = s.context
    alias = lk_sym(_TL, :ds13h)
    LK.aliasStream(ld, gd, s, alias)
    LK.setFileNameStream(ld, gd, s, lk_sym(_TL, :ds13_name))
    @test haskey(gd.stream_aliases, sym_key(alias))
    @test s.ld === ld
    @test LK.Sclose(s, ld) == 0
    @test gd.stream_table[n] === nothing
    @test !haskey(gd.stream_aliases, sym_key(alias))
    @test !haskey(gd.stream_filenames, s)
    @test s.ld === nothing
    @test LK.freeStream(ld, s) === nothing                  # the closers' second run finds nothing
    u = _ds13_stream(ld, IOBuffer(), LK.SIO_OUTPUT)
    u.ld = nothing
    @test LK._freeStream_hook(u) === nothing                # no engine: nothing to do
end

# Sgetcode_intr's line: an EINTR that an earlier call left does not repeat the read at the end of the input
@testset "S13DIVSTR13: an old EINTR is not the read's" begin
    _, ld = _ds13_engine()
    s = _ds13_stream(ld, IOBuffer("a"), LK.SIO_INPUT)
    Base.Libc.errno(Base.Libc.EINTR)
    @test LK.Sgetcode_intr(ld, s, false) == Int('a')
    Base.Libc.errno(Base.Libc.EINTR)
    @test LK.Sgetcode_intr(ld, s, false) == -1
end

# set_stream's locale(L): the stream's locale is a snapshot, which a change of the locale's record does not reach
@testset "S13DIVSTR13: a stream keeps the locale as it was set" begin
    gd, ld = _ds13_engine()
    s = _ds13_stream(ld, IOBuffer(), LK.SIO_OUTPUT)
    a = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, a, lk_sym(_TL, :current_locale))
    rec = LK.getLocaleEx(gd, ld, a)
    @test rec isa LK.PL_locale_rec
    @test LK.set_stream(ld, s, a + 1, :locale, a)
    @test s.locale isa LK.PL_locale
    @test s.locale.decimal_point == rec.decimal_point
    @test s.locale.grouping !== rec.grouping
end

# re_buffer and skip_cr: pl-file.c:2991-3008 and 3042-3055
@testset "S13DIVSTR13: re_buffer and skip_cr" begin
    _, ld = _ds13_engine()
    s = _ds13_stream(ld, IOBuffer("abcdef"), LK.SIO_INPUT | LK.SIO_TEXT)
    @test LK.Sgetcode(s) == Int('a')
    LK.re_buffer(s, Vector{UInt8}("xyz"), 2, 2)
    @test s.limitp - s.bufp == 2                            # upstream drops the bytes it moved: the limit is `bufp + len`
    @test s.mem[s.bufp:(s.limitp - 1)] == UInt8['y', 'z']
    LK.re_buffer(s, Vector{UInt8}("xyz"), 4, 0)
    @test s.limitp == s.bufp
    s.newline = LK.SIO_NL_POSIX
    @test !LK.skip_cr(s) && s.newline == LK.SIO_NL_POSIX
    s.newline = LK.SIO_NL_DETECT
    @test LK.skip_cr(s) && s.newline == LK.SIO_NL_DOS
    @test LK.skip_cr(s)
    s.flags &= ~LK.SIO_TEXT
    @test !LK.skip_cr(s)
end

# mbsnrtowcs has no caller; it is upstream's for a libc without one
@testset "S13DIVSTR13: mbsnrtowcs counts the characters and stops at a half one" begin
    bytes = Vector{UInt8}("ab")
    GC.@preserve bytes begin
        src = Ref{Ptr{UInt8}}(pointer(bytes))
        @test LK.mbsnrtowcs(nothing, src, 2, 0, zeros(UInt8, LK.MBSTATE_BYTES)) == 2
        @test src[] == pointer(bytes) + 2
    end
end
