# ORIGINAL: S13EDIT1 — the context table, el_wrapped, el_unwrap, el_source and el_bind of packages/libedit (libedit4pl.c).
# White box: the predicates are not registered (el_wrap is a later piece), so they are called with term references on a context
# made here over /dev/null and the system libedit. Expected values are read from the C at e61e7798bb28.
# TERM TYPES PER CHUNK: ALL — packages/libedit/libedit4pl.jl, included by src/LogicKernel.jl
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _ED = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _ed_engine()
    gd = LK.setupProlog(_ED)
    ld = LK.PL_local_data{_ED}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"`n` consecutive term references, each made from its Prolog text (`nothing`: left a variable)."
function _ed_terms(ld, texts::Union{Nothing, String}...)
    t = LK.PL_new_term_refs(ld, length(texts))
    for (i, s) in enumerate(texts)
        s === nothing && continue
        b = Vector{UInt8}(s)
        @assert LK.PL_put_term_from_chars(
            ld, t + i - 1, LK.CVT_EXCEPTION | LK.REP_UTF8, length(b), b)
    end
    return t
end

"A context as `el_wrap` leaves it for `el_source`, `el_bind` and `el_unwrap`, on file number `fd`."
function _ed_wrap(gd, fd::Int)
    ctx = LK.alloc_context(gd, fd)
    f = [@ccall(fopen("/dev/null"::Cstring, "r+"::Cstring)::Ptr{Cvoid}) for _ in 1:3]
    ctx.el = @ccall LK.libedit.el_init(
        "s13edit1"::Cstring, f[1]::Ptr{Cvoid}, f[2]::Ptr{Cvoid}, f[3]::Ptr{Cvoid}
    )::Ptr{Cvoid}
    ctx.history = @ccall LK.libedit.history_init()::Ptr{Cvoid}
    return ctx
end

_ed_call(f, ld, t) =
    f(ld, t, 2, LK.foreign_context{_ED}(LK.FRG_FIRST_CALL, UInt(0), nothing))

@testset "get_key (libedit4pl.c)" begin
    key(s) = LK.get_key(Vector{UInt8}(s))
    @test key("a") == 97
    @test key("\\a") == 7
    @test key("\\e") == 27
    @test key("\\n") == 10
    @test key("\\t") == 13                  # the C maps \t to '\r'
    @test key("\\101") == 65
    @test key("\\18x") === nothing
    @test key("\\q") === nothing
    @test key("^A") == 1
    @test key("^x") == 56                   # the C tests s[2], not s[1], against 'Z'
    @test key("") === nothing
end

@testset "context table (libedit4pl.c get_context*, alloc_context)" begin
    gd, ld = _ed_engine()
    @test LK.get_context(gd, 7) === nothing
    a = LK.alloc_context(gd, 7)
    b = LK.alloc_context(gd, 8)
    @test a.magic == 1329760607
    @test a.at_bol
    @test a.line_tail_ok
    @test LK.get_context(gd, 7) === a
    @test LK.get_context(gd, 8) === b
    @test gd.el_clist[1] === b              # newest first
    @test LK.get_std_context(gd) === nothing
    a.is_stdin = true
    @test LK.get_std_context(gd) === a
end

@testset "no context: domain_error(libedit_input, _)" begin
    gd, ld = _ed_engine()
    t = _ed_terms(ld, "987654", "[]")
    @test LK.get_el_context(ld, t) === nothing
    @test ld.exception_term != 0
end

@testset "el_bind, el_source, el_unwrap" begin
    gd, ld = _ed_engine()
    ctx = _ed_wrap(gd, 4711)
    cmd = LK.command{_ED}(
        nothing, lk_sym(_ED, :mycmd), LK.PL_record(ld, _ed_terms(ld, "true")),
        LK.MODULE_user(gd))
    ctx.commands = cmd

    @test _ed_call(LK.pl_el_bind2_va, ld, _ed_terms(ld, "4711", "[]")) == LK.FTRUE
    @test ctx.bindings === nothing
    @test _ed_call(LK.pl_el_bind2_va, ld, _ed_terms(ld, "4711", "['^X', mycmd]")) ==
        LK.FTRUE
    @test ctx.bindings.ch == 24
    @test ctx.bindings.command === cmd
    @test ctx.bindings.next === nothing
    # the same key again replaces, it does not stack
    @test _ed_call(LK.pl_el_bind2_va, ld, _ed_terms(ld, "4711", "['^X', mycmd]")) ==
        LK.FTRUE
    @test ctx.bindings.next === nothing
    # a longer sequence is bound under its last byte; ESC is stripped
    @test _ed_call(LK.pl_el_bind2_va, ld, _ed_terms(ld, "4711", "['^[[200~', mycmd]")) ==
        LK.FTRUE
    @test ctx.bindings.ch == Int('~')
    # ESC before a control key: stripped, so ^X, bound already, gets the command again and no binding is added
    @test _ed_call(LK.pl_el_bind2_va, ld, _ed_terms(ld, "4711", "['^[^X', mycmd]")) ==
        LK.FTRUE
    @test ctx.bindings.ch == Int('~')
    @test ctx.bindings.next.ch == 24
    @test ctx.bindings.next.next === nothing
    @test _ed_call(LK.pl_el_bind2_va, ld, _ed_terms(ld, "4711", "['^[[200~', mycmd]")) ==
        LK.FTRUE
    # a command libedit4pl does not know adds no binding
    @test _ed_call(
        LK.pl_el_bind2_va, ld, _ed_terms(ld, "4711", "['^A', 'ed-move-to-beg']")
    ) ==
        LK.FTRUE
    @test ctx.bindings.ch == Int('~')

    @test _ed_call(LK.pl_source2_va, ld, _ed_terms(ld, "4711", nothing)) == LK.FTRUE
    @test ld.exception_term == 0
    @test _ed_call(LK.pl_unwrap1_va, ld, _ed_terms(ld, "4711")) == LK.FTRUE
    @test isempty(gd.el_clist)
    @test ctx.magic == 0xbfbfbfbf
end

@testset "el_bind: nine arguments are a representation error" begin
    gd, ld = _ed_engine()
    ctx = _ed_wrap(gd, 4712)
    t = _ed_terms(ld, "4712", "[a, b, c, d, e, f, g, h, i]")
    @test _ed_call(LK.pl_el_bind2_va, ld, t) == LK.FFALSE
    @test ld.exception_term != 0
end
