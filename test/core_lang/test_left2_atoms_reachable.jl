# ORIGINAL: LK-ONLY — LEFT2 of pl-comp.c: make_atoms_reachable. The expected values are written by hand from the C source (pin 18168e62)
# allow-new-artifact: LEFT2, the test of the pl-comp.c function the COMP1 handoff left unwritten (evidence/LEFT2/handoff.md)
# test/core_lang/test_left2_atoms_reachable.jl — what LEFT2 added, checked on the code (pin 18168e62):
#   * `make_atoms_reachable(ld, base, PC, size)` (pl-comp.c:2331-2341): a `mkatom_reach_t` is made with `here = base` and
#     `max = lMax` (c:2334); `forAtomsInCodes` calls `make_atom_reachable` for each atom the code names; a true answer of
#     the walk returns `ctx.here` (c:2337), a false one returns NULL (c:2339). The kernel's `Word` is a position in
#     `ld.slots` and NULL is `nothing`.
#   * what the body is made of is pinned by the COMP1 file (make_atom_reachable) and the COMPGAP file (forAtomsInCodes);
#     here: the glue: the start `base`, the end `lMax`, the order of the cells, the skipped built-in atoms, `size` and the start `PC`
#     reaching the walk, a full stack answering `nothing` while the cells written before it stay.
# Neither function is reachable from Prolog (compiled out on LP64), so no swipl query exists for a row.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_sym(name::Symbol) = LK.mk_sym(_P, name)
_c(name::Symbol, args::_P...) = LK.mk_expr(_P, _P[_sym(name), args...])

# a database and an engine with an open foreign frame
function _db()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

const _SENTINEL = UInt64(0x00000000000d1ce5)

"The user atom `n` of the engine's table (not a built-in one)."
function _user_atom(ld, n::String)::UInt64
    w = LK.lookupAtom(ld.atoms, Vector{UInt8}(n))
    LK.indexAtom(w) >= ld.atoms.builtin || error("_user_atom: $n is a built-in atom")
    return w
end

"Three different user atoms."
_abc(ld) = (_user_atom(ld, "left2_a"), _user_atom(ld, "left2_b"), _user_atom(ld, "left2_c"))

"Fill the 8 cells after `p` with the sentinel."
function _fill!(ld, p::Int)
    for i in 1:8
        ld.slots[p + i] = _SENTINEL
    end
    return nothing
end

"Run `f` with the end of the local stack at `m`, then put it back."
function _with_lmax(f, ld, m::Int)
    old = ld.lMax
    ld.lMax = m
    try
        return f()
    finally
        ld.lMax = old
    end
end

"`T_ATOM w` for each of `ws`: the instruction whose operand IS the atom word (2 words each)."
_tatoms(ws::UInt64...) = reduce(vcat, [UInt64[LK.T_ATOM, w] for w in ws]; init = UInt64[])

_code(codes::Vector{UInt64}, pc::Int = 1) = LK.Code{_P}(codes, _P[], pc)

@testset "LEFT2 l01: make_atoms_reachable pushes the atoms from base, in code order" begin
    gd, ld = _db()
    a, b, c = _abc(ld)
    @test a != b && b != c && a != c
    p = ld.lTop
    @test ld.lMax - p > 8
    _fill!(ld, p)
    codes = _tatoms(a, b, c)
    r = LK.make_atoms_reachable(ld, p, _code(codes), length(codes))
    @test r === p + 3                                         # the position after the last cell written
    @test ld.slots[p + 1] == a && ld.slots[p + 2] == b && ld.slots[p + 3] == c
    @test ld.slots[p + 4] == _SENTINEL                        # nothing past it
    # another base: the cells start after it, and base itself is not written
    _fill!(ld, p)
    r = LK.make_atoms_reachable(ld, p + 2, _code(codes), length(codes))
    @test r === p + 5
    @test ld.slots[p + 1] == _SENTINEL && ld.slots[p + 2] == _SENTINEL
    @test ld.slots[p + 3] == a && ld.slots[p + 4] == b && ld.slots[p + 5] == c
    @test ld.slots[p + 6] == _SENTINEL
end

@testset "LEFT2 l02: no atom to push answers base, not nothing" begin
    gd, ld = _db()
    p = ld.lTop
    _fill!(ld, p)
    @test LK.make_atoms_reachable(ld, p, _code(UInt64[LK.I_EXITFACT]), 1) === p    # code without an atom
    @test LK.make_atoms_reachable(ld, p, _code(_tatoms(_user_atom(ld, "left2_a"))), 0) === p   # size 0
    @test ld.slots[p + 1] == _SENTINEL
    # built-in atoms are not pushed and need no room, even with none left
    bi1, bi2 = LK.builtin_atom("dict"), LK.builtin_atom("true")
    @test LK.indexAtom(bi1) < ld.atoms.builtin && LK.indexAtom(bi2) < ld.atoms.builtin
    codes = _tatoms(bi1, bi2)
    @test LK.make_atoms_reachable(ld, p, _code(codes), length(codes)) === p
    @test ld.slots[p + 1] == _SENTINEL
    _with_lmax(ld, p) do
        @test LK.make_atoms_reachable(ld, p, _code(codes), length(codes)) === p
    end
end

@testset "LEFT2 l03: built-in atoms between others leave no gap" begin
    gd, ld = _db()
    a, b = _user_atom(ld, "left2_a"), _user_atom(ld, "left2_b")
    bi = LK.builtin_atom("dict")
    p = ld.lTop
    _fill!(ld, p)
    codes = _tatoms(bi, a, bi, b, bi)
    r = LK.make_atoms_reachable(ld, p, _code(codes), length(codes))
    @test r === p + 2
    @test ld.slots[p + 1] == a && ld.slots[p + 2] == b && ld.slots[p + 3] == _SENTINEL
end

@testset "LEFT2 l04: the end is lMax: a full stack answers nothing, the cells written before it stay" begin
    gd, ld = _db()
    a, b, c = _abc(ld)
    p = ld.lTop
    codes = _tatoms(a, b, c)
    # exactly full: three atoms, three cells: the walk is true, here == max
    _fill!(ld, p)
    _with_lmax(ld, p + 3) do
        @test LK.make_atoms_reachable(ld, p, _code(codes), length(codes)) === p + 3
    end
    @test ld.slots[p + 3] == c && ld.slots[p + 4] == _SENTINEL
    # one cell short: the third atom does not fit
    _fill!(ld, p)
    _with_lmax(ld, p + 2) do
        @test LK.make_atoms_reachable(ld, p, _code(codes), length(codes)) === nothing
    end
    @test ld.slots[p + 1] == a && ld.slots[p + 2] == b        # written before the stack ran out
    @test ld.slots[p + 3] == _SENTINEL                        # not past the end
    # no cell at all
    _fill!(ld, p)
    _with_lmax(ld, p) do
        @test LK.make_atoms_reachable(ld, p, _code(codes), length(codes)) === nothing
    end
    @test ld.slots[p + 1] == _SENTINEL
    # the end is the engine's lMax read at the call, not a constant: the same code with the old end fits again
    _fill!(ld, p)
    @test LK.make_atoms_reachable(ld, p, _code(codes), length(codes)) === p + 3
end

@testset "LEFT2 l05: size and the start PC reach the walk" begin
    gd, ld = _db()
    a, b, c = _abc(ld)
    p = ld.lTop
    codes = _tatoms(a, b, c)                                  # three 2-word instructions
    _fill!(ld, p)
    @test LK.make_atoms_reachable(ld, p, _code(codes), 4) === p + 2   # the third starts at PC + 4 == ep: not visited
    @test ld.slots[p + 1] == a && ld.slots[p + 2] == b && ld.slots[p + 3] == _SENTINEL
    _fill!(ld, p)
    @test LK.make_atoms_reachable(ld, p, _code(codes, 3), 4) === p + 2   # a start in the middle: b and c
    @test ld.slots[p + 1] == b && ld.slots[p + 2] == c && ld.slots[p + 3] == _SENTINEL
end

@testset "LEFT2 l06: the atoms of a compiled clause (the walk through ld.GD)" begin
    gd, ld = _db()
    nb = ld.atoms.builtin
    # three atoms interned first: the engine's database numbers `left2_vc` (below) later than a fresh database would,
    # so a walk that reads the atom table of another database pushes a different word (the mutant of LEFT2-M13)
    for n in (:left2_pad1, :left2_pad2, :left2_pad3)
        LK._atom_word!(gd.atoms, gd.atom_symbols, _sym(n))
    end
    user = LK.MODULE_user(gd)
    head = _c(:left2_p, _sym(:left2_ha))
    body = _c(:left2_q, _sym(:left2_ba), _sym(:left2_bb))
    proc = LK.lookupProcedure(_sym(:left2_p), 1, user)
    cl = LK.compileClause(gd, ld, head, body, proc, user)
    named = UInt64[]
    @test LK.forAtomsInClause(w -> (push!(named, w); true), gd, cl) === true
    want = filter(w -> LK.indexAtom(w) >= nb, named)
    @test length(want) >= 3                                   # the guard: both sides non-empty, one extractor each side
    p = ld.lTop
    _fill!(ld, p)
    r = LK.make_atoms_reachable(ld, p, LK.Code(cl, 1), length(cl.codes))
    @test r === p + length(want)
    @test ld.slots[(p + 1):(p + length(want))] == want
    @test ld.slots[p + length(want) + 1] == _SENTINEL
    # the stack one cell short of the clause's atoms
    _fill!(ld, p)
    _with_lmax(ld, p + length(want) - 1) do
        @test LK.make_atoms_reachable(ld, p, LK.Code(cl, 1), length(cl.codes)) === nothing
    end
    # a clause whose atom sits in a literal table (B_UNIFY_VC): the walk reads the table of ld.GD, the engine's database
    x = LK.mk_var(_P, LK.fresh_var_keys!(1))
    _cj(a, b) = LK.mk_expr(_P, _P[_sym(Symbol(",")), a, b])
    eq = _c(Symbol("="), x, _sym(:left2_vc))
    body2 = _cj(_c(:left2_q2, x), _cj(eq, _c(:left2_r2, x)))
    proc2 = LK.lookupProcedure(_sym(:left2_p2), 0, user)
    cl2 = LK.compileClause(gd, ld, _sym(:left2_p2), body2, proc2, user)
    named2 = UInt64[]
    @test LK.forAtomsInClause(w -> (push!(named2, w); true), gd, cl2) === true
    vc = LK._atom_word!(gd.atoms, gd.atom_symbols, _sym(:left2_vc))
    @test vc in named2 && LK.indexAtom(vc) >= nb + 3          # after the pads: a fresh database would number it lower
    want2 = filter(w -> LK.indexAtom(w) >= nb, named2)
    _fill!(ld, p)
    r2 = LK.make_atoms_reachable(ld, p, LK.Code(cl2, 1), length(cl2.codes))
    @test r2 === p + length(want2)
    @test ld.slots[(p + 1):(p + length(want2))] == want2
end
