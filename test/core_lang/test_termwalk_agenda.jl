# ORIGINAL: white-box rows of the class-A functions of pl-termwalk.c the walks of the kernel do not reach by name (SMALL4: `initTermAgendaLR0`, `nextTermAgenda`, `initTermAgendaLRS`, `pushWorkAgendaLRS`) on an unbooted database; swipl cannot be asked for a C agenda, so the expected values are written from pl-termwalk.c (a comment per row names the C line's logic).
# test/core_lang/test_termwalk_agenda.jl — the term agendas of src/pl-termwalk.jl, called directly.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the agendas ride the term layer's cells: src/pl-termwalk.jl, src/pl-prims.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_twa(x::String) = lk_sym(_TW, Symbol(x))

"A fresh engine without a boot and its database."
function _tw_engine()
    gd = LK.setupProlog(_TW)
    ld = LK.PL_local_data{_TW}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The compound `f(X, a, b)` in a new term reference; `x` is the atom to bind `X` to, `nothing` leaves it unbound."
function _tw_compound(ld, x::Union{Nothing, String})::Int
    a0 = LK.PL_new_term_refs(ld, 3)
    h = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_variable(ld, a0)
    @test LK.PL_put_atom(ld, a0 + 1, _twa("a"))
    @test LK.PL_put_atom(ld, a0 + 2, _twa("b"))
    fd = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _twa("f")), 3)
    @test LK.PL_cons_functor_v(ld, h, fd, a0)
    x === nothing || @test LK.PL_unify_atom(ld, a0, _twa(x))
    return h
end

"The global position of the functor cell of the compound term reference `h` holds."
function _tw_base(ld, h::Int)::Int
    k, w, _ = LK._deref_loc(ld, -(h + 1))
    @test k == LK.DU_WORD && LK._is_gcompound(w)
    return LK.valPtr(w)
end

@testset "nextTermAgenda: the next cell, dereferenced (nextCellAgenda!)" begin
    # UNVERIFIED on the kernel: gate decides
    _, ld = _tw_engine()
    h = _tw_compound(ld, "c")
    base = _tw_base(ld, h)
    a = LK.cell_agenda(0, 0, NTuple{2, Int}[])
    LK.initCellAgenda!(a, 3, base + 1)                  # the three argument cells
    # arg 1: X was bound to `c` after the compound was made: the walk reads THROUGH the reference (deRef(p))
    r1 = LK.nextCellAgenda!(ld, a)
    @test r1 !== nothing
    @test r1[1] == LK.DU_WORD && r1[2] == LK._atom_word!(ld, _twa("c"))
    r2 = LK.nextCellAgenda!(ld, a)
    @test r2 !== nothing && r2[1] == LK.DU_WORD && r2[2] == LK._atom_word!(ld, _twa("a"))
    @test r2[3] == base + 2                             # an atom in the argument cell itself
    r3 = LK.nextCellAgenda!(ld, a)
    @test r3 !== nothing && r3[1] == LK.DU_WORD && r3[2] == LK._atom_word!(ld, _twa("b"))
    @test r3[3] == base + 3
    @test LK.nextCellAgenda!(ld, a) === nothing         # work.size == 0 and an empty stack: NULL
    @test LK.nextCellAgenda!(ld, a) === nothing         # and stays done
    # the same walk over an unbound X: the dereferenced cell is a variable (DU_CELL)
    h2 = _tw_compound(ld, nothing)
    base2 = _tw_base(ld, h2)
    LK.initCellAgenda!(a, 3, base2 + 1)
    v = LK.nextCellAgenda!(ld, a)
    @test v !== nothing && v[1] == LK.DU_CELL
    # pushed work comes first, the work in hand after it (nextTermAgendaNoDeRef's order)
    LK.initCellAgenda!(a, 1, base + 2)
    LK.pushWorkCellAgenda!(a, 1, base + 3)
    s1 = LK.nextCellAgenda!(ld, a)
    s2 = LK.nextCellAgenda!(ld, a)
    @test s1 !== nothing && s1[2] == LK._atom_word!(ld, _twa("b"))
    @test s2 !== nothing && s2[2] == LK._atom_word!(ld, _twa("a"))
    @test LK.nextCellAgenda!(ld, a) === nothing
end

@testset "initTermAgendaLR0 (initCellAgendaLR0!): an agenda with no work" begin
    # UNVERIFIED on the kernel: gate decides
    a = LK.cell_agendaLR(0, 0, 0, 0, NTuple{4, Int}[])
    LK.initCellAgendaLR!(a, 2, 100, 200, 1)             # leftovers of an earlier walk
    LK.pushWorkCellAgendaLR!(a, 3, 300, 400, 1)
    @test a.size == 3 && length(a.stack) == 1
    @test LK.initCellAgendaLR0!(a) === nothing
    @test a.size == 0 && isempty(a.stack)               # work.size = 0 and a fresh segstack
    @test LK.nextCellAgendaLR!(a) == (false, 0, 0)
    @test LK.pushWorkCellAgendaLR!(a, 2, 10, 20, 1)
    @test LK.nextCellAgendaLR!(a) == (true, 11, 21)
    @test LK.nextCellAgendaLR!(a) == (true, 12, 22)
    @test LK.nextCellAgendaLR!(a) == (false, 0, 0)
    @test LK.pushWorkCellAgendaLR!(a, 2, 10, 20, 1)     # a push on work in hand keeps it
    @test LK.nextCellAgendaLR!(a) == (true, 11, 21)
    @test LK.pushWorkCellAgendaLR!(a, 1, 50, 60, 2)
    @test LK.nextCellAgendaLR!(a) == (true, 52, 62)
    @test LK.nextCellAgendaLR!(a) == (true, 12, 22)
    @test LK.nextCellAgendaLR!(a) == (false, 0, 0)
end

@testset "initTermAgendaLRS and pushWorkAgendaLRS (initCellAgendaLRS, pushWorkCellAgendaLRS!)" begin
    # UNVERIFIED on the kernel: gate decides
    log = Tuple{Int, Int, Symbol}[]
    pop = (l::Int, r::Int, d::Symbol) -> push!(log, (l, r, d))
    a = LK.initCellAgendaLRS(10, 20, 2, pop, :d1)
    w = a.work
    @test (w.left, w.right, w.arg, w.arity, w.data) == (10, 20, 0, 2, :d1)
    @test a.pop === pop
    @test isempty(a.stack) && isempty(log)
    @test LK.pushWorkCellAgendaLRS!(a, 30, 40, 3, :d2) === true
    @test length(a.stack) == 1 && a.stack[1] == w
    w2 = a.work
    @test (w2.left, w2.right, w2.arg, w2.arity, w2.data) == (30, 40, 0, 3, :d2)
    @test LK.pushWorkCellAgendaLRS!(a, 50, 60, 1, :d3) === true
    @test length(a.stack) == 2 && a.stack[1] == w && a.stack[2] == w2
    @test a.work.left == 50 && a.work.arity == 1 && a.work.data === :d3
    @test isempty(log)
end

# No expected value comes from swipl: no goal reaches these two (no file at the target defines AC_TERM_WALK_LRS); read off the C.
@testset "nextTermAgendaLRS and clearTermAgendaLRS (nextCellAgendaLRS!, clearCellAgendaLRS!)" begin
    # UNVERIFIED on the kernel: gate decides
    _, ld = _tw_engine()
    b1 = _tw_base(ld, _tw_compound(ld, "c"))
    b2 = _tw_base(ld, _tw_compound(ld, nothing))
    c, va, vb = (LK._atom_word!(ld, _twa(x)) for x in ("c", "a", "b"))
    log = Tuple{Int, Int, Symbol}[]
    pop = (l::Int, r::Int, d::Symbol) -> push!(log, (l, r, d))

    a = LK.initCellAgendaLRS(b1, b2, 3, pop, :outer)
    r = LK.nextCellAgendaLRS!(ld, a)
    @test r !== nothing
    @test r[1][1] == LK.DU_WORD && r[1][2] == c             # X of the left one is bound to `c`: deRef2()
    @test r[2][1] == LK.DU_CELL                             # X of the right one is unbound
    @test a.work.arg == 1 && isempty(log)
    # work pushed in the middle of a pair of compounds comes first; its pop is called when its last pair was handed out
    @test LK.pushWorkCellAgendaLRS!(a, b2, b1, 3, :inner)
    r = LK.nextCellAgendaLRS!(ld, a)
    @test r !== nothing && r[1][1] == LK.DU_CELL && r[2][2] == c
    r = LK.nextCellAgendaLRS!(ld, a)
    @test r !== nothing && r[1][2] == va && r[2][2] == va
    r = LK.nextCellAgendaLRS!(ld, a)
    @test r !== nothing && r[1][2] == vb && r[2][2] == vb
    @test isempty(log)
    r = LK.nextCellAgendaLRS!(ld, a)                        # the inner pair ends: its pop, then the outer pair goes on
    @test log == [(b2, b1, :inner)]
    @test r !== nothing && r[1][2] == va && r[1][3] == b1 + 2 && r[2][3] == b2 + 2
    r = LK.nextCellAgendaLRS!(ld, a)
    @test r !== nothing && r[1][2] == vb
    @test LK.nextCellAgendaLRS!(ld, a) === nothing
    @test log == [(b2, b1, :inner), (b1, b2, :outer)]
    @test a.work.arg == -1
    LK.clearCellAgendaLRS!(a)                               # after the end: no pop is called twice
    @test length(log) == 2

    # an early end: both pops, the innermost first
    empty!(log)
    a = LK.initCellAgendaLRS(b1, b2, 3, pop, :outer)
    @test LK.nextCellAgendaLRS!(ld, a) !== nothing
    @test LK.pushWorkCellAgendaLRS!(a, b2, b1, 3, :inner)
    @test LK.clearCellAgendaLRS!(a) === nothing
    @test log == [(b2, b1, :inner), (b1, b2, :outer)]
    @test isempty(a.stack)

    # compounds without arguments: the pop, and nothing to hand out
    empty!(log)
    a = LK.initCellAgendaLRS(b1, b2, 0, pop, :none)
    @test LK.nextCellAgendaLRS!(ld, a) === nothing
    @test log == [(b1, b2, :none)]
end
