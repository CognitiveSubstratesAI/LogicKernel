# ORIGINAL: white-box rows for mutants of S13PCRE_A, S13PCRE_B and S13PCRE_C (tools/mutants): no swipl-devel counterpart.
# test/core_lang/test_s13mut16.jl: the regex functions of packages/pcre/pcre4pl.jl called directly, over an unbooted database (`setupProlog`).
# Expected values: packages/pcre/pcre4pl.c at 8d3afb7f9ca0 with its line (the installed swipl has no library(pcre)), or the PCRE2 library itself.
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

"A fresh engine without a boot, with the foreign frame open."
function _m16_engine()
    db = _RDB_unbooted()
    LK.PL_open_foreign_frame(db.ld)
    return db.ld
end

"The term `t` in a new term reference."
function _m16_ref(ld, t::_R)::Int
    r = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, r + 1, t, LK.PutVarMap())
    return r
end

"The first two arguments (a name and a name) of the pending error's formal term, or nothing; the error is cleared."
function _m16_error(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    formal = child(lk_answer(ld, ex), 2)
    LK.PL_clear_exception(ld)
    return (string(lk_name(child(formal, 1))), string(lk_name(child(formal, 2))))
end

"""
An option list that cannot be read without a trace: its one option is an atom with the character 0, which a Julia symbol cannot hold, so reading
the option's name raises `AtomNotRepresentableError`. A function that has failed before it reads its options never meets it.
"""
function _m16_unreadable_options(ld)::Int
    options = _m16_ref(ld, _rlist(_rs("x")))
    _, w, _ = LK._deref_loc(ld, -(options + 1))
    ld.gstack[LK.valPtr(w) + 1] = LK.lookupAtom(ld.atoms, UInt8[0x61, 0x00, 0x62])
    return options
end

"The answer of `f()`, or the name of the Julia error it raises."
function _m16_answer(f)
    try
        return f()
    catch e
        return nameof(typeof(e))
    end
end

@testset "the option list of _m16_unreadable_options is what it says (control)" begin
    ld = _m16_engine()
    options = _m16_unreadable_options(ld)
    @test _m16_answer(() -> LK.re_get_options(ld, options, LK.re_init_data())) ===
        :AtomNotRepresentableError
end

# pcre4pl.c:783, `if ( !get_arg_1_if_any(..) ) return false;`: the options after the bad one are not read. The answer is false either way
# (PL_get_nil_ex fails while an error is pending), the flags of the regex tell.
@testset "re_get_options reads no option after a bad one (PCRE1-135)" begin
    ld = _m16_engine()
    re = LK.re_init_data()
    before = re.compile_options_flags.flags
    options = _m16_ref(ld, _rlist(_rg(1), _rf("caseless", _rs("true"))))
    @test !LK.re_get_options(ld, options, re)
    @test re.compile_options_flags.seen == 0
    @test re.compile_options_flags.flags == before
    @test _m16_error(ld) == ("type_error", "option")
end

"A stream that gives the byte `first` and then a read error."
mutable struct _M16Cut <: LK.AbstractSfilter
    first::UInt8
    reads::Int
end
function LK.Sfilter_read(f::_M16Cut, mem::Vector{UInt8}, from::Int, ::Int)::Int
    f.reads += 1
    f.reads == 1 || return -1
    mem[from] = f.first
    return 1
end

# pcre4pl.c:303-307, `PL_qlf_get_uint32(..seen) && PL_qlf_get_uint32(..flags)`: the answer of the second read is the function's.
@testset "re_load_options_flag fails when its second read fails (PCRE1-161)" begin
    s = LK.Snew(_M16Cut(0x83, 0), LK.SIO_INPUT | LK.SIO_FBUF, LK.Sfilterfunctions)
    of = LK.re_options_flags(UInt32(0), UInt32(0))
    @test !LK.re_load_options_flag(s, of)
    @test of.seen == 3                                      # the first read was good
    @test LK.Sferror(s) != 0
end

# pcre4pl.c:492, `*re = *re_ptr`: the copy is the whole struct. The number stands for the blob's address (DIVERGES 10 of pcre4pl.jl).
@testset "re_copy_for_match keeps the number of the regex (PCRE1-674)" begin
    re = LK.re_init_data("a")
    re.serial = 7
    @test LK.re_copy_for_match(re).serial == 7
end

# pcre4pl.c:1705-1708 and 1780-1783: the subject is read first, and its failure is the end; the options are not looked at. The answer is
# false either way for options that can be read (PL_get_nil_ex fails while an error is pending).
@testset "a failed subject read ends the match before the options are read (PCRE1-677, PCRE1-727)" begin
    ld = _m16_engine()
    re = LK.re_init_data("x*")
    subject = _m16_ref(ld, _rf("f", _rs("x")))
    options = _m16_unreadable_options(ld)
    result = LK.PL_new_term_ref(ld)
    @test _m16_answer(() -> LK.re_matchsub_(ld, re, subject, result, options)) ===
        LK.FFALSE
    @test _m16_error(ld) == ("type_error", "string")
    closure = _m16_ref(ld, _rs("s13m16_folder"))
    v0 = _m16_ref(ld, _rg(0))
    v = LK.PL_new_term_ref(ld)
    @test _m16_answer(() -> LK.re_foldl_(ld, re, subject, closure, v0, v, options)) ===
        LK.FFALSE
    @test _m16_error(ld) == ("type_error", "string")
end

# pcre4pl.c:1530-1533: without the stream the predicate returns before it reads the options.
@testset "re_portray_match_options_ without a stream reads no options (PCRE1-722)" begin
    ld = _m16_engine()
    stream = _m16_ref(ld, _rs("s13m16_no_such_stream"))
    options = _m16_unreadable_options(ld)
    @test _m16_answer(() -> LK.re_portray_match_options_(ld, stream, options)) ===
        LK.FFALSE
    @test _m16_error(ld) == ("existence_error", "stream")
end

# ---- a PCRE2 allocator of the test's own: what is freed is noted, and only what it gave out goes back to the C library ----
const _M16_LIVE = Set{Ptr{Cvoid}}()
const _M16_FREED = Ptr{Cvoid}[]
function _m16_malloc(size::Csize_t, ::Ptr{Cvoid})::Ptr{Cvoid}
    p = Libc.malloc(size)
    push!(_M16_LIVE, p)
    return p
end
function _m16_free(p::Ptr{Cvoid}, ::Ptr{Cvoid})::Cvoid
    push!(_M16_FREED, p)
    if p in _M16_LIVE
        delete!(_M16_LIVE, p)
        Libc.free(p)
    end
    return nothing
end

# pcre4pl.c:188, pcre2_code_free(re->re_compiled). The library's function for match data would take the bytes at offset 48 of the code block
# for a pointer to its frames and free that too: in a block compiled from `[ab]` they are a part of the map of possible first bytes, not 0.
@testset "pcre2_code_free frees the code block and nothing else (PCRE1-315)" begin
    gctx = ccall(
        (:pcre2_general_context_create_8, LK.libpcre2_8),
        Ptr{Cvoid},
        (Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}),
        @cfunction(_m16_malloc, Ptr{Cvoid}, (Csize_t, Ptr{Cvoid})),
        @cfunction(_m16_free, Cvoid, (Ptr{Cvoid}, Ptr{Cvoid})),
        C_NULL
    )
    cctx = ccall(
        (:pcre2_compile_context_create_8, LK.libpcre2_8),
        Ptr{Cvoid},
        (Ptr{Cvoid},),
        gctx
    )
    code, _, _ = LK.pcre2_compile(Vector{UInt8}("[ab]"), UInt32(0), cctx)
    @test code != C_NULL && code in _M16_LIVE
    empty!(_M16_FREED)
    LK.pcre2_code_free(code)
    @test _M16_FREED == [code]
    @test _M16_LIVE == Set([gctx, cctx])
    LK.pcre2_compile_context_free(cctx)
    ccall(
        (:pcre2_general_context_free_8, LK.libpcre2_8), Cvoid, (Ptr{Cvoid},), gctx
    )
    @test isempty(_M16_LIVE)
end

# What the list says of PCRE1-320, -321 and -349 (declared equivalent), asked of the library itself.
@testset "PCRE2 writes the error code and offset of every compile, and no message needs 256 bytes" begin
    for (pattern, compiles) in (("a", true), ("(", false))
        errcode, erroff = Ref{Cint}(-7), Ref{Csize_t}(777)
        code = ccall(
            (:pcre2_compile_8, LK.libpcre2_8), Ptr{Cvoid},
            (Ptr{UInt8}, Csize_t, UInt32, Ref{Cint}, Ref{Csize_t}, Ptr{Cvoid}),
            pattern, 1, 0, errcode, erroff, C_NULL
        )
        @test (code != C_NULL) == compiles
        @test (errcode[] == 100) == compiles                # COMPILE_ERROR_BASE: "no error"
        @test erroff[] == (compiles ? 0 : 1)
        LK.pcre2_code_free(code)
    end
    buf = Vector{UInt8}(undef, 256)
    message(code) = ccall(
        (:pcre2_get_error_message_8, LK.libpcre2_8), Cint, (Cint, Ptr{UInt8}, Csize_t),
        code, buf, 256
    )
    lengths = [message(code) for code in -200:400]
    @test count(>(0), lengths) > 100
    @test !(LK.PCRE2_ERROR_NOMEMORY in lengths)             # the answer for a buffer that is too small
end
