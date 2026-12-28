# ORIGINAL: white-box rows of the 26 class-A functions of pl-qlf.c that QLF2 ported (zigzag_decode, qlfGet4BytesInt, qlfPut4BytesInt, qlfPutUInt32,
# qlfPutString, qlfPutStringW, getMagicString, putMagic, hashStreamContent; clauseFlags, predicateFlags, src_file_status; initXR, destroyXR,
# lookupXrId, initSourceMarks, closePredicateWic, qlfLoadError_ctx, init_rlabels, exit_rlabels, push_rlabel, init_wlabels, exit_wlabels,
# freeMapping, get_id, runInitialization, and the structs they take): no swipl-devel counterpart for the C calls (swipl cannot be asked for a static
# function of pl-qlf.c), so a row calls the Julia function. The bytes of the state file are checked against a state file swipl 10.1.20 wrote itself
# (`qcompile/1` of a two-clause file: evidence/QLF2A/oracle_qlf_bytes.txt): its magic line and its two trailing 4-byte part marks.
# test/core_lang/test_qlf2_classa.jl — the expected values come from swipl where it can be asked (the magic line, the 4-byte marks), else from
# the C text at the pin 18168e62 (src/pl-qlf.c), with a comment per row naming the line's logic, never from this kernel's own output.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/QLF2A.py.
using Test, LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-qlf.jl: the rows that hold atoms (get_id, predicateFlags, runInitialization, the source files) use the term type under test
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))      # `fatal_text`: the process end, behind the halt seam
include(joinpath(@__DIR__, "rules_common.jl"))        # `_R`, `_rs`, `_rf`, `_rnil`, `_RDB_unbooted`, `_radd!`

"The atom `name` of the term type `T`."
_qa_atom(::Type{T}, name::String) where {T} = lk_sym(T, Symbol(name))

"A fresh unbooted database and its engine, of the term type `T`."
function _qa_db(::Type{T}) where {T}
    gd = LK.setupProlog(T)
    return gd, LK.PL_local_data{T}(gd)
end

"The source file `name` of the term type `T`, created; `isfile` and `system` are set as asked."
function _qa_file(
    ::Type{T}, gd, name::String, isfile::Bool, system::Bool
) where {T}
    sf = LK.lookupSourceFile_unlocked(gd, _qa_atom(T, name), true)
    sf.isfile = isfile
    sf.system = system
    return sf
end

"What `f(w)` answers and the bytes it wrote to a memory stream (`setup(w)` runs first, on the open stream)."
function _qa_written(f; setup=w -> nothing)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    setup(w)
    r = f(w)
    LK.Sclose(w)
    return (r, sizep[] == 0 ? UInt8[] : bufp[][1:sizep[]])
end

"The bytes `f(w)` wrote."
_qa_bytes(f; setup=w -> nothing) = _qa_written(f; setup=setup)[2]

"A read stream over `bytes`."
_qa_in(bytes::Vector{UInt8}) = LK.Sopen_string(copy(bytes), length(bytes), "r")

# The bytes swipl 10.1.20 wrote (evidence/QLF2A/oracle_qlf_bytes.txt, `qcompile(t)` of `p(a). q(X) :- p(X).`): the first 22 bytes are the magic line and
# its NUL (`xxd`: 5357 492d 5072 6f6c 6f67 202e 716c 6620 6669 6c65 0a00), the last 8 are the two 4-byte big endian part marks 0x0000005a, 0x00000001.
const _QA_QLF_MAGIC = UInt8[
    0x53, 0x57, 0x49, 0x2d, 0x50, 0x72, 0x6f, 0x6c, 0x6f, 0x67, 0x20, 0x2e, 0x71, 0x6c,
    0x66, 0x20,
    0x66, 0x69, 0x6c, 0x65, 0x0a, 0x00
]
const _QA_QLF_TAIL = UInt8[0x00, 0x00, 0x00, 0x5a, 0x00, 0x00, 0x00, 0x01]

# ===================================================================================================================
# the primitives of the state file (pl-qlf.c:573-607, 696-706, 1860-1895, 2243-2405, 3170-3176)
# ===================================================================================================================

@testset "STR_NOLEN, FNV1A_64_OFFSET, FNV1A_64_PRIME (pl-qlf.c): the C values" begin
    @test LK.STR_NOLEN == typemax(UInt)                          # ((size_t)-1)
    @test LK.FNV1A_64_OFFSET == 0xcbf29ce484222325
    @test LK.FNV1A_64_PRIME == 0x00000100000001b3
    @test LK.FNV1A_64_OFFSET isa UInt64 && LK.FNV1A_64_PRIME isa UInt64
end

@testset "zigzag_decode (pl-qlf.c:597): (n >> 1) ^ -(n & 1), the inverse of zigzag_encode" begin
    @test LK.zigzag_decode(UInt64(0)) == 0
    @test LK.zigzag_decode(UInt64(1)) == -1
    @test LK.zigzag_decode(UInt64(2)) == 1
    @test LK.zigzag_decode(UInt64(3)) == -2
    @test LK.zigzag_decode(UInt64(4)) == 2
    @test LK.zigzag_decode(UInt64(0x7e)) == 63
    @test LK.zigzag_decode(UInt64(0x7f)) == -64
    @test LK.zigzag_decode(UInt64(0x80)) == 64
    @test LK.zigzag_decode(0xfffffffffffffffe) == typemax(Int64)
    @test LK.zigzag_decode(0xffffffffffffffff) == typemin(Int64)
    @test LK.zigzag_decode(UInt64(3)) isa Int64
    # the two are inverse over the range
    for n in (
        Int64(0), Int64(1), Int64(-1), Int64(63), Int64(-64), Int64(64), Int64(12345),
        Int64(-12345), typemax(Int64), typemin(Int64)
    )
        @test LK.zigzag_decode(LK.zigzag_encode(n)) == n
    end
end

@testset "qlfGet4BytesInt (pl-qlf.c:696): four bytes, the most significant first, as an int" begin
    get(bytes) = LK.qlfGet4BytesInt(_qa_in(bytes))
    @test get(UInt8[0x00, 0x00, 0x01, 0x02]) == 258
    @test get(UInt8[0xff, 0xff, 0xff, 0xfe]) == -2                 # the sign bit is bit 31
    @test get(UInt8[0x80, 0x00, 0x00, 0x00]) == typemin(Int32)
    @test get(UInt8[0x7f, 0xff, 0xff, 0xff]) == typemax(Int32)
    @test get(UInt8[0x00, 0x00, 0x00, 0x00]) == 0
    @test get(UInt8[0x01, 0x00, 0x00, 0x00]) == 16777216           # the first byte is the high one
    @test get(UInt8[0x00, 0x01, 0x00, 0x00]) == 65536
    @test get(UInt8[0x00, 0x00, 0x01, 0x00]) == 256
    @test get(UInt8[0x00, 0x00, 0x00, 0x01]) == 1
    @test get(UInt8[0x00, 0x00, 0x00, 0x01]) isa Int32
    # the marks swipl wrote at the end of a state file: 0x5a, then 1 (the first stream byte is consumed by the first call)
    s = _qa_in(_QA_QLF_TAIL)
    @test LK.qlfGet4BytesInt(s) == 0x5a
    @test LK.qlfGet4BytesInt(s) == 1
    # four bytes only: the fifth byte stays on the stream
    s = _qa_in(UInt8[0x00, 0x00, 0x00, 0x07, 0x42])
    @test LK.qlfGet4BytesInt(s) == 7
    @test LK.Sgetc(s) == 0x42
end

@testset "qlfPut4BytesInt (pl-qlf.c:2395): four bytes, the most significant first" begin
    put(v) = _qa_bytes(w -> LK.qlfPut4BytesInt(Int32(v), w))
    @test put(0x5a) == UInt8[0x00, 0x00, 0x00, 0x5a]               # the first mark of swipl's state file (oracle)
    @test put(1) == UInt8[0x00, 0x00, 0x00, 0x01]                  # the second one (oracle)
    @test put(258) == UInt8[0x00, 0x00, 0x01, 0x02]
    @test put(-2) == UInt8[0xff, 0xff, 0xff, 0xfe]                 # `(v>>24)&0xff` of the arithmetic shift
    @test put(typemin(Int32)) == UInt8[0x80, 0x00, 0x00, 0x00]
    @test put(typemax(Int32)) == UInt8[0x7f, 0xff, 0xff, 0xff]
    @test put(16777216) == UInt8[0x01, 0x00, 0x00, 0x00]
    @test put(65536) == UInt8[0x00, 0x01, 0x00, 0x00]
    @test put(256) == UInt8[0x00, 0x00, 0x01, 0x00]
    r, _ = _qa_written(w -> LK.qlfPut4BytesInt(Int32(5), w))
    @test r === nothing
    # write and read agree
    for v in
        (Int32(0), Int32(1), Int32(-1), Int32(123456789), typemin(Int32), typemax(Int32))
        @test LK.qlfGet4BytesInt(_qa_in(put(v))) == v
    end
    # the oracle marks, written back
    @test _qa_bytes(
        w -> (LK.qlfPut4BytesInt(Int32(0x5a), w); LK.qlfPut4BytesInt(Int32(1), w))
    ) ==
        _QA_QLF_TAIL
end

@testset "qlfPutUInt32 (pl-qlf.c:2371): a varint, 7 bits a byte, the low group first, 0x80 on the last byte" begin
    put(n) = _qa_bytes(w -> LK.qlfPutUInt32(UInt32(n), w))
    @test put(0) == UInt8[0x80]                                    # do-while: b = 0, i = 0, b |= 0x80
    @test put(1) == UInt8[0x81]
    @test put(127) == UInt8[0xff]
    @test put(128) == UInt8[0x00, 0x81]                            # group 0 (not last), then group 1 with 0x80
    @test put(129) == UInt8[0x01, 0x81]
    @test put(16383) == UInt8[0x7f, 0xff]
    @test put(16384) == UInt8[0x00, 0x00, 0x81]
    @test put(typemax(UInt32)) == UInt8[0x7f, 0x7f, 0x7f, 0x7f, 0x8f]    # 2^32 - 1: four groups of 0x7f, then the top 4 bits
    r, _ = _qa_written(w -> LK.qlfPutUInt32(UInt32(5), w))
    @test r === nothing
    @test _qa_bytes(
        w -> (LK.qlfPutUInt32(UInt32(0), w); LK.qlfPutUInt32(UInt32(128), w))
    ) ==
        UInt8[0x80, 0x00, 0x81]
end

@testset "qlfPutString (pl-qlf.c:2245): the count as qlfPutInt64, then the bytes; STR_NOLEN: strlen" begin
    put(s, len) = _qa_bytes(w -> LK.qlfPutString(s, UInt(len), w))
    @test put("abc", 3) == UInt8[0x86, 0x61, 0x62, 0x63]           # qlfPutInt64(3) = zigzag 6 = 0x86
    @test put("abc", 0) == UInt8[0x80]                             # zero bytes: only the count
    @test put("abcd", 2) == UInt8[0x84, 0x61, 0x62]                # `len` bytes of a longer string
    @test put("", 0) == UInt8[0x80]
    @test put(UInt8[0xff, 0x01, 0x00, 0x7a], 4) == UInt8[0x88, 0xff, 0x01, 0x00, 0x7a]    # a NUL inside is written when `len` says so
    @test put(UInt8[0xff, 0x01], 2) == UInt8[0x84, 0xff, 0x01]     # byte vectors: the bytes as they are
    # STR_NOLEN: strlen(s), the bytes up to the first NUL
    @test _qa_bytes(w -> LK.qlfPutString("abc", LK.STR_NOLEN, w)) ==
        UInt8[0x86, 0x61, 0x62, 0x63]
    @test _qa_bytes(w -> LK.qlfPutString("ab\0cd", LK.STR_NOLEN, w)) ==
        UInt8[0x84, 0x61, 0x62]
    @test _qa_bytes(w -> LK.qlfPutString(UInt8[0x41, 0x00, 0x42], LK.STR_NOLEN, w)) ==
        UInt8[0x82, 0x41]
    @test _qa_bytes(w -> LK.qlfPutString("", LK.STR_NOLEN, w)) == UInt8[0x80]
    # 64 bytes: the count takes two bytes (qlfPutInt64(64) = 00 81)
    @test put("x"^64, 64) == vcat(UInt8[0x00, 0x81], fill(0x78, 64))
    r, _ = _qa_written(w -> LK.qlfPutString("a", UInt(1), w))
    @test r === nothing
end

@testset "qlfPutStringW (pl-qlf.c:2266): the count in code points, then the UTF-8 text; the stream's encoding is kept" begin
    put(s, len) = _qa_bytes(w -> LK.qlfPutStringW(s, UInt(len), w))
    @test put(UInt32[0x61, 0x62], 2) == UInt8[0x84, 0x61, 0x62]
    # a, U+00E9 (2 UTF-8 bytes), U+20AC (3 bytes): the count is 3 code points, not 6 bytes
    @test put(UInt32[0x61, 0xe9, 0x20ac], 3) ==
        UInt8[0x86, 0x61, 0xc3, 0xa9, 0xe2, 0x82, 0xac]
    @test put(UInt32[0x1f600], 1) == UInt8[0x82, 0xf0, 0x9f, 0x98, 0x80]    # U+1F600: 4 bytes
    @test put(UInt32[0x61, 0x62, 0x63], 2) == UInt8[0x84, 0x61, 0x62]       # `len` code points of a longer vector
    @test put(UInt32[], 0) == UInt8[0x80]
    # STR_NOLEN: wcslen, up to the first 0
    @test put(UInt32[0x61, 0x00, 0x62], LK.STR_NOLEN) == UInt8[0x82, 0x61]
    @test put(UInt32[0x61, 0x62], LK.STR_NOLEN) == UInt8[0x84, 0x61, 0x62]
    # the stream's encoding is restored: set to ASCII before the call, ASCII after (oenc), and UTF-8 only inside
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    w = LK.Sopenmem(bufp, Ref(0), "w")
    w.encoding = LK.ENC_ASCII
    @test LK.qlfPutStringW(UInt32[0x20ac], UInt(1), w) === nothing
    @test w.encoding == LK.ENC_ASCII
    w.encoding = LK.ENC_ISO_LATIN_1
    LK.qlfPutStringW(UInt32[0x61], UInt(1), w)
    @test w.encoding == LK.ENC_ISO_LATIN_1
    LK.Sclose(w)
end

@testset "getMagicString (pl-qlf.c:573): bytes up to the NUL into buf; NULL on EOF or too long" begin
    # the magic line of a state file swipl wrote (oracle), buffer of 40: the line, then the next byte stays on the stream
    s = _qa_in(vcat(_QA_QLF_MAGIC, UInt8[0x10, 0x81]))
    buf = zeros(UInt8, 40)
    got = LK.getMagicString(s, buf, 40)
    @test got === buf
    @test buf[1:length(_QA_QLF_MAGIC)] == _QA_QLF_MAGIC
    @test LK.Sgetc(s) == 0x10

    s = _qa_in(UInt8[0x61, 0x62, 0x63, 0x00, 0x7a])
    buf = fill(0xee, 8)
    @test LK.getMagicString(s, buf, 8) === buf
    @test buf[1:4] == UInt8[0x61, 0x62, 0x63, 0x00]
    @test buf[5] == 0xee                                           # nothing written past the NUL
    @test LK.Sgetc(s) == 0x7a

    # maxlen counts the NUL: "abc\0" fits in 5 (maxlen is 1 after the NUL: > 0)
    s = _qa_in(UInt8[0x61, 0x62, 0x63, 0x00])
    buf = zeros(UInt8, 5)
    @test LK.getMagicString(s, buf, 5) === buf
    # ... and not in 4: the NUL is read at maxlen == 0, `if ( maxlen > 0 )` is false: NULL (the C quirk)
    s = _qa_in(UInt8[0x61, 0x62, 0x63, 0x00])
    buf = zeros(UInt8, 4)
    @test LK.getMagicString(s, buf, 4) === nothing
    # no NUL within maxlen: NULL
    s = _qa_in(UInt8[0x61, 0x62, 0x63, 0x64, 0x65, 0x66])
    buf = zeros(UInt8, 4)
    @test LK.getMagicString(s, buf, 4) === nothing
    # EOF before the NUL: `(char)EOF` is 0xff, not 0, so the body runs and returns NULL
    s = _qa_in(UInt8[0x61, 0x62])
    buf = fill(0xee, 8)
    @test LK.getMagicString(s, buf, 8) === nothing
    # the C loop returns at the first EOF: `*s` got the 0xff of (char)EOF and nothing after it is written (QLF2A-M3 reads on to
    # the end of the buffer: `false && return nothing` leaves 0xff in buf[4:8])
    @test buf[1:3] == UInt8[0x61, 0x62, 0xff]
    @test all(==(0xee), buf[4:8])
    # an empty stream: EOF at once
    s = _qa_in(UInt8[])
    buf = zeros(UInt8, 8)
    @test LK.getMagicString(s, buf, 8) === nothing
    # the empty magic string: a NUL first, maxlen 7 > 0
    s = _qa_in(UInt8[0x00, 0x41])
    buf = fill(0x55, 8)
    @test LK.getMagicString(s, buf, 8) === buf
    @test buf[1] == 0x00
end

@testset "putMagic (pl-qlf.c:3170): the string, then the NUL (EOS); true" begin
    r, bytes = _qa_written(w -> LK.putMagic("SWI-Prolog .qlf file\n", w))
    @test r === true
    @test bytes == _QA_QLF_MAGIC                                   # the bytes at the head of swipl's own state file (oracle)
    r, bytes = _qa_written(w -> LK.putMagic("", w))
    @test r === true && bytes == UInt8[0x00]
    @test _qa_bytes(w -> LK.putMagic("ab\0cd", w)) == UInt8[0x61, 0x62, 0x00]       # `for(; *s; s++)`: up to the first NUL
    @test _qa_bytes(w -> LK.putMagic(UInt8[0x41, 0x42], w)) == UInt8[0x41, 0x42, 0x00]
    @test _qa_bytes(w -> LK.putMagic(UInt8[0x41, 0x00, 0x42], w)) == UInt8[0x41, 0x00]
    # putMagic and getMagicString agree
    buf = zeros(UInt8, 40)
    s = _qa_in(_qa_bytes(w -> LK.putMagic("SWI-Prolog state (www.swi-prolog.org)\n", w)))
    got = LK.getMagicString(s, buf, 40)
    @test got === buf &&
        String(buf[1:(findfirst(==(0x00), buf) - 1)]) ==
          "SWI-Prolog state (www.swi-prolog.org)\n"
end

@testset "hashStreamContent (pl-qlf.c:1875): FNV-1a 64 over what is left to read; 0 if the stream has an error" begin
    hash(bytes) = LK.hashStreamContent(_qa_in(bytes))
    @test hash(UInt8[]) == LK.FNV1A_64_OFFSET                      # no byte: the offset basis
    # the published FNV-1a 64 test vectors
    @test hash(Vector{UInt8}(codeunits("a"))) == 0xaf63dc4c8601ec8c
    @test hash(Vector{UInt8}(codeunits("foobar"))) == 0x85944171f73967e8
    # more than one 4096-byte read: 5000 and 6000 bytes (the values computed with an FNV-1a 64 loop outside this kernel)
    @test hash(fill(UInt8('x'), 5000)) == 0x5d45fa080be4e345
    @test hash(repeat(UInt8[0x61, 0x62], 3000)) == 0x2b279740a1948795
    @test hash(UInt8[0x00]) == (LK.FNV1A_64_OFFSET * LK.FNV1A_64_PRIME)     # xor 0 leaves the hash, the multiply is mod 2^64
    # only what is LEFT to read: one byte consumed first
    s = _qa_in(Vector{UInt8}(codeunits("abcd")))
    @test LK.Sgetc(s) == UInt8('a')
    @test LK.hashStreamContent(s) == 0x003f3219133dae62            # FNV-1a 64 of "bcd"
    @test LK.hashStreamContent(s) == LK.FNV1A_64_OFFSET            # and the stream is at its end: nothing is left
    # a stream with an error: 0, whatever was read
    s = _qa_in(Vector{UInt8}(codeunits("abc")))
    s.flags |= LK.SIO_FERR
    @test LK.hashStreamContent(s) == 0
    @test LK.hashStreamContent(s) isa UInt64
    # KILL2 (QLF2A-H5, the read size 4096 -> 4095): on a stream that is an error when read past its end (`SIO_FEOF2ERR`, eof_action(error); pl-stream.c
    # S__fillbuf: `if ( s->flags & (SIO_FEOF|SIO_FERR) ) { if ( s->flags & SIO_FEOF2ERR ) Sseterr(s, SIO_FEOF2|SIO_FERR, NULL); ...`) the number of reads that
    # touch the end of the data decides the answer, because the last line is `Sferror(s) != 0 ? 0 : hash`.
    #   4095 bytes, 4096 per read: the first read is short (it reaches the end, SIO_FEOF), the next read is past the end: SIO_FERR, answer 0.
    #          mutant (4095 per read): the first read is exact, the next one reaches the end for the first time: no error, the hash.
    #   4096 bytes, 4096 per read: the first read is exact, the next one reaches the end: no error, the hash.
    #          mutant: a read of 4095, a read of 1 that reaches the end, a read past it: SIO_FERR, answer 0.
    b4095 = fill(UInt8('x'), 4095)
    b4096 = fill(UInt8('x'), 4096)
    h4095 = hash(b4095)
    h4096 = hash(b4096)
    @test h4095 != 0 && h4096 != 0 && h4095 != h4096              # the two hashes are real values (no flag: no error)
    s = _qa_in(b4095)
    s.flags |= LK.SIO_FEOF2ERR
    @test LK.hashStreamContent(s) == 0
    @test (s.flags & LK.SIO_FERR) != 0
    s = _qa_in(b4096)
    s.flags |= LK.SIO_FEOF2ERR
    @test LK.hashStreamContent(s) == h4096
    @test (s.flags & LK.SIO_FERR) == 0
end

# ===================================================================================================================
# the flags (pl-qlf.c:220-230, 2650-2656, 2875-2887, 3123-3142)
# ===================================================================================================================

@testset "PRED_* and CLAUSE_* constants (pl-qlf.c:220-230): the bits of the state file" begin
    @test (
        LK.PRED_SYSTEM, LK.PRED_HIDE_CHILDS, LK.PRED_DET, LK.PRED_MULTIFILE,
        LK.PRED_DYNAMIC,
        LK.PRED_NON_TERMINAL
    ) == UInt32.((0x01, 0x02, 0x04, 0x08, 0x10, 0x20))
    @test (
        LK.CLAUSE_UNIT_CLAUSE,
        LK.CLAUSE_SSU_COMMIT,
        LK.CLAUSE_SSU_CHOICE,
        LK.CLAUSE_HEAD_TERMS
    ) ==
        UInt32.((0x01, 0x02, 0x04, 0x08))
end

@testset "src_file_status (pl-qlf.c:2650): s/u a system/user file, S/U a source that is not a file" begin
    gd, _ = _qa_db(_R)
    @test LK.src_file_status(_qa_file(_R, gd, "/qa/f1", true, true)) == Int('s')
    @test LK.src_file_status(_qa_file(_R, gd, "/qa/f2", true, false)) == Int('u')
    @test LK.src_file_status(_qa_file(_R, gd, "/qa/f3", false, true)) == Int('S')
    @test LK.src_file_status(_qa_file(_R, gd, "/qa/f4", false, false)) == Int('U')
    @test LK.src_file_status(_qa_file(_R, gd, "/qa/f4", false, false)) isa Int
end

@testset "clauseFlags (pl-qlf.c:2875): UNIT_CLAUSE, SSU_COMMIT_CLAUSE, SSU_CHOICE_CLAUSE, CL_HEAD_TERMS each to its bit" begin
    db = _RDB_unbooted()
    fact = _radd!(db, _rf("qa_f", _rs("a")))
    @test (fact.flags & LK.UNIT_CLAUSE) != 0                       # a fact has no body: UNIT_CLAUSE
    @test LK.clauseFlags(fact) & LK.CLAUSE_UNIT_CLAUSE == LK.CLAUSE_UNIT_CLAUSE
    f0 = fact.flags
    fact.flags = UInt32(0)
    @test LK.clauseFlags(fact) == 0
    fact.flags = LK.UNIT_CLAUSE
    @test LK.clauseFlags(fact) == 0x01
    fact.flags = LK.SSU_COMMIT_CLAUSE
    @test LK.clauseFlags(fact) == 0x02
    fact.flags = LK.SSU_CHOICE_CLAUSE
    @test LK.clauseFlags(fact) == 0x04
    fact.flags = LK.CL_HEAD_TERMS
    @test LK.clauseFlags(fact) == 0x08
    fact.flags = LK.UNIT_CLAUSE | LK.SSU_CHOICE_CLAUSE | LK.CL_HEAD_TERMS
    @test LK.clauseFlags(fact) == 0x0d
    fact.flags =
        LK.UNIT_CLAUSE | LK.SSU_COMMIT_CLAUSE | LK.SSU_CHOICE_CLAUSE | LK.CL_HEAD_TERMS
    @test LK.clauseFlags(fact) == 0x0f
    fact.flags = ~(
        LK.UNIT_CLAUSE | LK.SSU_COMMIT_CLAUSE | LK.SSU_CHOICE_CLAUSE | LK.CL_HEAD_TERMS |
        LK.CL_SHARED_SLOTS                                          # CL_SHARED_SLOTS has its own bit (test_lb14_shared_slots.jl)
    )
    @test LK.clauseFlags(fact) == 0                                 # the other CL_* bits do not appear in the state file
    @test LK.clauseFlags(fact) isa UInt32
    fact.flags = f0
    # a rule has a body: no UNIT_CLAUSE
    rule = _radd!(db, _rf("qa_r", _rv(1)), _rf("qa_f", _rv(1)))
    @test LK.clauseFlags(rule) & LK.CLAUSE_UNIT_CLAUSE == 0
end

@testset "predicateFlags (pl-qlf.c:3123): the kernel class is a system predicate; the others get each P_* bit" begin
    gd, _ = _qa_db(_R)
    def = LK.lookupProcedure(_rs("qa_pf"), 0, LK.MODULE_user(gd)).definition
    kernel = _qa_atom(_R, "kernel")
    user = _qa_atom(_R, "user")
    pf(flags, cls) = (def.flags=UInt64(flags); LK.predicateFlags(def, cls))
    # the class `kernel`: P_LOCKED and not HIDE_CHILDS: PRED_SYSTEM; anything else PRED_SYSTEM|PRED_HIDE_CHILDS
    @test pf(LK.P_LOCKED, kernel) == LK.PRED_SYSTEM
    @test pf(LK.P_LOCKED | LK.HIDE_CHILDS, kernel) == (LK.PRED_SYSTEM | LK.PRED_HIDE_CHILDS)
    @test pf(0, kernel) == (LK.PRED_SYSTEM | LK.PRED_HIDE_CHILDS)
    @test pf(LK.HIDE_CHILDS, kernel) == (LK.PRED_SYSTEM | LK.PRED_HIDE_CHILDS)
    @test pf(LK.P_DYNAMIC, kernel) == (LK.PRED_SYSTEM | LK.PRED_HIDE_CHILDS)    # the other flags are not looked at in this class
    @test pf(LK.P_LOCKED | LK.P_DYNAMIC | LK.P_MULTIFILE, kernel) == LK.PRED_SYSTEM
    # another class: one bit each
    @test pf(0, user) == 0
    @test pf(LK.P_LOCKED, user) == LK.PRED_SYSTEM
    @test pf(LK.HIDE_CHILDS, user) == LK.PRED_HIDE_CHILDS
    @test pf(LK.P_DET, user) == LK.PRED_DET
    @test pf(LK.P_MULTIFILE, user) == LK.PRED_MULTIFILE
    @test pf(LK.P_DYNAMIC, user) == LK.PRED_DYNAMIC
    @test pf(LK.P_NON_TERMINAL, user) == LK.PRED_NON_TERMINAL
    @test pf(LK.P_LOCKED | LK.P_DET | LK.P_DYNAMIC, user) ==
        (LK.PRED_SYSTEM | LK.PRED_DET | LK.PRED_DYNAMIC)
    @test pf(
        LK.P_LOCKED | LK.HIDE_CHILDS | LK.P_DET | LK.P_MULTIFILE | LK.P_DYNAMIC |
        LK.P_NON_TERMINAL, user
    ) == 0x3f
    @test pf(LK.P_LOCKED, user) isa UInt32
    @test pf(LK.P_LOCKED, _qa_atom(_R, "system")) == LK.PRED_SYSTEM      # not `kernel`: the bits only
    @test pf(0, _qa_atom(_R, "system")) == 0
end

# ===================================================================================================================
# the XR table, the writer's administration, the structs (pl-qlf.c:235-293, 393-433, 2423-2445, 3114-3121, 3276-3283, 4379-4386)
# ===================================================================================================================

@testset "freeMapping (pl-qlf.c:4379): the hook of the identifier map; `destroyXR` releases the entries" begin
    @test LK.freeMapping(UInt64(1), UInt64(2)) === nothing
    @test LK.freeMapping(UInt64(0), UInt64(0)) === nothing
    t = LK.newHTable(16, nothing, LK.freeMapping)
    @test t isa LK.Table{Nothing, typeof(LK.freeMapping)}
    LK.addHTable(t, UInt64(5), UInt64(6))
    @test LK.destroyHTable(t) === nothing
end

@testset "xr_table (pl-qlf.c:243): INIT_DYN_ARRAY: the three first blocks are the one preallocated vector" begin
    @test LK.XR_BLOCKS == 32
    t = LK.xr_table(nothing)
    @test t.id == 0 && t.previous === nothing
    @test length(t.blocks) == LK.XR_BLOCKS
    @test length(t.preallocated) == 7 && all(==(0), t.preallocated)
    @test t.blocks[1] === t.preallocated && t.blocks[2] === t.preallocated &&
        t.blocks[3] === t.preallocated
    @test all(isnothing, t.blocks[4:end])
    t2 = LK.xr_table(t)
    @test t2.previous === t && t2.id == 0
    @test t2.preallocated !== t.preallocated                       # each table has its own block
    @test t.id isa UInt32
end

@testset "wic_state{T}() (pl-qlf.c:263): a zeroed state; the field types of the table of identifiers" begin
    st = LK.wic_state{_R}()
    @test st.wicFile === nothing && st.mkWicFile === nothing && st.wicFd === nothing
    @test st.currentPred === nothing && st.currentSource === nothing
    @test st.idMap === nothing && st.savedXRTable === nothing && st.savedXRTableId == 0
    @test st.source_mark_head === nothing && st.source_mark_tail === nothing &&
        st.has_source_marks === false
    @test st.saved_version == 0 && st.obfuscate == 0 && st.load_nesting == 0
    @test st.load_state === nothing && st.XR === nothing && st.invalid_wide_chars == 0 &&
        st.parent === nothing
    @test fieldtype(LK.wic_state{_R}, :idMap) ==
        Union{Nothing, LK.Table{Nothing, typeof(LK.freeMapping)}}
    @test fieldtype(LK.wic_state{_R}, :savedXRTable) ==
        Union{Nothing, LK.Table{Nothing, Nothing}}
    # the parts a state holds
    sm = LK.source_mark(5, nothing)
    @test sm.file_index == 5 && sm.next === nothing
    pt = LK.path_translated{_R}(nothing, _qa_atom(_R, "from"), _qa_atom(_R, "to"))
    @test sym_key(pt.from) == sym_key(_qa_atom(_R, "from")) &&
        sym_key(pt.to) == sym_key(_qa_atom(_R, "to"))
    qs = LK.qlf_state{_R}("/save", "/load", true, pt, nothing)
    @test qs.save_dir == "/save" && qs.load_dir == "/load" && qs.has_moved &&
        qs.translated === pt
    st.load_state = qs
    st.parent = LK.wic_state{_R}()
    @test st.load_state === qs && st.parent isa LK.wic_state{_R}
end

@testset "lookupXrId (pl-qlf.c:393): ids 1..7 in the preallocated block; the id 2^idx up to 2^(idx+1)-1 at 1.. of block idx" begin
    st = LK.wic_state{_R}()
    t = LK.xr_table(nothing)
    st.XR = t
    for i in 1:7
        t.preallocated[i] = UInt64(100 + i)
    end
    t.blocks[4] = UInt64[200, 201, 202, 203, 204, 205, 206, 207]               # ids 8..15
    t.blocks[5] = UInt64[300 + i for i in 0:15]                                # ids 16..31
    t.blocks[6] = UInt64[400 + i for i in 0:31]                                # ids 32..63
    for i in 1:7
        @test LK.lookupXrId(st, UInt32(i)) == 100 + i
    end
    @test LK.lookupXrId(st, UInt32(8)) == 200                      # idx 3: the first place of its block
    @test LK.lookupXrId(st, UInt32(9)) == 201
    @test LK.lookupXrId(st, UInt32(15)) == 207
    @test LK.lookupXrId(st, UInt32(16)) == 300
    @test LK.lookupXrId(st, UInt32(31)) == 315
    @test LK.lookupXrId(st, UInt32(32)) == 400
    @test LK.lookupXrId(st, UInt32(63)) == 431
    @test LK.lookupXrId(st, UInt32(4)) isa UInt64
    # a block that was never made: the lookup raises (the TypeAssert of `DEBUG(CHK_SECURE, assert(t->blocks[idx]))`)
    @test_throws TypeError LK.lookupXrId(st, UInt32(64))
end

@testset "qlfLoadError_ctx (pl-qlf.c:426): fatalError '<file>: QLF format error at index = N (f:l)'; false is never returned" begin
    ld = fatal_engine()
    st = LK.wic_state{_R}()
    st.wicFile = "foo.qlf"
    s = LK.Sopen_string(Vector{UInt8}(codeunits("abcdef")), 6, "r")
    s.position = s.posbuf                                          # a stream that keeps its position: Stell is byteno
    s.posbuf.byteno = 7
    st.wicFd = s
    @test fatal_text(() -> LK.qlfLoadError_ctx(ld, st, "pl-qlf.c", 1234), ld) ==
        "foo.qlf: QLF format error at index = 7 (pl-qlf.c:1234)"
    s = LK.Sopen_string(Vector{UInt8}(codeunits("abcdef")), 6, "r")    # (the end of the process closed the files)
    s.position = s.posbuf
    st.wicFd = s
    ld = fatal_engine()
    s.posbuf.byteno = 0
    st.wicFile = "bar.qlf"
    @test fatal_text(() -> LK.qlfLoadError_ctx(ld, st, "x.c", 9), ld) ==
        "bar.qlf: QLF format error at index = 0 (x.c:9)"
end

@testset "closePredicateWic (pl-qlf.c:3114): 'X' to the state file and the predicate forgotten; nothing without a predicate" begin
    gd, _ = _qa_db(_R)
    def = LK.lookupProcedure(_qa_atom(_R, "qa_cp"), 0, LK.MODULE_user(gd)).definition
    st = LK.wic_state{_R}()
    r, bytes = _qa_written(w -> (st.wicFd=w; st.currentPred=def; LK.closePredicateWic(st)))
    @test r === nothing
    @test bytes == UInt8[UInt8('X')]
    @test st.currentPred === nothing
    # no current predicate: no byte
    r, bytes = _qa_written(w -> (st.wicFd=w; LK.closePredicateWic(st)))
    @test r === nothing && isempty(bytes)
    # closing twice writes one X
    @test _qa_bytes(
        w -> (
            st.wicFd=w;
            st.currentPred=def;
            LK.closePredicateWic(st);
            LK.closePredicateWic(st)
        )
    ) == UInt8[0x58]
end

@testset "initXR / destroyXR (pl-qlf.c:2423): the writer's table of 256 buckets, ids from 0; destroyed with the identifier map" begin
    gd, ld = _qa_db(_R)
    def = LK.lookupProcedure(_qa_atom(_R, "qa_xr"), 0, LK.MODULE_user(gd)).definition
    sf = _qa_file(_R, gd, "/qa/xr", true, false)
    st = LK.wic_state{_R}()
    st.currentPred = def
    st.currentSource = sf
    st.savedXRTableId = 9
    @test LK.initXR(st) === nothing
    @test st.currentPred === nothing && st.currentSource === nothing
    @test st.savedXRTableId == 0
    @test st.savedXRTable isa LK.Table{Nothing, Nothing}
    @test (@atomic st.savedXRTable.size) == 0
    # an entry, and an identifier map with the free hook of the state
    LK.addHTable(st.savedXRTable, UInt64(5), UInt64(6))
    st.idMap = LK.newHTable(16, nothing, LK.freeMapping)
    LK.addHTable(st.idMap, UInt64(7), UInt64(8))
    @test LK.destroyXR(ld, st) === nothing
    @test st.savedXRTable === nothing
    @test st.idMap === nothing
    # without an identifier map: destroyed alike, idMap stays NULL
    LK.initXR(st)
    @test st.idMap === nothing
    LK.destroyXR(ld, st)
    @test st.savedXRTable === nothing && st.idMap === nothing
    # a new table after a destroy
    LK.initXR(st)
    @test st.savedXRTable isa LK.Table && (@atomic st.savedXRTable.size) == 0
end

@testset "initSourceMarks (pl-qlf.c:3276): marks on, none recorded yet" begin
    st = LK.wic_state{_R}()
    @test !st.has_source_marks
    m = LK.source_mark(3, nothing)
    st.source_mark_head = m
    st.source_mark_tail = m
    @test LK.initSourceMarks(st) === nothing
    @test st.has_source_marks === true
    @test st.source_mark_head === nothing && st.source_mark_tail === nothing
end

@testset "init_rlabels / exit_rlabels / push_rlabel (pl-qlf.c:1335-1359): the buffer in DESCENDING order of ids, the new one after equal ids" begin
    st = LK.vm_rlabel_state()
    @test st.soi == 0 && isempty(st.buf)
    st.soi = 77
    LK.push_rlabel(st, UInt32(3), 30)
    LK.push_rlabel(st, UInt32(1), 10)
    LK.push_rlabel(st, UInt32(2), 20)
    @test [l.id for l in st.buf] == UInt32[3, 2, 1]                # insertion keeps `id > prev[-1].id` false before it
    @test [l.offset for l in st.buf] == [30, 20, 10]
    @test all(l -> l.soi == 77, st.buf)                            # the state's soi at the time of the push
    st.soi = 88
    LK.push_rlabel(st, UInt32(5), 50)                              # the largest: to the front
    @test [l.id for l in st.buf] == UInt32[5, 3, 2, 1]
    @test st.buf[1].soi == 88 && st.buf[2].soi == 77
    LK.push_rlabel(st, UInt32(0), 5)                               # the smallest: to the end
    @test [l.id for l in st.buf] == UInt32[5, 3, 2, 1, 0]
    # equal ids: the later push is nearer the top of the buffer (after the earlier one)
    st2 = LK.vm_rlabel_state()
    LK.push_rlabel(st2, UInt32(2), 10)
    LK.push_rlabel(st2, UInt32(2), 20)
    LK.push_rlabel(st2, UInt32(2), 30)
    @test [l.offset for l in st2.buf] == [10, 20, 30]
    LK.push_rlabel(st2, UInt32(3), 99)
    LK.push_rlabel(st2, UInt32(1), 98)
    @test [(l.id, l.offset) for l in st2.buf] ==
        [(3, 99), (2, 10), (2, 20), (2, 30), (1, 98)]
    @test LK.push_rlabel(st2, UInt32(4), 1) === nothing

    # init_rlabels and exit_rlabels empty the buffer
    @test LK.init_rlabels(st) === nothing
    @test isempty(st.buf)
    LK.push_rlabel(st, UInt32(1), 1)
    @test length(st.buf) == 1
    @test LK.exit_rlabels(st) === nothing
    @test isempty(st.buf)
    LK.push_rlabel(st, UInt32(1), 1)
    LK.push_rlabel(st, UInt32(2), 2)
    LK.init_rlabels(st)
    @test isempty(st.buf)
end

@testset "init_wlabels / exit_wlabels (pl-qlf.c:2762-2774): no labels, the current at NULL, ids from 0; exit asserts the buffer empty" begin
    st = LK.vm_wlabel_state()
    @test isempty(st.buf) && st.current.address == 0 && st.next_id == 0
    push!(st.buf, LK.vm_wlabel(5, UInt32(1)))
    st.current.address = 9
    st.next_id = 7
    @test LK.init_wlabels(st) === nothing
    @test isempty(st.buf)
    @test st.current.address == 0
    @test st.next_id == 0
    # exit: the labels all resolved: fine, and returns
    @test LK.exit_wlabels(st) === nothing
    @test isempty(st.buf)
    # exit with a label unresolved: assert(entriesBuffer(...) == 0) fails
    push!(st.buf, LK.vm_wlabel(5, UInt32(1)))
    @test_throws AssertionError LK.exit_wlabels(st)
    @test length(st.buf) == 1                                      # the assert is before the discard
end

# ===================================================================================================================
# get_id and runInitialization (pl-qlf.c:1746-1765, 4388-4413)
# ===================================================================================================================

"A term reference holding the atom `name`."
function _qa_tref(ld::LK.PL_local_data{T}, name::String) where {T}
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, _qa_atom(T, name))
    return t
end

"A term reference holding `name(args...)` built from the term references `args`."
function _qa_cons(ld::LK.PL_local_data{T}, name::String, args::LK.term_t...) where {T}
    h = LK.PL_new_term_ref(ld)
    fd = LK.lookupFunctorDef(
        ld.functors, LK._atom_word!(ld, _qa_atom(T, name)), length(args)
    )
    LK.PL_cons_functor(ld, h, fd, args...)
    return h
end

@testset "get_id (pl-qlf.c:4388): an atom is its own id; a compound its functor; an M:Goal an existing procedure's functor :/2; else a type error" begin
    db = _RDB_unbooted()
    gd, ld = db.gd, db.ld
    # an atom
    got = LK.get_id(gd, ld, _qa_tref(ld, "foo"))
    @test got !== nothing && !(got isa Tuple) &&
        sym_key(got) == sym_key(_qa_atom(_R, "foo"))
    # a compound f(a): the functor (name, arity)
    got = LK.get_id(gd, ld, _qa_cons(ld, "f", _qa_tref(ld, "a")))
    @test got isa Tuple && sym_key(got[1]) == sym_key(_qa_atom(_R, "f")) && got[2] == 1
    got = LK.get_id(gd, ld, _qa_cons(ld, "g", _qa_tref(ld, "a"), _qa_tref(ld, "b")))
    @test got isa Tuple && sym_key(got[1]) == sym_key(_qa_atom(_R, "g")) && got[2] == 2
    # an unbound variable: type_error(identifier, _), the answer false (nothing)
    v = LK.PL_new_term_ref(ld)
    @test LK.get_id(gd, ld, v) === nothing
    @test LK.PL_exception(ld, 0) != 0
    # user:qa_p(a) with qa_p/1 defined: the existing procedure is found, the id is the functor :/2 (`*id = f` after the inner `if`)
    _radd!(db, _rf("qa_p", _rs("a")))
    t = _qa_cons(ld, ":", _qa_tref(ld, "user"), _qa_cons(ld, "qa_p", _qa_tref(ld, "a")))
    got = LK.get_id(gd, ld, t)
    @test got isa Tuple && sym_key(got[1]) == sym_key(_qa_atom(_R, ":")) && got[2] == 2
    # user:qa_nope(a): no such procedure: GP_EXISTENCE_ERROR, the answer false (nothing)
    t = _qa_cons(ld, ":", _qa_tref(ld, "user"), _qa_cons(ld, "qa_nope", _qa_tref(ld, "a")))
    @test LK.get_id(gd, ld, t) === nothing
end

@testset "runInitialization (pl-qlf.c:1746): system:'\$run_initialization'(File, []) for the file; NULL: false" begin
    gd, ld = _qa_db(_R)
    sys = LK.MODULE_system(gd)
    pr = LK.lookupProcedure(_qa_atom(_R, "\$run_initialization"), 2, sys)
    head = _rf("\$run_initialization", _rs("/qa/a.pl"), _rnil())
    cl = LK.compileClause(gd, ld, head, nothing, pr, sys)
    LK.assertDefinition!(gd, pr.definition, cl, LK.CL_END)
    a = _qa_file(_R, gd, "/qa/a.pl", true, false)
    b = _qa_file(_R, gd, "/qa/b.pl", true, false)
    # the one fact matches the file name and the empty option list: the call succeeds
    @test LK.runInitialization(gd, ld, a) === true
    # another file: no clause matches, the call fails
    @test LK.runInitialization(gd, ld, b) === false
    # no source file: false, and nothing is called
    @test LK.runInitialization(gd, ld, nothing) === false
    # the call can be repeated (the foreign frame is discarded)
    @test LK.runInitialization(gd, ld, a) === true
end
