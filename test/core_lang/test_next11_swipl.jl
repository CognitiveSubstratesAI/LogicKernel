# ORIGINAL: white-box rows of pl-fli.c's word links and list slice (PORT-NEXT11: `linkValG`, `linkValNoG`, `bArgVar`,
# `bindConsVal`, `globalizeTermRef`, `PL_get_list_slice`; src/pl-fli.jl) on an unbooted database — swipl cannot be asked for
# a C call of its foreign interface.
# test/core_lang/test_next11_swipl.jl — swipl 10.1.20 answers none of these through Prolog (they are C-level: a word link, a
# term reference, a callback over a list), so the expected values are written from pl-fli.c at 18168e629eab: 278-440
# (the links), 579-596 (globalizeTermRef), 1457-1469 (bindConsVal), 1865-1965 (PL_get_list_slice). The cycle rows' counts are
# the iteration of upstream's Brent loop (SLICE_CYCLE_CHECK = 1000 cells, then `saved` re-taken at powers of two), worked by a
# python transcription of the C loop, not by this port: a list with `prefix` cells before a loop of `loop` cells is
# detected at the cell numbered COUNT (the number of elements handed to `func` before the test fires).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _N11 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_n11a(x::String) = lk_sym(_N11, Symbol(x))

"A fresh engine without a boot and its database, a foreign frame open."
function _n11_engine()
    gd = LK.setupProlog(_N11)
    ld = LK.PL_local_data{_N11}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"A term reference holding the list of the integers `vals`, ending in the term reference `tail` (`[]` for none)."
function _n11_list(ld, vals; tail=nothing)
    l = LK.PL_new_term_ref(ld)
    tail === nothing ? LK.PL_put_nil(ld, l) : LK.PL_put_term(ld, l, tail)
    h = LK.PL_new_term_ref(ld)
    for v in reverse(vals)
        LK.PL_put_integer(ld, h, v)
        LK.PL_cons_list(ld, l, h, l)
    end
    return l
end

"The global positions of the list cells of the list `l` holds (a proper list of compound words)."
function _n11_cells(ld, l)
    cells = Int[]
    w = ld.slots[l + 1]
    while LK._is_gcompound(w)
        p = LK.valPtr(w)
        push!(cells, p)
        w = ld.gstack[p + 2]
    end
    return cells
end

"A term reference holding a list of `prefix + loop` cells whose last tail is the cell number `prefix` (0-based): a cycle."
function _n11_cyclic(ld, prefix::Int, loop::Int)
    l = _n11_list(ld, collect(1:(prefix + loop)))
    cells = _n11_cells(ld, l)
    ld.gstack[cells[end] + 2] = LK.consPtr(
        cells[prefix + 1], LK.TAG_COMPOUND | LK.STG_GLOBAL
    )
    return l
end

"`(rc, count, the integers func saw, the distinct references func saw)`; func returns false for the element number `stop`."
function _n11_run(ld, l, start, len, flags; stop=-1)
    got = Int[]
    elems = Set{Int}()
    f = function (e, n)
        push!(elems, e)
        push!(got, LK.PL_get_integer(ld, e))
        length(got) > 20_000 && error("runaway walk: the cycle test did not fire")   # a mutant's endless walk ends here
        return n != stop
    end
    rc, cnt = LK.PL_get_list_slice(ld, l, start, len, f, flags)
    return (rc, cnt, got, length(elems))
end

"The formal's functor name and its first argument's atom name of the pending `error(Formal, _)`, read over the FLI: the\nculprit can be a cyclic term."
function _n11_formal(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.PL_new_term_ref(ld)
    @assert LK.PL_get_arg(ld, 1, ex, f)
    name, arity = LK.PL_get_name_arity(ld, f)
    arity == 0 && return (sym_text(name), "")
    a = LK.PL_new_term_ref(ld)
    @assert LK.PL_get_arg(ld, 1, f, a)
    w = LK.PL_get_atom(ld, a)
    return (sym_text(name), w === nothing ? "?" : sym_text(w))
end

@testset "NEXT11 PL_get_list_slice on proper lists (pl-fli.c:1894-1965)" begin
    gd, ld = _n11_engine()
    l = _n11_list(ld, [1, 2, 3, 4, 5])
    top1 = ld.lTop
    # the whole list: one reference for every element (elem is reused), count = 5, the three references freed
    @test _n11_run(ld, l, 0, -1, UInt32(0)) == (true, 5, [1, 2, 3, 4, 5], 1)
    @test ld.lTop == top1
    # `length` elements from `start`: the length is reached before the tail is looked at
    @test _n11_run(ld, l, 2, 2, UInt32(0)) == (true, 2, [3, 4], 1)
    @test _n11_run(ld, l, 1, 3, UInt32(0)) == (true, 3, [2, 3, 4], 1)
    @test _n11_run(ld, l, 0, 5, UInt32(0)) == (true, 5, [1, 2, 3, 4, 5], 1)
    # length 0 is answered before the list is looked at
    @test _n11_run(ld, l, 0, 0, UInt32(0)) == (true, 0, Int[], 0)
    # the list ends: `length == -1` and start <= the number of cells is success, beyond it failure; a finite length cut by the end fails
    @test _n11_run(ld, l, 5, -1, UInt32(0)) == (true, 0, Int[], 0)
    @test _n11_run(ld, l, 6, -1, UInt32(0)) == (false, 0, Int[], 0)
    @test _n11_run(ld, l, 3, 5, UInt32(0)) == (false, 2, [4, 5], 1)
    @test _n11_run(ld, l, 0, 6, UInt32(0)) == (false, 5, [1, 2, 3, 4, 5], 1)
    @test ld.exception_term == 0
    # [] is a list of no elements
    nl = _n11_list(ld, Int[])
    top2 = ld.lTop                                            # nl's reference is above top1
    @test _n11_run(ld, nl, 0, -1, UInt32(0)) == (true, 0, Int[], 0)
    @test _n11_run(ld, nl, 1, -1, UInt32(0)) == (false, 0, Int[], 0)
    # func fails at the element numbered 2: it saw 3 elements, count is 2 (n is not incremented for the failing call)
    @test _n11_run(ld, l, 0, -1, UInt32(0); stop=2) == (false, 2, [1, 2, 3], 1)
    @test ld.lTop == top2
end

@testset "NEXT11 PL_get_list_slice: elements are linked, not copied (pl-fli.c:1927)" begin
    gd, ld = _n11_engine()
    x = LK.PL_new_term_ref(ld)
    l = _n11_list(ld, [2])
    LK.PL_cons_list(ld, l, x, l)                    # [X, 2]
    seen = Bool[]
    f = function (e, n)
        push!(seen, LK.PL_is_variable(ld, e))
        n == 0 && LK.PL_unify_integer(ld, e, 7)     # binds the list's own variable
        return true
    end
    @test LK.PL_get_list_slice(ld, l, 0, -1, f, UInt32(0)) == (true, 2)
    @test seen == [true, false]
    @test LK.PL_get_integer(ld, x) == 7
    # a start beyond a variable element skips it without touching it
    y = LK.PL_new_term_ref(ld)
    l2 = _n11_list(ld, [2])
    LK.PL_cons_list(ld, l2, y, l2)
    @test _n11_run(ld, l2, 1, -1, UInt32(0)) == (true, 1, [2], 1)
    @test LK.PL_is_variable(ld, y)
end

@testset "NEXT11 PL_get_list_slice: a tail that is no list (pl-fli.c:1949-1960)" begin
    gd, ld = _n11_engine()
    foo = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, foo, _n11a("foo"))
    var = LK.PL_new_term_ref(ld)
    # without CVT_EXCEPTION: false, no exception, count = the elements handed out
    @test _n11_run(ld, foo, 0, -1, UInt32(0)) == (false, 0, Int[], 0)
    @test _n11_run(ld, var, 0, -1, UInt32(0)) == (false, 0, Int[], 0)
    pa = _n11_list(ld, [1, 2]; tail=var)
    pb = _n11_list(ld, [1, 2]; tail=foo)
    top2 = ld.lTop
    @test _n11_run(ld, pa, 0, -1, UInt32(0)) == (false, 2, [1, 2], 1)
    @test _n11_run(ld, pb, 0, -1, UInt32(0)) == (false, 2, [1, 2], 1)
    @test _n11_run(ld, pb, 1, -1, UInt32(0)) == (false, 1, [2], 1)
    @test ld.exception_term == 0
    @test ld.lTop == top2
    # a compound that is no list cell is no list either: `foo(1)`, alone and as a tail
    fd = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _n11a("foo")), 1)
    h1 = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, h1, 1)
    cmp = LK.PL_new_term_ref(ld)
    LK.PL_cons_functor(ld, cmp, fd, h1)
    pc = _n11_list(ld, [1, 2]; tail=cmp)
    @test _n11_run(ld, cmp, 0, -1, UInt32(0)) == (false, 0, Int[], 0)
    @test _n11_run(ld, pc, 0, -1, UInt32(0)) == (false, 2, [1, 2], 1)
    # a partial list reaches its end only after `length` elements: success then, the tail never looked at
    @test _n11_run(ld, pa, 0, 2, UInt32(0)) == (true, 2, [1, 2], 1)
    @test _n11_run(ld, pb, 0, 2, UInt32(0)) == (true, 2, [1, 2], 1)
    # with CVT_EXCEPTION: an unbound tail is an instantiation_error, any other a type_error(list, List)
    ex = LK.CVT_EXCEPTION
    @test _n11_run(ld, var, 0, -1, ex)[1:2] == (false, 0)
    @test _n11_formal(ld) == ("instantiation_error", "")
    LK.PL_clear_exception(ld)
    @test _n11_run(ld, pa, 0, -1, ex)[1:2] == (false, 2)
    @test _n11_formal(ld) == ("instantiation_error", "")
    LK.PL_clear_exception(ld)
    @test _n11_run(ld, foo, 0, -1, ex)[1:2] == (false, 0)
    @test _n11_formal(ld) == ("type_error", "list")
    LK.PL_clear_exception(ld)
    @test _n11_run(ld, pb, 0, -1, ex)[1:2] == (false, 2)
    @test _n11_formal(ld) == ("type_error", "list")
    LK.PL_clear_exception(ld)
    @test _n11_run(ld, cmp, 0, -1, ex)[1:2] == (false, 0)
    @test _n11_formal(ld) == ("type_error", "list")
    LK.PL_clear_exception(ld)
    # a success raises nothing even under CVT_EXCEPTION
    l = _n11_list(ld, [1, 2])
    @test _n11_run(ld, l, 0, -1, ex)[1:2] == (true, 2)
    @test ld.exception_term == 0
end

@testset "NEXT11 PL_get_list_slice: long lists and the Brent cycle test (pl-fli.c:1865-1925)" begin
    gd, ld = _n11_engine()
    # no false cycle: the test starts after SLICE_CYCLE_CHECK cells and a list of 999, 1000, 1001 or 2500 cells is no cycle
    @test LK.SLICE_CYCLE_CHECK == 1000
    for n in (999, 1000, 1001, 1002, 2500)
        l = _n11_list(ld, collect(1:n))
        rc, cnt, got, nelem = _n11_run(ld, l, 0, -1, UInt32(0))
        @test (rc, cnt, nelem) == (true, n, 1)
        @test got == collect(1:n)
    end
    l = _n11_list(ld, collect(1:1500))
    @test _n11_run(ld, l, 1400, -1, UInt32(0)) == (true, 100, collect(1401:1500), 1)
    # a cycle: rc false, no exception unless CVT_EXCEPTION, count = the cell numbered COUNT is where the test fires
    for (prefix, loop, count) in (
        (3, 4, 1007),
        (0, 1, 1001),
        (0, 2, 1003),
        (5, 3, 1006),
        (1500, 2, 1513),
        (0, 1000, 3023)
    )
        c = _n11_cyclic(ld, prefix, loop)
        rc, cnt, got, nelem = _n11_run(ld, c, 0, -1, UInt32(0))
        @test (rc, cnt, length(got), nelem) == (false, count, count, 1)
        @test ld.exception_term == 0
    end
    # start is counted in cells, so a start beyond the detection point hands nothing out
    c = _n11_cyclic(ld, 3, 4)
    @test _n11_run(ld, c, 2000, -1, UInt32(0)) == (false, 0, Int[], 0)
    # a finite length stops the walk before the cycle test could fire
    @test _n11_run(ld, c, 0, 1005, UInt32(0))[1:2] == (true, 1005)
    # CVT_EXCEPTION: type_error(list, List)
    @test _n11_run(ld, c, 0, -1, LK.CVT_EXCEPTION)[1:2] == (false, 1007)
    @test _n11_formal(ld) == ("type_error", "list")
    LK.PL_clear_exception(ld)
end

@testset "NEXT11 linkValG, linkValNoG (pl-fli.c:320-380)" begin
    gd, ld = _n11_engine()
    x = LK.PL_new_term_ref(ld)
    cell = LK._slot_new_var!(ld, x + 1)
    # a variable: the reference to its cell, through a chain of references too
    y = LK.PL_new_term_ref(ld)
    LK.PL_put_term(ld, y, x)
    for f in (LK.linkValG, LK.linkValNoG)
        @test f(ld, -(x + 1)) == LK.makeRefG(cell)
        @test f(ld, -(y + 1)) == LK.makeRefG(cell)
        @test f(ld, cell) == LK.makeRefG(cell)         # a global position, not a slot
    end
    c2 = LK.allocGlobalCells!(ld, 1)
    ld.gstack[c2] = LK.makeRefG(cell)
    for f in (LK.linkValG, LK.linkValNoG)
        @test f(ld, c2) == LK.makeRefG(cell)           # the walk goes through the cell reference
    end
    # an atom, a small integer, a compound: stored as the value they are (read back through a reference)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, _n11a("foo"))
    for f in (LK.linkValG, LK.linkValNoG)
        @test f(ld, -(t + 1)) == ld.slots[t + 1]
    end
    LK.PL_put_integer(ld, t, 5)
    r = LK.PL_new_term_ref(ld)
    for f in (LK.linkValG, LK.linkValNoG)
        c3 = LK.allocGlobalCells!(ld, 1)
        ld.gstack[c3] = f(ld, -(t + 1))
        ld.slots[r + 1] = LK.makeRefG(c3)
        @test LK.PL_get_integer(ld, r) == 5
    end
    l = _n11_list(ld, [1, 2])
    for f in (LK.linkValG, LK.linkValNoG)
        @test f(ld, -(l + 1)) == ld.slots[l + 1]
    end
end

@testset "NEXT11 bArgVar, bindConsVal (pl-fli.c:429, 1457)" begin
    gd, ld = _n11_engine()
    for f in (LK.bArgVar, LK.bindConsVal)
        # the target cell lies BELOW the variable's: the variable is bound to it, the target stays unbound
        to = LK.allocGlobalCells!(ld, 1)
        ld.gstack[to] = word0 = LK.word(0)
        x = LK.PL_new_term_ref(ld)
        c = LK._slot_new_var!(ld, x + 1)
        @assert to < c
        f(ld, to, x + 1)
        @test ld.gstack[to] == word0
        @test ld.gstack[c] == LK.makeRefG(to)
        @test LK.PL_is_variable(ld, x)
        # the target lies ABOVE the variable's: it holds a reference to the variable, which stays unbound
        z = LK.PL_new_term_ref(ld)
        cz = LK._slot_new_var!(ld, z + 1)
        to2 = LK.allocGlobalCells!(ld, 1)
        f(ld, to2, z + 1)
        @test ld.gstack[to2] == LK.makeRefG(cz)
        @test ld.gstack[cz] == word0
        # a variable reached through a reference: the cell at the end of the chain
        w = LK.PL_new_term_ref(ld)
        LK.PL_put_term(ld, w, z)
        to3 = LK.allocGlobalCells!(ld, 1)
        f(ld, to3, w + 1)
        @test ld.gstack[to3] == LK.makeRefG(cz)
        # a value: its word; read back through a reference
        t = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, t, _n11a("bar"))
        to4 = LK.allocGlobalCells!(ld, 1)
        f(ld, to4, t + 1)
        @test ld.gstack[to4] == ld.slots[t + 1]
        LK.PL_put_integer(ld, t, 9)
        to5 = LK.allocGlobalCells!(ld, 1)
        f(ld, to5, t + 1)
        r = LK.PL_new_term_ref(ld)
        ld.slots[r + 1] = LK.makeRefG(to5)
        @test LK.PL_get_integer(ld, r) == 9
    end
end

@testset "NEXT11 globalizeTermRef (pl-fli.c:579)" begin
    gd, ld = _n11_engine()
    t = LK.PL_new_term_ref(ld)
    # an unbound reference is a variable of the local stack: it moves to a new global cell (pl-fli.c:586-594)
    top, gtop = ld.lTop, ld.gTop
    @test LK.isVar(ld.slots[t + 1])
    @test LK.globalizeTermRef(ld, t) === true
    @test ld.lTop == top && ld.gTop == gtop + 1
    @test ld.slots[t + 1] == LK.makeRefG(ld.gTop) && LK.isVar(ld.gstack[ld.gTop])
    before = ld.slots[t + 1]                                        # a second call finds nothing to move
    @test LK.globalizeTermRef(ld, t) === true
    @test ld.slots[t + 1] == before && ld.gTop == gtop + 1
    LK.PL_put_atom(ld, t, _n11a("baz"))
    before = ld.slots[t + 1]
    @test LK.globalizeTermRef(ld, t) === true
    @test ld.slots[t + 1] == before
    # a handle outside the slot vector is no term reference (upstream: an out-of-range Word)
    @test_throws AssertionError LK.globalizeTermRef(ld, -1)
    @test_throws AssertionError LK.globalizeTermRef(ld, length(ld.slots))
end
