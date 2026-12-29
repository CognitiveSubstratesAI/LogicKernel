# ORIGINAL: LK-ONLY — the write barrier of the generational collector in pl-dict.c and pl-read.c, and a minor collection over
# boxes, attributed variables and the frozen bar, white box (S13TGTN).
# test/core_lang/test_s13tgtn_gengc_wb.jl
# The rule and the check are test_s13tgtm_gengc_wb.jl's: with everything allocated so far made old, a store of a pointer to a
# new cell leaves `gen_verify` nothing to report, and the cell is among the roots a minor collection starts from. Here: `resortDict`
# (pl-dict.c), whose sort moves a value to another old cell, `readValHandle` and `read_list_resume_elem` (pl-read.c). The reader's
# frames are driven by hand, since no program makes a collection fall between the allocation of a cell and its filling at will.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-dict.jl, src/pl-read.jl, src/pl-gcdriver.jl, src/pl-attvar.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _GN = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"An engine without a program, with a foreign frame for term references, whose bindings are not trailed (no choice point)."
function _gn_engine()
    gd = LK.PL_global_data{_GN}()
    ld = LK.PL_local_data{_GN}(gd)
    ld.GD = gd
    LK.ensureGlobalSpace(ld, 256)
    LK.PL_open_foreign_frame(ld)
    ld.mark_bar = 0
    return gd, ld
end

_gn_atom(ld, name) = LK._atom_word!(ld, LK.mk_sym(_GN, name))
_gn_functor(ld, name, n) = LK.lookupFunctorDef(ld.functors, _gn_atom(ld, name), n)
_gn_word(p) = LK.consPtr(p, LK.TAG_COMPOUND | LK.STG_GLOBAL)

"The word of a new compound `name/n` with unbound arguments."
_gn_new(ld, name=:g, n=1) = _gn_word(LK._alloc_compound!(ld, _gn_functor(ld, name, n), n))

"Make every cell old, as the end of a collection does."
function _gn_promote!(ld)
    LK.gen_forget(ld)
    ld.gen_bar = ld.gTop
    return nothing
end

"The barrier's rule for the cells `ps`, each holding a pointer to a new cell now."
function _gn_covered(ld, ps...)
    LK.gen_young_base!(ld, ld.gen_bar)
    try
        LK.gen_scan_roots(ld, true)
        return issubset(ps, ld.gc.gen_roots) && isempty(LK.gen_verify(ld))
    finally
        LK.gen_young_base!(ld, 0)
        empty!(ld.gc.gen_roots)
    end
end

"The position of a new dict `_{2: v1, 1: v2}`, whose keys are not in order."
function _gn_dict(ld, v1, v2)
    d = LK._alloc_compound!(ld, LK.dict_functor(ld, 2), 5)
    ld.gstack[d + 2] = v1
    ld.gstack[d + 3] = LK.consInt(2)
    ld.gstack[d + 4] = v2
    ld.gstack[d + 5] = LK.consInt(1)
    return d
end
_gn_pairs(ld, d) = ld.gstack[(d + 2):(d + 5)]

@testset "resortDict: a new value that the sort moves to another old cell" begin
    _, ld = _gn_engine()
    seven, one, two = LK.consInt(7), LK.consInt(1), LK.consInt(2)
    d = _gn_dict(ld, seven, seven)
    _gn_promote!(ld)
    w = _gn_new(ld)
    LK.gen_assign(ld, d + 2, w)
    @test _gn_covered(ld, d + 2)
    LK.resortDict(ld, d)
    @test _gn_pairs(ld, d) == [seven, one, w, two]      # 1:7, 2:w
    @test _gn_covered(ld, d + 4)                        # remembered at d + 2 alone, the store would be lost
    n = ld.gc.remembered.count
    LK.resortDict(ld, d)                                # in order now: nothing is written, nothing remembered
    @test ld.gc.remembered.count == n && _gn_pairs(ld, d) == [seven, one, w, two]

    y = _gn_dict(ld, w, seven)                          # a new dict needs no entry
    LK.resortDict(ld, y)
    @test _gn_pairs(ld, y) == [seven, one, w, two]
    @test ld.gc.remembered.count == n
end

@testset "resortDictsInTerm: an old dict inside an old term" begin
    _, ld = _gn_engine()
    d = _gn_dict(ld, LK.consInt(7), LK.consInt(8))
    t = LK.PL_new_term_ref(ld)
    f = _gn_new(ld, :f, 2)
    ld.gstack[LK.valPtr(f) + 1] = _gn_word(d)
    ld.gstack[LK.valPtr(f) + 2] = LK.consInt(0)
    ld.slots[t + 1] = f
    _gn_promote!(ld)
    w = _gn_new(ld)
    LK.gen_assign(ld, d + 2, w)
    LK.resortDictsInTerm(ld, t)
    @test ld.gstack[d + 4] == w && _gn_covered(ld, d + 4)
end

"Read data over `text`, its raw text read, as `read_term` begins; the stream is closed by the caller."
function _gn_read(gd, ld, text::String)
    bytes = Vector{UInt8}(codeunits(text))
    s = LK.Sopen_string(bytes, length(bytes), "r")
    s.encoding = LK.ENC_UTF8
    rd = LK.init_read_data(gd, ld, s)
    ok, e = LK.raw_read(rd)
    @test ok
    rd.end_ = e
    rd.here = rd.base
    return rd, s
end

@testset "readValHandle: a value and a variable met before, into an old cell" begin
    gd, ld = _gn_engine()
    rd, s = _gn_read(gd, ld, "f(X).")
    a = LK.valPtr(_gn_new(ld, :f, 2))
    h1, h2, h3 = LK.alloc_term(rd), LK.alloc_term(rd), LK.alloc_term(rd)
    v = LK.variable(UInt8[0x58], 1, 0, 1, 0, LK.consVarInfo(0), false)     # `X`
    push!(rd.vt.var_buffer, v)
    _gn_promote!(ld)

    w = _gn_new(ld)
    LK._setHandle_w!(h1, w, rd)                         # plain value
    LK.readValHandle!(h1, a + 1, rd)
    @test ld.gstack[a + 1] == w && ld.slots[h1 + 1] == LK.word(0)
    @test _gn_covered(ld, a + 1)

    LK._setHandle_w!(h2, v.signature, rd)               # the variable's first occurrence is a new cell
    x = LK.valPtr(w) + 1
    LK.readValHandle!(h2, x, rd)
    @test v.variable != 0 && ld.slots[v.variable + 1] == LK.makeRefG(x)
    LK._setHandle_w!(h3, v.signature, rd)               # reference to existing var
    LK.readValHandle!(h3, a + 2, rd)
    @test ld.gstack[a + 2] == LK.makeRefG(x)
    @test _gn_covered(ld, a + 1, a + 2)
    LK.Sclose(s)
end

"A frame of the given kind, as `complex_term` pushes it."
function _gn_frame(rd, kind::LK.pf_kind)
    return LK.pframe{_GN}(
        nothing, 0, 0, LK.cterm_state{_GN}(rd, 0, 0, 0, 0), LK.op_entry{_GN}(), 0, 0,
        kind, LK.AF_OPERAND, LK.REDUCE_LEFT,
        0, nothing, 0,                  # compound
        0, 0, nothing, 0,               # blob
        0, 0,                           # list
        nothing, 0, 0, "",              # bracket
        0, 0,                           # dict
        0, 0, 0                         # qq
    )
end

@testset "read_list_resume_elem: the tail of an old list cell becomes a new one" begin
    gd, ld = _gn_engine()
    rd, s = _gn_read(gd, ld, "[a,b].")
    f = _gn_frame(rd, LK.PF_LIST_ELEM)
    req = LK.ct_request(nothing, 1200, 0)
    a, b = _gn_atom(ld, :a), _gn_atom(ld, :b)
    @test LK.read_list_start(f, LK.get_token(false, rd), req, rd) == LK.CTR_SUB    # [
    first_cell = LK.unRef(ld.slots[f.list_tail + 1])
    @test LK.get_token(false, rd) !== nothing                                       # a
    LK._setHandle_w!(LK.alloc_term(rd), a, rd)
    _gn_promote!(ld)
    @test LK.read_list_resume_elem(f, req, rd) == LK.CTR_SUB                        # ,
    l1 = LK.valPtr(ld.gstack[first_cell])
    @test l1 > ld.gen_bar && ld.gstack[l1] == ld.functor_dot2 && ld.gstack[l1 + 1] == a
    @test _gn_covered(ld, first_cell)
    @test LK.unRef(ld.slots[f.list_tail + 1]) == l1 + 2

    @test LK.get_token(false, rd) !== nothing                                       # b
    LK._setHandle_w!(LK.alloc_term(rd), b, rd)
    _gn_promote!(ld)                                    # as if a collection came between the two elements
    @test LK.read_list_resume_elem(f, req, rd) == 1                                 # ]
    l2 = LK.valPtr(ld.gstack[l1 + 2])
    @test l2 > ld.gen_bar && ld.gstack[l2 + 1] == b && ld.gstack[l2 + 2] == ld.atom_nil_w
    @test _gn_covered(ld, l1 + 2)
    LK.Sclose(s)
end

"An engine that collects by generations, and a term reference to an old `f/n`."
function _gn_old(n)
    _, ld = _gn_engine()
    LK.setPrologFlagMask!(ld, LK.PLFLAG_GC_GENERATIONAL)
    t = LK.PL_new_term_ref(ld)
    ld.slots[t + 1] = _gn_new(ld, :f, n)
    LK.garbageCollect(ld, Int(LK.GC_USER))              # a major one
    ld.mark_bar = 0
    return ld, t, LK.valPtr(ld.slots[t + 1])
end

@testset "a minor collection keeps the boxes an old term refers to" begin
    ld, t, a = _gn_old(3)
    vals = (2.5, "a string", big(2)^70)
    for (i, x) in enumerate(vals)
        LK.allocGlobalCells!(ld, 20)                    # garbage, and a box nobody refers to
        LK._word_of!(ld, LK.mk_gnd(_GN, 100.5 + i))
        LK._bind_const!(ld, a + i, LK._word_of!(ld, LK.mk_gnd(_GN, x)))
    end
    top = ld.gTop
    LK.garbageCollect(ld, Int(LK.GC_GLOBAL_OVERFLOW))
    @test ld.gc.minor_count == 1 && ld.gTop < top - 59
    @test LK.valPtr(ld.slots[t + 1]) == a && ld.gen_bar == ld.gTop
    u, v = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    for (i, x) in enumerate(vals)
        @test LK._PL_get_arg(ld, i, t, u)
        ld.slots[v + 1] = LK._word_of!(ld, LK.mk_gnd(_GN, x))
        @test LK.PL_compare(ld, u, v) == 0
    end
    @test LK.gen_check_no_marks(ld) == 0
end

@testset "a minor collection keeps an attributed variable and its value" begin
    ld, t, a = _gn_old(1)
    name = _gn_atom(ld, :s13tgtn)
    LK.allocGlobalCells!(ld, 20)
    g = _gn_new(ld, :g, 1)
    ld.gstack[LK.valPtr(g) + 1] = LK.consInt(42)
    c = LK.allocGlobalCells!(ld, 1)
    ld.gstack[c] = g
    LK.put_new_attvar(ld, a + 1, name, LK._deref_loc(ld, c))
    LK.allocGlobalCells!(ld, 20)
    LK.garbageCollect(ld, Int(LK.GC_GLOBAL_OVERFLOW))
    @test ld.gc.minor_count == 1 && LK.valPtr(ld.slots[t + 1]) == a
    av = LK.unRef(ld.gstack[a + 1])
    @test LK.isAttVar(ld.gstack[av])
    found, vp = LK.find_attr(ld, av, name)
    @test found
    _, w, _ = LK._deref_loc(ld, vp)
    @test ld.gstack[LK.valPtr(w)] == _gn_functor(ld, :g, 1)
    @test ld.gstack[LK.valPtr(w) + 1] == LK.consInt(42)
    @test LK.gen_check_no_marks(ld) == 0
end

# While the argument stack points into the global stack the survivors of a minor collection stay young (`vm.global_argp`), so
# what refers to them from an old cell must be remembered again: the roots themselves, and the values a trail entry may put back.
@testset "survivors that stay young: the roots are remembered again" begin
    for keep in (true, false)
        _, ld = _gn_engine()
        a = LK.valPtr(_gn_new(ld, :f, 2))
        ld.gstack[a + 2] = LK.consInt(0)
        _gn_promote!(ld)
        w = _gn_new(ld)
        LK.gen_assign(ld, a + 1, w)
        LK.gen_young_base!(ld, ld.gen_bar)
        fid = LK.gen_roots_to_term_refs(ld)
        @test fid != 0 && ld.gc.gen_roots == [a + 1]
        LK.gen_forget(ld)
        LK.gen_term_refs_to_roots(ld, fid, keep)
        LK.gen_young_base!(ld, 0)
        @test ld.gstack[a + 1] == w && isempty(ld.gc.gen_roots)
        r = ld.gc.remembered
        @test (keep, r.addrs[1:(r.count)]) == (keep, keep ? [a + 1] : Int[])
    end
end

@testset "survivors that stay young: a saved value of the trail is remembered" begin
    _, ld = _gn_engine()
    a = LK.valPtr(_gn_new(ld, :f, 2))
    ld.gstack[a + 1] = ld.gstack[a + 2] = LK.consInt(0)
    _gn_promote!(ld)
    LK.gen_assign(ld, a + 1, _gn_new(ld))
    ld.mark_bar = a + 2                                 # as if a choice point were newer than f/2
    for i in 1:2                                        # the first cell's saved value is a new term, the second's is 0
        LK.TrailAssignment!(ld, a + i)
        ld.gstack[a + i] = LK.consInt(1)
    end
    LK.gen_forget(ld)
    LK.gen_young_base!(ld, ld.gen_bar)
    LK.gen_remember_trailed_assignments(ld)
    LK.gen_young_base!(ld, 0)
    r = ld.gc.remembered
    @test r.addrs[1:(r.count)] == [a + 1]
end

# `frozen_bar` is a height, swept as the global top of a mark (src/pl-gcsweep.jl sweep_global_mark): one in the old generation
# stays, one above it becomes the highest live cell at or below it, and the top of the old generation when no new cell below it lives.
@testset "a minor collection and the frozen bar: $name" for (name, bar, want) in (
    ("below the top of the old generation", (top, g) -> top - 1, (top, n) -> top - 1),
    ("at its top", (top, g) -> top, (top, n) -> top),
    ("in garbage, no live new cell below", (top, g) -> g - 5, (top, n) -> top),
    ("at the end of a live new term", (top, g) -> g + 1, (top, n) -> n + 1),
    ("in garbage above it", (top, g) -> g + 20, (top, n) -> n + 1)
)
    ld, t, a = _gn_old(1)
    top = ld.gTop
    LK.allocGlobalCells!(ld, 40)                        # garbage below the new compound
    w = _gn_new(ld)
    g = LK.valPtr(w)
    ld.gstack[g + 1] = LK.consInt(42)
    LK._bind_const!(ld, a + 1, w)
    LK.allocGlobalCells!(ld, 40)
    ld.frozen_bar = bar(top, g)
    LK.garbageCollect(ld, Int(LK.GC_GLOBAL_OVERFLOW))
    @test ld.gc.minor_count == 1
    n = LK.valPtr(ld.gstack[a + 1])
    @test top < n < g
    @test ld.gstack[n] == _gn_functor(ld, :g, 1) && ld.gstack[n + 1] == LK.consInt(42)
    @test ld.frozen_bar == want(top, n)
    @test LK.gen_check_no_marks(ld) == 0
end
