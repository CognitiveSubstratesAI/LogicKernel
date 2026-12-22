# ORIGINAL: ALLOCGAP2's rows — pl-alloc.c `outOfCore`, `allocHeap`, `allocHeapOrHalt`, `freeHeap`, `tmp_malloc_size`, `tmp_malloc`, `tmp_realloc`,
# `tmp_free` (written in src/pl-alloc.jl), and the evidence rows of the names declared equivalent: `stack_malloc`, `stack_realloc`, `stack_free`
# (their one Prolog-visible effect is `statistics(stack, X)`), `globalBlob` (the string term it builds), `malloc_property/1` and `set_malloc/1`
# (registered only when tcmalloc's weak symbols exist: swipl 10.1.20, built on ptmalloc, raises `existence_error(procedure, ...)`).
# test/core_lang/test_allocgap2.jl — on every term type:
#   * DIFFERENTIAL against swipl at the pin (rows ag1-ag8, probe evidence/ALLOCGAP2/probe_rows.pl and .out): `statistics(stack, X)` is positive, an
#     integer, at least local+global+trail, and grows with the global stack; `malloc_property/1`, `set_malloc/1` and `garbage_collect_heap/0` are
#     unknown procedures; a string term reads back (length, concatenation, sub_string). Both sides non-empty, one normaliser (`_rlines`).
#   * WHITE-BOX, no swipl: `outOfCore` raises the kernel's fatal-error text; `allocHeap`/`allocHeapOrHalt`/`freeHeap` over the C heap; `tmp_*`: the
#     malloc/mmap split at 32 KiB (header byte), sizes `tmp_malloc_size` = round(req + 16) - 16 for mapped blocks and `req` for malloc blocks,
#     `tmp_realloc` in every branch of pl-alloc.c:1388-1447 (small->small, small->mapped, mapped grow, shrink in place, same size, mapped->small
#     request keeps the mapped block, failure leaves the old block intact), `tmp_free` of both kinds, `C_NULL` everywhere.
# Mutation-tested by tools/mutants/ALLOCGAP2.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

# ── the Prolog-visible rows ─────────────────────────────────────────────────────────────────────
_ag2_ite(c::_R, t::_R, e::_R) = _rf(";", _rf("->", c, t), e)
_ag2_stat(key::String, v::_R) = _rf("statistics", _rs(key), v)
_ag2_row(n::Int, body::_R) = (_rf("ag$n", _rv(1)), body)

const _AG2_CLAUSES = Tuple{_R, Union{Nothing, _R}}[
    # agb(N, A, L): L is A with N, N-1 .. 1 pushed on it (a deterministic loop: the list lives on the global stack)
    (
        _rf("agb", _rv(1), _rv(2), _rv(3)),
        _ag2_ite(
            _rf("=:=", _rv(1), _rg(0)), _rf("=", _rv(3), _rv(2)),
            _rconj(_rf("is", _rv(4), _rf("-", _rv(1), _rg(1))),
                _rf("agb", _rv(4), _rcons(_rv(1), _rv(2)), _rv(3)))
        )
    ),
    _ag2_row(
        1,
        _rconj(_ag2_stat("stack", _rv(2)),
            _ag2_ite(_rf(">", _rv(2), _rg(0)), _rf("=", _rv(1), _rs("positive")),
                _rf("=", _rv(1), _rs("bad"))))
    ),
    _ag2_row(
        2,
        _rconj(_ag2_stat("stack", _rv(2)), _ag2_stat("local", _rv(3)),
            _ag2_stat("global", _rv(4)), _ag2_stat("trail", _rv(5)),
            _rf("is", _rv(6), _rf("+", _rf("+", _rv(3), _rv(4)), _rv(5))),
            _ag2_ite(_rf(">=", _rv(2), _rv(6)), _rf("=", _rv(1), _rs("ge")),
                _rf("=", _rv(1), _rs("lt"))))
    ),
    _ag2_row(
        3,
        _rconj(_ag2_stat("stack", _rv(2)), _ag2_stat("global", _rv(3)),
            _rf("agb", _rg(100000), _rnil(), _rv(4)), _rf("length", _rv(4), _rv(5)),
            _ag2_stat("stack", _rv(6)), _ag2_stat("global", _rv(7)),
            _ag2_ite(
                _rconj(_rf(">", _rv(6), _rv(2)), _rf(">", _rv(7), _rv(3)),
                    _rf("=:=", _rv(5), _rg(100000))), _rf("=", _rv(1), _rs("grew")),
                _rf("=", _rv(1), _rs("flat"))))
    ),
    _ag2_row(
        4,
        _rconj(_ag2_stat("stack", _rv(2)),
            _ag2_ite(_rf("integer", _rv(2)), _rf("=", _rv(1), _rs("int")),
                _rf("=", _rv(1), _rs("notint"))))
    ),
    _ag2_row(
        5,
        _rconj(
            _rf("catch", _rf("malloc_property", _rv(2)), _rf("error", _rv(3), _rv(4)),
                _rs("true")), _rf("=", _rv(1), _rv(3)))
    ),
    _ag2_row(
        6,
        _rconj(
            _rf("catch", _rf("set_malloc", _rf("foo", _rg(1))),
                _rf("error", _rv(3), _rv(4)), _rs("true")), _rf("=", _rv(1), _rv(3)))
    ),
    _ag2_row(
        7,
        _rconj(
            _rf("catch", _rs("garbage_collect_heap"), _rf("error", _rv(3), _rv(4)),
                _rs("true")), _rf("=", _rv(1), _rv(3)))
    ),
    _ag2_row(
        8,
        _rconj(_rf("atom_string", _rs("abcdefghij"), _rv(2)),
            _rf("string_length", _rv(2), _rv(3)),
            _rf("string_concat", _rv(2), _rg("xy"), _rv(4)),
            _rf("string_length", _rv(4), _rv(5)),
            _rf("sub_string", _rv(2), _rg(2), _rg(3), _rv(7), _rv(6)),
            _rf("=", _rv(1), _rf("r", _rv(3), _rv(5), _rv(6))))
    )
]
const _AG2_GOALS = _R[_rf("ag$n", _rv(1)) for n in 1:8]
# swipl 10.1.20 at the pin: evidence/ALLOCGAP2/probe_rows.out, probed twice, identical
const _AG2_EXPECT = String[
    "ag1(positive) det", "end", "ag2(ge) det", "end", "ag3(grew) det", "end",
    "ag4(int) det", "end",
    "ag5(existence_error(procedure,/(malloc_property,1))) det", "end",
    "ag6(existence_error(procedure,/(set_malloc,1))) det", "end",
    "ag7(existence_error(procedure,/(garbage_collect_heap,0))) det", "end",
    "ag8(r(10,12,\"cde\")) det", "end"
]

@testset "ALLOCGAP2: statistics(stack), the tcmalloc predicates and a string term answer as swipl's" begin
    kl = _rlines(_rdb(_AG2_CLAUSES), _AG2_GOALS)
    @test length(kl) == length(_AG2_EXPECT) == 16
    @test kl == _AG2_EXPECT
    if !_R_SWIPL
        @info "ALLOCGAP2 DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the pinned table was checked). It runs in tools/run_tests.sh and CI."
    else
        sl = _rswipl(_AG2_CLAUSES, _AG2_GOALS)
        @test !isempty(sl)
        @test sl == kl
    end
end

# ── the pointer functions ───────────────────────────────────────────────────────────────────────
"Write the byte pattern `i % 251` over the first `n` bytes of the block `p`."
function _ag2_fill!(p::Ptr{Cvoid}, n::Int)
    q = Ptr{UInt8}(p)
    for i in 1:n
        unsafe_store!(q, UInt8((i - 1) % 251), i)
    end
    return nothing
end
"Do the first `n` bytes of the block `p` hold the pattern `_ag2_fill!` writes?"
function _ag2_holds(p::Ptr{Cvoid}, n::Int)::Bool
    q = Ptr{UInt8}(p)
    for i in 1:n
        unsafe_load(q, i) == UInt8((i - 1) % 251) || return false
    end
    return true
end
"The `mmapped` byte of the header of the `tmp_malloc` block `p` (offset 8 before the data)."
_ag2_mapped(p::Ptr{Cvoid}) = unsafe_load(Ptr{UInt8}(p - 16 + 8))
const _AG2_PG = Int(ccall(:jl_getpagesize, Clong, ()))
"`x` rounded up to whole pages."
_ag2_up(x::Int) = cld(x, _AG2_PG) * _AG2_PG
const _AG2_HUGE = typemax(Int) ÷ 2

@testset "ALLOCGAP2: outOfCore" begin
    e = try
        LK.outOfCore()
        nothing
    catch err
        err
    end
    @test e isa ErrorException
    @test startswith(e.msg, "[FATAL ERROR: Could not allocate memory: ") &&
        endswith(e.msg, "]")
end

@testset "ALLOCGAP2: allocHeap, allocHeapOrHalt, freeHeap" begin
    for n in (1, 8, 64, 4096)
        p = LK.allocHeap(n)
        @test p != C_NULL
        _ag2_fill!(p, n)
        @test _ag2_holds(p, n)
        @test LK.freeHeap(p, n) === nothing
        q = LK.allocHeapOrHalt(n)
        @test q != C_NULL
        _ag2_fill!(q, n)
        @test _ag2_holds(q, n)
        @test LK.freeHeap(q, n) === nothing
    end
    a = LK.allocHeap(64)
    b = LK.allocHeap(64)
    @test a != b                                    # two live blocks
    _ag2_fill!(a, 64)
    @test _ag2_holds(a, 64)
    LK.freeHeap(a, 64)
    LK.freeHeap(b, 64)
    @test LK.allocHeap(typemax(Int)) == C_NULL        # no memory: NULL, no error
    @test LK.allocHeapOrHalt(0) == C_NULL             # `if ( n )` ... else NULL
    e = try
        LK.allocHeapOrHalt(typemax(Int))
        nothing
    catch err
        err
    end
    @test e isa ErrorException &&
        startswith(e.msg, "[FATAL ERROR: Could not allocate memory: ")
    @test occursin(Libc.strerror(Libc.ENOMEM), e.msg)  # `OsError()`: the errno the failed malloc left
    r = LK.allocHeapOrHalt(32)                        # the heap is usable afterwards
    @test r != C_NULL
    LK.freeHeap(r, 32)
    @test LK.freeHeap(C_NULL, 0) === nothing
end

@testset "ALLOCGAP2: tmp_malloc, tmp_malloc_size, tmp_free" begin
    @test LK.tmp_malloc_size(C_NULL) == 0
    @test LK.tmp_free(C_NULL) === nothing
    p = LK.tmp_malloc(100)                            # under the threshold: malloc
    @test p != C_NULL && _ag2_mapped(p) == 0x00
    @test LK.tmp_malloc_size(p) == 100
    _ag2_fill!(p, 100)
    @test _ag2_holds(p, 100)
    @test LK.tmp_free(p) === nothing
    p = LK.tmp_malloc(32751)                          # 32751 + 16 = 32767 < 32768: the last malloc size
    @test p != C_NULL && _ag2_mapped(p) == 0x00 && LK.tmp_malloc_size(p) == 32751
    LK.tmp_free(p)
    p = LK.tmp_malloc(32752)                          # 32752 + 16 = 32768: the first mapped size
    @test p != C_NULL && _ag2_mapped(p) == 0x01
    @test LK.tmp_malloc_size(p) == _ag2_up(32768) - 16
    LK.tmp_free(p)
    p = LK.tmp_malloc(40000)
    @test p != C_NULL && _ag2_mapped(p) == 0x01
    n = LK.tmp_malloc_size(p)
    @test n == _ag2_up(40016) - 16 && n >= 40000
    _ag2_fill!(p, n)                                  # the whole usable size is writable
    @test _ag2_holds(p, n)
    LK.tmp_free(p)
    a = LK.tmp_malloc(40000)
    b = LK.tmp_malloc(40000)
    @test a != b                                      # two live mapped blocks
    LK.tmp_free(a)
    LK.tmp_free(b)
    @test LK.tmp_malloc(_AG2_HUGE) == C_NULL          # mmap fails: NULL
    r = LK.tmp_malloc(10)                             # still usable
    @test r != C_NULL
    LK.tmp_free(r)
end

@testset "ALLOCGAP2: tmp_realloc" begin
    p = LK.tmp_realloc(C_NULL, 50)                    # no block: tmp_malloc
    @test p != C_NULL && LK.tmp_malloc_size(p) == 50 && _ag2_mapped(p) == 0x00
    _ag2_fill!(p, 50)
    q = LK.tmp_realloc(p, 80)                         # malloc -> malloc, grow
    @test q != C_NULL && LK.tmp_malloc_size(q) == 80 && _ag2_mapped(q) == 0x00
    @test _ag2_holds(q, 50)
    r = LK.tmp_realloc(q, 20)                         # malloc -> malloc, shrink
    @test r != C_NULL && LK.tmp_malloc_size(r) == 20 && _ag2_holds(r, 20)
    LK.tmp_free(r)

    p = LK.tmp_malloc(50)                             # malloc -> mapped
    _ag2_fill!(p, 50)
    q = LK.tmp_realloc(p, 50000)
    @test q != C_NULL && _ag2_mapped(q) == 0x01
    @test LK.tmp_malloc_size(q) == _ag2_up(50016) - 16
    @test _ag2_holds(q, 50)
    LK.tmp_free(q)

    p = LK.tmp_malloc(50)                             # the threshold inside tmp_realloc: 32751 stays malloc, 32752 is mapped
    q = LK.tmp_realloc(p, 32751)
    @test q != C_NULL && _ag2_mapped(q) == 0x00 && LK.tmp_malloc_size(q) == 32751
    p = LK.tmp_realloc(q, 32752)
    @test p != C_NULL && _ag2_mapped(p) == 0x01 &&
        LK.tmp_malloc_size(p) == _ag2_up(32768) - 16
    LK.tmp_free(p)
    p = LK.tmp_malloc(50)                             # a request whose header-inclusive size is whole pages: the header is added once
    q = LK.tmp_realloc(p, 12 * _AG2_PG - 16)
    @test q != C_NULL && _ag2_mapped(q) == 0x01 &&
        LK.tmp_malloc_size(q) == 12 * _AG2_PG - 16
    LK.tmp_free(q)

    p = LK.tmp_malloc(40000)                          # mapped, same rounded size: the same block
    @test LK.tmp_realloc(p, 40000) == p
    @test LK.tmp_realloc(p, 40001) == p              # 40001 + 16 rounds to the same pages
    @test LK.tmp_malloc_size(p) == _ag2_up(40017) - 16
    LK.tmp_free(p)

    p = LK.tmp_malloc(40000)                          # mapped grow: a new block, prefix kept
    n = LK.tmp_malloc_size(p)
    _ag2_fill!(p, n)
    q = LK.tmp_realloc(p, 100000)
    @test q != C_NULL && _ag2_mapped(q) == 0x01 && LK.tmp_malloc_size(q) >= 100000
    @test _ag2_holds(q, n)
    LK.tmp_free(q)

    p = LK.tmp_malloc(100000)                         # mapped shrink: in place, tail unmapped
    _ag2_fill!(p, 100000)
    q = LK.tmp_realloc(p, 40000)
    @test q == p && _ag2_mapped(q) == 0x01
    @test LK.tmp_malloc_size(q) == _ag2_up(40016) - 16
    @test _ag2_holds(q, 40000)
    LK.tmp_free(q)

    p = LK.tmp_malloc(40000)                          # a small request on a mapped block keeps it mapped, one page
    _ag2_fill!(p, 100)
    q = LK.tmp_realloc(p, 100)
    @test q == p && _ag2_mapped(q) == 0x01
    @test LK.tmp_malloc_size(q) == _ag2_up(116) - 16
    @test _ag2_holds(q, 100)
    LK.tmp_free(q)

    p = LK.tmp_malloc(40000)                          # failure: NULL, the old block intact
    _ag2_fill!(p, 1000)
    @test LK.tmp_realloc(p, _AG2_HUGE) == C_NULL
    @test _ag2_holds(p, 1000)
    LK.tmp_free(p)
    p = LK.tmp_malloc(50)
    _ag2_fill!(p, 50)
    @test LK.tmp_realloc(p, _AG2_HUGE) == C_NULL
    @test _ag2_holds(p, 50)
    LK.tmp_free(p)
end
