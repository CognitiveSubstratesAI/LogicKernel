# ORIGINAL: packages/pcre/pcre4pl.c's blob functions write_pcre, save_pcre and load_pcre (52a0e9486c47) have no Prolog-level test that reaches them without
# libpcre2 and the qlf layer (upstream tests the saved state through `qsave_program`). The expected bytes are an independent python transcription of
# the C's field order (version, atom, nine pairs)
# over the varint of test_qlf_uint32.jl; the atom's bytes are those PL_qlf_put_atom writes. Nothing here has run (written edit-only).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel

const _PS_GROUPS = (
    :compile_options_flags, :capture_type, :optimise_flags, :jit_options_flags,
    :compile_ctx_flags,
    :compile_bsr_flags, :compile_newline_flags, :match_options_flags, :start_flags
)
# one (seen, flags) per group in the C's save order: all distinct, one with the 32-bit maximum
const _PS_PAIRS = [
    (1, 0x000003ef),
    (2, 0x000007d7),
    (3, 0x00000bbf),
    (4, 0xffffffff),
    (5, 0x0000138f),
    (6, 0x00001777),
    (7, 0x00001b5f),
    (8, 0x00001f47),
    (9, 0x0000232f)
]

function _ps_regex(pattern::String="a.c")
    re = LK.re_init_data(pattern)
    for (g, (s, f)) in zip(_PS_GROUPS, _PS_PAIRS)
        of = getfield(re, g)
        of.seen = UInt32(s)
        of.flags = UInt32(f)
    end
    return re
end

_ps_state(re) = [(getfield(re, g).seen, getfield(re, g).flags) for g in _PS_GROUPS]

# the stand-in for PL_qlf_put_atom: the pattern's byte length, then its bytes, each through the varint
# the atom codec is the kernel's PL_qlf_put_atom/PL_qlf_get_atom, which needs a database
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))
const _PS_LD = _rdb(Tuple{_R, Union{Nothing, _R}}[]).ld

# PL_qlf_put_atom and PL_qlf_get_atom work only on the stream of the state being written or read (pl-qlf.c): `f()` with `w` (`r`) that stream,
# as `saveXRBlob` and `getBlob` call the hooks.
function _ps_writing(f, ld, w)
    st = LK.wic_state{_R}()
    st.wicFd = w
    LK.initXR(st)
    ld.qlf_write_state = st
    try
        return f()
    finally
        ld.qlf_write_state = nothing
    end
end
function _ps_reading(f, ld, r)
    st = LK.wic_state{_R}()
    st.wicFd = r
    st.saved_version = LK.PL_QLF_VERSION
    st.wicFile = "x.qlf"
    st.load_state = LK.qlf_state{_R}("", "", false, nothing, nothing)
    LK.pushXrIdTable(st)
    ld.qlf_read_state = st
    try
        return f()
    finally
        ld.qlf_read_state = nothing
    end
end

# the bytes PL_qlf_put_atom writes for the atom with the text `text`
function _ps_atom_bytes(text::String)::Vector{UInt8}
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    _ps_writing(() -> LK.PL_qlf_put_atom(_PS_LD, LK.mk_sym(_R, Symbol(text)), w), _PS_LD, w)
    LK.Sflush(w)
    out = copy(bufp[][1:sizep[]])
    LK.Sclose(w)
    return out
end

function _ps_save(re)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    ok = _ps_writing(() -> LK.re_save_fields(_PS_LD, re, w), _PS_LD, w)
    LK.Sflush(w)
    out = sizep[] == 0 ? UInt8[] : copy(bufp[][1:sizep[]])
    LK.Sclose(w)
    return (ok, out)
end

_ps_reader(bytes::Vector{UInt8}) =
    LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(copy(bytes)), Ref(length(bytes)), "r")

# `re_load_fields` as `getBlob` runs it
_ps_load(r) = _ps_reading(() -> LK.re_load_fields(_PS_LD, r), _PS_LD, r)

# the C's layout for _ps_regex("a.c"): version 1, the atom (bytes 2:5 here stand for it), nine (seen, flags) pairs
const _PS_BYTES = UInt8[
    0x81,
    0x83,
    0x61,
    0x2e,
    0x63,
    0x81,
    0x6f,
    0x87,
    0x82,
    0x57,
    0x8f,
    0x83,
    0x3f,
    0x97,
    0x84,
    0x7f,
    0x7f,
    0x7f,
    0x7f,
    0x8f,
    0x85,
    0x0f,
    0xa7,
    0x86,
    0x77,
    0xae,
    0x87,
    0x5f,
    0xb6,
    0x88,
    0x47,
    0xbe,
    0x89,
    0x2f,
    0xc6
]

# The blob type's `write` hook on a blob of the regex `re` with the number `serial` (the C prints the blob's address): the text.
function _ps_write(re, serial::Int)::String
    ld = _PS_LD
    bytes = LK.re_blob_bytes(ld, re)
    blob, _ = LK.lookupBlob(ld.atoms, bytes, length(bytes), LK.pcre2_blob, nothing, ld)
    own = re.serial
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    w.encoding = LK.ENC_UTF8
    re.serial = serial
    ok = LK.write_pcre(ld, w, blob, 0)
    re.serial = own                                 # release_pcre reads it
    LK.Sflush(w)
    out = String(copy(bufp[][1:sizep[]]))
    LK.Sclose(w)
    @test ok
    return out
end

# pcre4pl.c write_pcre: "<regex>(%p, %.*WAs)"; %WAs is the pattern as a quoted atom, each here as swipl 10.1.20's writeq/1 writes it
# (the installed swipl has no library(pcre), so the whole text is read from the C).
@testset "write_pcre: <regex>(0x<number>, <the pattern as a quoted atom>)" begin
    @test _ps_write(LK.re_init_data("a.c"), 255) == "<regex>(0xff, 'a.c')"
    @test _ps_write(LK.re_init_data("abc"), 16) == "<regex>(0x10, abc)"
    @test _ps_write(LK.re_init_data("a)\"b"), 1) == "<regex>(0x1, 'a)\"b')"
    @test _ps_write(LK.re_init_data("it's"), 1) == "<regex>(0x1, 'it\\'s')"
    @test _ps_write(LK.re_init_data(""), 1) == "<regex>(0x1, '')"
end

@testset "re_save_fields: the bytes in the C's order" begin
    for text in ("a.c", "xy")
        ok, bytes = _ps_save(_ps_regex(text))
        @test ok
        @test bytes == vcat(UInt8[0x81], _ps_atom_bytes(text), _PS_BYTES[6:end])
    end
end

@testset "re_load_fields: the round trip" begin
    re = _ps_regex()
    _, bytes = _ps_save(re)
    r = _ps_reader(bytes)
    got = _ps_load(r)
    @test got !== nothing
    @test got.pattern == "a.c"
    @test _ps_state(got) == _ps_state(re)
    @test got !== re && got.serial == 0                     # a new regex; its blob numbers it (re_blob_bytes)
    @test LK.Sferror(r) == 0
    LK.Sclose(r)
    # the default flags are replaced by the saved ones (compile flags of _ps_regex are not the defaults)
    @test _ps_state(got)[1] != _ps_state(LK.re_init_data("a.c"))[1]
    # a bare default regex round-trips too
    d = LK.re_init_data("p")
    _, bytes = _ps_save(d)
    g = _ps_load(_ps_reader(bytes))
    @test g !== nothing && g.pattern == "p" && _ps_state(g) == _ps_state(d)
end

@testset "re_load_fields: a version other than 1 is refused with the stream error" begin
    _, bytes = _ps_save(_ps_regex())
    for v in (0x80, 0x82, 0xff)                              # version 0, 2, 127
        b = copy(bytes)
        b[1] = v
        r = _ps_reader(b)
        @test _ps_load(r) === nothing
        @test LK.Sferror(r) == 1
        @test r.message == "Version mismatch for PCRE2 blob load"
        LK.Sclose(r)
    end
end

@testset "re_load_fields: a stream with an error is nothing" begin
    _, bytes = _ps_save(_ps_regex())
    # a stream with an error makes the pair reads fail
    r = _ps_reader(bytes)
    LK.Sseterr(r, LK.SIO_FERR, "boom")
    @test _ps_load(r) === nothing
    LK.Sclose(r)
end

@testset "re_save_options_flag / re_load_options_flag" begin
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    of = LK.re_options_flags(UInt32(3), UInt32(0x12345))
    @test LK.re_save_options_flag(of, w)
    LK.Sflush(w)
    bytes = copy(bufp[][1:sizep[]])
    LK.Sclose(w)
    @test bytes == UInt8[0x83, 0x45, 0x46, 0x84]            # 3; then 0x12345 in groups of 7 bits: 0x45, 0x46, 0x04 with 0x80
    r = _ps_reader(bytes)
    into = LK.re_options_flags(UInt32(0), UInt32(0))
    @test LK.re_load_options_flag(r, into)
    @test (into.seen, into.flags) == (UInt32(3), UInt32(0x12345))
    LK.Sclose(r)
end
