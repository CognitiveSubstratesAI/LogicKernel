# ORIGINAL: the atoms a clause's code names (pl-comp.c forAtomsInCodes, forAtomsInClause); upstream has no test file for them (the atom collector's callers use them).
# test/compile/test_foratoms.jl — COMPGAP2. `forAtomsInCodes(func, gd, PC, size)` and `forAtomsInClause(func, gd, clause)` (src/pl-comp.jl, before `skipArgs`) call
# `func(atom_word)` for each atom the code names and stop at the first `false`. TERM-GENERIC: runtests.jl runs it on every implementation.
#   * the expected atoms of the COMPILED clauses are swipl 10.1.20's (pin 18168e629eab): evidence/COMPGAP1/probe_foratoms.pl reads each clause's VM listing through
#     library(vm) clause_vm/2 and applies the C switch to it; probe_foratoms.out holds its answers, copied into `_SWIPL_ROWS` below (r01..r14). What the
#     probe cannot say (swipl's atoms are not the kernel's words, a value SWI has no type for, a clause cut short, early stop) is written here by hand, each row says why;
#   * the kernel's compiled code is checked to carry the instruction the row is about (`_has`), so a compiler change cannot turn a row into a no-op;
#   * hand-built code (rows H1..H7) is the only way to reach an opaque literal (an `H_ATOM` operand with atom index 0), a clause whose code ends in an atom operand, a
#     `size` that cuts the code, and `T_TRY_ATOM`'s else offset as a distinctive value that must not reach `func`.
# KNOWN DIFFERENCE (named; pinned by H3/H4): the kernel's `B_EQ_VC`/`B_UNIFY_FC`/`B_UNIFY_VC` operand is a LITERAL INDEX, so the atom's word is looked up (and interned
# when the table lacks it) where upstream reads the word from the code; the word and the call sequence are the same.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _FT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _FGD = LK.PL_global_data{_FT}()
const _FLD = LK.PL_local_data{_FT}(_FGD)

_fs(n) = lk_sym(_FT, Symbol(n))
_fe(f, xs::_FT...) = mk_expr(_FT, _FT[_fs(f); collect(_FT, xs)])
_fg(v) = lk_gnd(_FT, v)
_fv(k::Integer) = lk_var(_FT, UInt64(k))
_fconj(gs::_FT...) = foldr((a, b) -> _fe(",", a, b), gs)

"The atom word of the symbol `n` in the test database (interned if new)."
_fw(n) = LK._atom_word!(_FGD.atoms, _FGD.atom_symbols, _fs(n))

"`head :- body` (`body` `nothing` for a fact) compiled as a clause of its predicate in `_FGD`."
function _fclause(head::_FT, body::Union{Nothing, _FT})::LK.Clause{_FT}
    name, ar = kind(head) === SYM ? (head, 0) : (child(head, 1), nchildren(head) - 1)
    user = LK.MODULE_user(_FGD)
    proc = LK.lookupProcedure(name, ar, user)
    return LK.compileClause(_FGD, _FLD, head, body, proc, user)
end

"The opcodes of the instructions of `codes`, in order (stepping as `stepPC` does)."
function _fops(codes::Vector{UInt64}, lits)::Vector{UInt64}
    ops = UInt64[]
    pc = LK.Code{_FT}(codes, lits, 1)
    while pc.pc <= length(codes)
        push!(ops, LK.decode(pc))
        pc = LK.stepPC(pc)
    end
    return ops
end
_has(cl::LK.Clause{_FT}, op) = op in _fops(cl.codes, cl.literals)

"`(result, words)`: what `forAtomsInClause` returned with a `func` that answers `ans` and records every call."
function _fvisit(cl::LK.Clause{_FT}, ans::Bool=true)
    got = UInt64[]
    r = LK.forAtomsInClause(w -> (push!(got, w); ans), _FGD, cl)
    return r, got
end
function _fvisit(PC::LK.Code{_FT}, size::Int, ans::Bool=true)
    got = UInt64[]
    r = LK.forAtomsInCodes(w -> (push!(got, w); ans), _FGD, PC, size)
    return r, got
end
"The words of the atoms `ns`."
_fws(ns::Symbol...) = UInt64[_fw(n) for n in ns]

# swipl's answers (evidence/COMPGAP1/probe_foratoms.out): the atoms of each row, in code order. SYNC: 10.1.21: r05 and r11 name the atoms of the
# LCO copy of the last goal too (`L_ATOM`, a `CA1_DATA` operand): from the text of 10.1.21's pl-comp.c for_atoms_in_codes; 10.1.20 passes them by.
const _SWIPL_ROWS = Dict(
    "r01" => (:a,), "r02" => (), "r03" => (), "r04" => (),
    "r05" => (:b, :b), "r06" => (:c,), "r07" => (:c,), "r08" => (:d,),
    "r09" => (), "r10" => (:y,), "r11" => (:a, :b, :c, :d, :c, :d),
    "r12" => (:a, :b, :c), "r13" => (:a, :b, :x, :c, :y), "r14" => (:k, Symbol("true"))   # `:true` parses as the Bool
)

# the compiled clauses of rows r01..r11 (the probe's own clauses), with the instruction each row is about
_fcompiled() = [
    ("r01", _fclause(_fe("fp1", _fs("a")), nothing), LK.H_ATOM),
    ("r02", _fclause(_fe("fp6", _fg(1)), nothing), LK.H_SMALLINT),
    ("r03", _fclause(_fe("fp6", _fg("s")), nothing), LK.H_STRING),
    ("r04", _fclause(_fe("fp6", _fg(1.5)), nothing), LK.H_FLOAT),
    ("r05", _fclause(_fs("fp2"), _fe("q", _fs("b"))), LK.B_ATOM),
    ("r06", _fclause(_fs("fp3"), _fconj(_fe("=", _fv(1), _fs("c")), _fe("q", _fv(1)))),
        LK.B_UNIFY_FC),
    ("r07",
        _fclause(_fs("fp4"),
            _fconj(_fe("q", _fv(1)), _fe("=", _fv(1), _fs("c")), _fe("r", _fv(1)))), LK.B_UNIFY_VC),
    ("r08", _fclause(_fs("fp5"), _fconj(_fe("q", _fv(1)), _fe("==", _fv(1), _fs("d")))),
        LK.B_EQ_VC),
    ("r09", _fclause(_fs("fp5"), _fconj(_fe("q", _fv(1)), _fe("==", _fv(1), _fg(1)))),
        LK.B_EQ_VC),
    ("r10",
        _fclause(
            _fs("fp5"), _fconj(_fe("=", _fv(1), _fe("f", _fs("y"))), _fe("q", _fv(1)))
        ),
        LK.B_UNIFY_FIRSTVAR),
    (
        "r11",
        _fclause(_fe("fp7", _fs("a"), _fs("b")), _fe("q", _fs("c"), _fs("d"))),
        LK.H_ATOM
    )
]

"A fresh trie made by the goals `inserts` (a conjunction of trie_insert(T, K, V) calls), compiled by `'\$trie_compile'/2`; its clause."
function _ftrie_clause(inserts::String)::LK.Clause{_FT}
    mktempdir() do d
        f = joinpath(d, "ftrie.pl")
        write(f, ":- trie_new(T), $inserts, '\$trie_compile'(T, _).\n")
        n0 = length(_FGD.tries)
        st, ball = LK.load_file!(_FGD, _FLD, f)
        st === :ok || error("_ftrie_clause: the program raised")
        length(_FGD.tries) == n0 + 1 || error("_ftrie_clause: no new trie")
    end
    return _FGD.tries[end].clause_cref.clause::LK.Clause{_FT}
end

"Hand-built code: `codes` over the literals `lits`, as a position and its size."
_hb(codes::Vector{UInt64}, lits=_FT[]) = LK.Code{_FT}(codes, lits, 1)

@testset "COMPGAP2 forAtomsInClause: a compiled clause names the atoms swipl's VM listing names" begin
    for (name, cl, op) in _fcompiled()
        @testset "$name" begin
            @test _has(cl, op)                                          # the row exercises its instruction
            r, got = _fvisit(cl)
            @test r === true
            @test got == _fws(_SWIPL_ROWS[name]...)
        end
    end
    @testset "r05: the LCO copy (L_ATOM) is visited, b is named twice" begin
        cl = _fcompiled()[5][2]
        @test _has(cl, LK.L_ATOM) && _has(cl, LK.B_ATOM)
        @test _fvisit(cl)[2] == _fws(:b, :b)
    end
    @testset "r09/r02-r04: a literal that is no symbol, and a head number, call nothing" begin
        for i in (2, 3, 4, 9)
            @test isempty(_fvisit(_fcompiled()[i][2])[2])
        end
    end
end

@testset "COMPGAP2 forAtomsInClause: a compiled trie names the atoms of its keys and values (T_ATOM, T_TRY_ATOM)" begin
    for (name, inserts, ops) in (
        (
            "r12",
            "trie_insert(T, a, 1), trie_insert(T, b, 2), trie_insert(T, c, 3)",
            (LK.T_ATOM, LK.T_TRY_ATOM)
        ),
        (
            "r13",
            "trie_insert(T, f(a, b), x), trie_insert(T, f(a, c), y)",
            (LK.T_ATOM, LK.T_TRY_ATOM)
        ),
        ("r14", "trie_insert(T, k, true)", (LK.T_ATOM,))
    )
        @testset "$name" begin
            cl = _ftrie_clause(inserts)
            for op in ops
                @test _has(cl, op)
            end
            r, got = _fvisit(cl)
            @test r === true
            @test got == _fws(_SWIPL_ROWS[name]...)
        end
    end
end

@testset "COMPGAP2 forAtomsInCodes: hand-built code" begin
    wa, wb, wc = _fw(:a), _fw(:b), _fw(:c)
    ha(w) = UInt64[LK.H_ATOM, LK.atom_operand(UInt64(1), w)]
    ba(w) = UInt64[LK.B_ATOM, LK.atom_operand(UInt64(1), w)]
    exitf = UInt64[LK.I_EXITFACT]
    @testset "H1: H_ATOM then B_ATOM, in code order, all true" begin
        r, got = _fvisit(_hb(vcat(ha(wa), ba(wb), exitf)), 5)
        @test r === true
        @test got == [wa, wb]
    end
    @testset "H2: an opaque literal (atom index 0) is no atom: func is not called" begin
        for op in (LK.H_ATOM, LK.B_ATOM)
            r, got = _fvisit(
                _hb(
                    UInt64[op, LK.atom_operand(UInt64(1), UInt64(0)), LK.I_EXITFACT],
                    _FT[_fs("a")]
                ),
                3
            )
            @test r === true
            @test isempty(got)
        end
        # an opaque literal does not hide the atoms after it
        r, got = _fvisit(
            _hb(
                vcat(
                    UInt64[LK.H_ATOM, LK.atom_operand(UInt64(1), UInt64(0))], ha(wb), exitf
                ),
                _FT[_fs("a")]
            ),
            5
        )
        @test r === true && got == [wb]
    end
    @testset "H3: B_EQ_VC / B_UNIFY_FC / B_UNIFY_VC read operand 2 as a literal INDEX; only a symbol is an atom" begin
        lits = _FT[_fg(1), _fs("zq_fresh_h3"), _fs("a")]                 # 1: no atom; 2: a symbol the table lacks; 3: a
        for op in (LK.B_EQ_VC, LK.B_NEQ_VC, LK.B_UNIFY_FC, LK.B_UNIFY_VC)
            code = UInt64[op, LK.VAROFFSET(0), 3, op, LK.VAROFFSET(0), 1, exitf...]
            r, got = _fvisit(_hb(code, lits), 7)
            @test r === true
            @test got == [wa]                                         # the number is skipped
            code = UInt64[op, LK.VAROFFSET(0), 2, exitf...]
            r, got = _fvisit(_hb(code, lits), 4)
            @test r === true && length(got) == 1
            @test got[1] == _fw(:zq_fresh_h3)                         # interned by the walk, the same word afterwards
        end
    end
    @testset "H4: T_ATOM operand 1, T_TRY_ATOM operand 2 (operand 1 is the else offset, never passed)" begin
        else_off = UInt64(0x0dead)
        code = UInt64[
            LK.T_TRY_ATOM, else_off, wa, LK.T_ATOM, wb, LK.T_TRY_ATOM, else_off, wc
        ]
        r, got = _fvisit(_hb(code), 8)
        @test r === true
        @test got == [wa, wb, wc]
        @test !(else_off in got)
    end
    @testset "H4b: the packed operand of '\$vm_assert'/3 and of state files reads as the atom word" begin
        lits = _FT[_fs("a"), _fs("b"), _fg(1)]
        code = UInt64[
            LK.T_TRY_ATOM, 0x0dead, LK.atom_operand(UInt64(1), wa),
            LK.T_ATOM, LK.atom_operand(UInt64(2), wb),
            LK.T_ATOM, LK.atom_operand(UInt64(3), UInt64(0))     # an opaque literal: no atom
        ]
        r, got = _fvisit(_hb(code, lits), 7)
        @test r === true
        @test got == [wa, wb]
        # '$xr_member'/2 reads the literal of a packed operand (swipl lists s13foo for t_atom(s13foo)), and the atom of a raw
        # word, a compiled trie's (swipl's '$xr_member'/2 on a trie's clause answers its atoms)
        # (the names are compared: an implementation's symbol handles need not define `==`)
        la = LK._xr_data_literal(_FLD, _hb(code, lits), LK.T_TRY_ATOM, 2)
        @test la !== nothing && kind(la) === SYM && sym_text(la) == "a"
        lb = LK._xr_data_literal(_FLD, _hb(UInt64[LK.T_ATOM, code[5]], lits), LK.T_ATOM, 1)
        @test lb !== nothing && kind(lb) === SYM && sym_text(lb) == "b"
        # the raw word is b's, the first literal a's: the answer comes from the word
        lw = LK._xr_data_literal(_FLD, _hb(UInt64[LK.T_ATOM, wb], lits), LK.T_ATOM, 1)
        @test lw !== nothing && kind(lw) === SYM && sym_text(lw) == "b"
    end
    @testset "H5: stop at the first false, at each of the four return points" begin
        lits = _FT[_fs("a")]
        shapes = (
            (
                "H_ATOM",
                UInt64[
                    LK.H_ATOM,
                    LK.atom_operand(UInt64(1), wa),
                    LK.H_ATOM,
                    LK.atom_operand(UInt64(1), wb)
                ]
            ),
            (
                "B_ATOM",
                UInt64[
                    LK.B_ATOM,
                    LK.atom_operand(UInt64(1), wa),
                    LK.B_ATOM,
                    LK.atom_operand(UInt64(1), wb)
                ]
            ),
            (
                "B_EQ_VC",
                UInt64[LK.B_EQ_VC, LK.VAROFFSET(0), 1, LK.B_EQ_VC, LK.VAROFFSET(0), 1]
            ),
            (
                "B_UNIFY_FC",
                UInt64[
                    LK.B_UNIFY_FC, LK.VAROFFSET(0), 1, LK.B_UNIFY_FC, LK.VAROFFSET(0), 1
                ]
            ),
            (
                "B_UNIFY_VC",
                UInt64[
                    LK.B_UNIFY_VC, LK.VAROFFSET(0), 1, LK.B_UNIFY_VC, LK.VAROFFSET(0), 1
                ]
            ),
            ("T_ATOM", UInt64[LK.T_ATOM, wa, LK.T_ATOM, wb]),
            ("T_TRY_ATOM", UInt64[LK.T_TRY_ATOM, 5, wa, LK.T_TRY_ATOM, 5, wb])
        )
        for (name, code) in shapes
            @testset "$name" begin
                r, got = _fvisit(_hb(code, lits), length(code), false)
                @test r === false
                @test length(got) == 1                                # nothing after the false is visited
                r, got = _fvisit(_hb(code, lits), length(code), true)
                @test r === true
                @test length(got) == 2                                # control: all true visits both
            end
        end
        # false on the SECOND call, not the first: the first still counts
        n = Ref(0)
        r = LK.forAtomsInCodes(w -> (n[] += 1; n[] < 2), _FGD, _hb(shapes[1][2], lits), 4)
        @test r === false && n[] == 2
    end
    @testset "H6: size bounds the walk: an instruction at or after PC + size is not visited" begin
        code = vcat(ha(wa), ha(wb), exitf)
        @test _fvisit(_hb(code), 0) == (true, UInt64[])
        @test _fvisit(_hb(code), 2) == (true, [wa])                    # b starts at pc 3 == PC + size: not visited
        @test _fvisit(_hb(code), 3) == (true, [wa, wb])
        @test _fvisit(LK.Code{_FT}(code, _FT[], 3), 2) == (true, [wb])  # a start in the middle
    end
    @testset "H7: forAtomsInClause covers the whole code, an atom operand in the LAST instruction included" begin
        cl = _fclause(_fe("fp1", _fs("a")), nothing)
        r0, g0 = _fvisit(cl)
        @test g0 == [wa]
        append!(cl.codes, UInt64[LK.B_ATOM, LK.atom_operand(UInt64(1), wb)])    # cut short by one word or one instruction: b would be lost
        r, got = _fvisit(cl)
        @test r === true && got == [wa, wb]
        @test _fvisit(LK.Code(cl, 1), length(cl.codes)) == (true, [wa, wb])      # the same walk as forAtomsInCodes over all of it
        # `size` counts words and the loop tests where an instruction STARTS: size-1 still starts the 2-word last instruction (the kernel's `- 1` is
        # therefore no mutant of forAtomsInClause: COMPGAP1.py declares it equivalent); size-2 puts its start at `ep`, so b is outside
        @test _fvisit(LK.Code(cl, 1), length(cl.codes) - 1)[2] == [wa, wb]
        @test _fvisit(LK.Code(cl, 1), length(cl.codes) - 2)[2] == [wa]
    end
end
