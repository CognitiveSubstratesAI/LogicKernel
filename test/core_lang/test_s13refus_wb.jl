# ORIGINAL: LK-ONLY — S13REFUS2, two refusals that are gone: the instruction `I_NOP` in the run loop (pl-vmi.c I_NOP) and reserved
# symbols whose name has characters above 127 (pl-ressymbol.c new_reserved_symbol, textToReservedSymbol).
# allow-new-artifact: S13REFUS2, white-box rows of an instruction only `'$vm_assert'/3` can place and of names only the C API can make
# The answers of the `I_NOP` rows are swipl 10.1.20's for the same instruction lists; swipl has no predicate that makes a reserved
# symbol, so the expected values of those rows are written from the C at 18168e629eab.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _RF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_rf_sym(name::Symbol) = LK.mk_sym(_RF, name)
_rf_c(name::Symbol, args::_RF...) = LK.mk_expr(_RF, _RF[_rf_sym(name), args...])

function _rf_list(items::_RF...)
    t = LK.mk_nil(_RF)
    for x in reverse(items)
        t = LK.mk_expr(_RF, _RF[_rf_sym(Symbol("[|]")), x, t])
    end
    return t
end

# a database and an engine with an open foreign frame
function _rf_db()
    gd = LK.PL_global_data{_RF}()
    ld = LK.PL_local_data{_RF}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

# `'$vm_assert'(Name/1, Body, _)`; the error `PL_get_clref` leaves pending for an indicator is dropped (as in swipl, see
# test_comp4_vmassert_swipl.jl c02)
function _rf_assert(gd, ld, name::Symbol, body::_RF)
    t0 = LK.PL_new_term_refs(ld, 3)
    LK.putSlotValue!(ld, t0 + 1, _rf_c(Symbol("/"), _rf_sym(name), lk_gnd(_RF, 1)))
    LK.putSlotValue!(ld, t0 + 2, body)
    ctx = LK.foreign_context{_RF}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    rc = LK.pl_vm_assert3_va(ld, t0, 3, ctx)
    LK.PL_clear_exception(ld)
    return rc
end

# the texts of the answers of `name(X)`; `arg`: the call `name(arg)` instead of an unbound argument
function _rf_answers(gd, ld, name::Symbol, arg::Union{Nothing, Symbol}=nothing)
    proc = LK.lookupProcedure(_rf_sym(name), 1, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_ref(ld)
    arg === nothing || LK.putSlotValue!(ld, a + 1, _rf_sym(arg))
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, proc, a)
    out = String[]
    while length(out) < 10 && LK.PL_next_solution(gd, ld, qid) != 0
        push!(out, String(LK.sym_text(lk_answer(ld, a))))
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

@testset "S13REFUS n01: I_NOP goes to the next instruction (swipl 10.1.20: [a,b], no, [b])" begin
    gd, ld = _rf_db()
    nop, enter, exit_ = _rf_sym(:i_nop), _rf_sym(:i_enter), _rf_sym(:i_exit)
    # before the head, between the head and the body, in the body
    b1 = _rf_list(nop, _rf_c(:h_atom, _rf_sym(:a)), enter, nop, nop, exit_)
    b2 = _rf_list(_rf_c(:h_atom, _rf_sym(:b)), nop, enter, _rf_sym(:i_true), nop, exit_)
    @test _rf_assert(gd, ld, :rf_nop, b1) == LK.FTRUE
    @test _rf_assert(gd, ld, :rf_nop, b2) == LK.FTRUE
    @test _rf_answers(gd, ld, :rf_nop) == ["a", "b"]
    @test _rf_answers(gd, ld, :rf_nop, :a) == ["a"]
    @test _rf_answers(gd, ld, :rf_nop, :b) == ["b"]
    @test isempty(_rf_answers(gd, ld, :rf_nop, :c))
    fact = _rf_list(nop, _rf_c(:h_atom, _rf_sym(:b)), _rf_sym(:i_exitfact))
    @test _rf_assert(gd, ld, :rf_np, fact) == LK.FTRUE
    @test _rf_answers(gd, ld, :rf_np) == ["b"]
end

# what `writeReservedSymbol` answers and writes
function _rf_write(t::_RF, flags::Int)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    ok = LK.writeReservedSymbol(s, t, flags)
    LK.Sclose(s)
    b = bufp[]
    return ok, (b === nothing || sizep[] == 0) ? "" : String(b[1:sizep[]])
end

@testset "S13REFUS r01: a reserved symbol's name is one byte a character (pl-ressymbol.c new_reserved_symbol)" begin
    gd, ld = _rf_db()
    word(t) = LK._atom_word!(ld.atoms, ld.atom_symbols, t)
    acute = LK.mk_reserved_symbol(_RF, Symbol("r\ue9"))
    w = word(acute)
    a = LK.atomValue(ld.atoms, w)
    @test a.type === LK.reserved_symbol
    @test a.length == 2 && a.name[1:2] == UInt8[0x72, 0xe9]
    @test w == LK.new_reserved_symbol(ld.atoms, 2, UInt8[0x72, 0xe9])
    # the symbol made first by its bytes, then read back as a term: the same symbol, the same atom
    for code in (0x00, 0x7f, 0x80, 0xc3, 0xff)
        t = LK.PL_new_blob(ld, UInt8[0x71, code], 2, LK.reserved_symbol)
        @test LK.is_reserved_symbol(t) && collect(LK.sym_text(t)) == ['q', Char(code)]
        @test word(t) == LK.new_reserved_symbol(ld.atoms, 2, UInt8[0x71, code])
    end
    # two names, two atoms: the UTF-8 bytes of the first are the ISO Latin-1 bytes of the second
    two = LK.mk_reserved_symbol(_RF, Symbol("r\uc3\ua9"))
    @test word(two) != w
    @test LK.atomValue(ld.atoms, word(two)).name[1:3] == UInt8[0x72, 0xc3, 0xa9]
end

@testset "S13REFUS r02: no reserved symbol has a character above 255 (textToReservedSymbol answers 0)" begin
    gd, ld = _rf_db()
    wide = LK.mk_reserved_symbol(_RF, Symbol("\u3b1"))
    text = LK.PL_chars_t(Vector{UInt8}("\u3b1"), 1, LK.ENC_UTF8, false)
    @test LK.textToReservedSymbol(ld.atoms, text) == 0
    @test_throws LK.AtomNotRepresentableError LK._atom_word!(
        ld.atoms, ld.atom_symbols, wide
    )
    @test_throws LK.AtomNotRepresentableError _rf_write(wide, 0)
    # the symbol of its UTF-8 bytes is another one
    bytes = LK.PL_new_blob(ld, UInt8[0xce, 0xb1], 2, LK.reserved_symbol)
    @test !lk_eq(bytes, wide) && LK.sym_text(bytes) == "\uce\ub1"
end

@testset "S13REFUS r03: writeReservedSymbol reads the atom's bytes as signed characters (pl-write.c)" begin
    @test _rf_write(LK.mk_reserved_symbol(_RF, :rfs), 0) == (true, "rfs")
    @test _rf_write(LK.mk_reserved_symbol(_RF, :rfs), LK.PL_WRT_QUOTED) == (true, "C'rfs'")
    # `char` is signed: 0xe9 is -23, one escape for the one byte
    acute = LK.mk_reserved_symbol(_RF, Symbol("\ue9"))
    @test _rf_write(acute, LK.PL_WRT_QUOTED | LK.PL_WRT_CHARESCAPES) ==
        (true, "C'\\xFFFFFFE9\\'")
end

@testset "S13REFUS r04: the hash of a reserved symbol is its atom's hash_value" begin
    gd, ld = _rf_db()
    for s in ("rfh", "r\ue9", "\uff\uc3\u00a9ab")
        t = LK.mk_reserved_symbol(_RF, Symbol(s))
        w = LK._atom_word!(ld.atoms, ld.atom_symbols, t)
        @test LK._atom_hash(t) == LK.atomValue(ld.atoms, w).hash_value
    end
end
