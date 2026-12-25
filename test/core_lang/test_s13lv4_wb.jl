# ORIGINAL: S13LV4 — the stack collector on trailed and referenced LOCAL variables (swipl-devel 18168e629eab, pl-gc.c: `tag_trail`,
# `untag_trail`, `sweep_trail`, `early_reset_vars` with its `top`, `mergeTrailedAssignments`, `mark_foreign_frame`,
# `early_reset_choicepoint`, `mark_local_variable`), and the checker's trail walk.
# test/core_lang/test_s13lv4_wb.jl — white-box, on every term type: no instruction makes an unbound slot yet, so the slots and the trail
# entries are made by hand and there is no swipl answer to compare with; each expected value is read off the C function named in its testset.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

_l4_atom(ld, n) = LK._atom_word!(ld, _rs(n))

"An engine with a foreign frame and `n` slots set to the word 0: `(ld, i)`, the slots are `i + 1` to `i + n`."
function _l4_engine(n::Int)
    ld = _rdb(Tuple{_R, Union{Nothing, _R}}[]).ld
    LK.PL_open_foreign_frame(ld)
    i = LK.PL_new_term_refs(ld, n)
    for k in 1:n
        ld.slots[i + k] = LK.word(0)
    end
    return ld, i
end

"The trail entry of slot `s`."
_l4_entry(s::Int) = LK._trail_addr(s, LK.TRAIL_LOCAL)

"Bind the unbound slot `s` to the atom `n`; returns the atom's word."
function _l4_bind!(ld, s::Int, n)
    w = _l4_atom(ld, n)
    LK._bind_const!(ld, -s, w)
    return w
end

"Assign the atom `n` to slot `s`, trailing the old value (a pair)."
function _l4_assign!(ld, s::Int, n)
    LK.TrailAssignment!(ld, -s)
    w = _l4_atom(ld, n)
    ld.slots[s] = w
    return w
end

@testset "_trail_loc: the location an entry names" begin
    @test LK._trail_loc(LK._trail_addr(7, LK.TRAIL_GLOBAL)) == 7
    @test LK._trail_loc(_l4_entry(7)) == -7
    @test LK._trail_loc(LK.tagTrailPtr(7)) == 7
    @test LK._trail_loc(LK.word(0)) == 0
end

@testset "tag_trail, untag_trail: a slot is STG_LOCAL and stays out of the relocation chains" begin
    ld, i = _l4_engine(2)
    g = LK.allocGlobalCells!(ld, 1)
    LK.PL_open_foreign_frame(ld)                                 # g is older than this frame: trailed
    n0 = length(ld.trail)
    _l4_bind!(ld, i + 1, :a)
    LK._bind_const!(ld, g, _l4_atom(ld, :b))
    _l4_assign!(ld, i + 1, :c)
    orig = copy(ld.trail)
    @test length(orig) == n0 + 4 && orig[n0 + 1] == orig[n0 + 3] == _l4_entry(i + 1)
    ts = LK.gc_trail_begin!(ld)
    LK.tag_trail(ld, ts)
    @test ld.trail[n0 + 1] == ld.trail[n0 + 3] == (UInt64(i + 1) << 8) | 0x10    # storage 2 at bits 3-4
    @test ld.trail[n0 + 2] == (UInt64(g) << 8) | 0x08
    @test ld.trail[n0 + 4] == (UInt64(LK.trailValP(orig[n0 + 4])) << 8) | 0x09
    @test filter(>(n0), LK.gc_trail_sweep_entries(ld, ts)) == [n0 + 4, n0 + 2]
    LK.untag_trail(ld, ts)
    @test ld.trail[1:(end - 1)] == orig
    LK.gc_trail_end!(ld, ts)
    @test ld.trail == orig
end

@testset "early_reset_vars, variables: at or above `top` dropped, below it reset unless marked" begin
    ld, i = _l4_engine(4)
    m = LK.Mark(ld)
    ws = [_l4_bind!(ld, i + k, n) for (k, n) in enumerate((:a, :b, :c, :d))]
    ld.slots[i + 1] = LK.set_marked(ld.slots[i + 1])
    st = LK.gc_mark_counts()
    te = LK.early_reset_vars(ld, st, m, -(i + 3), length(ld.trail))      # top = the third slot
    @test te == m.trailtop
    @test ld.trail[(te + 1):end] == [_l4_entry(i + 1), 0, 0, 0]
    @test ld.slots[(i + 1):(i + 4)] == [LK.set_marked(ws[1]), 0, ws[3], ws[4]]
    @test st.trailcells_deleted == 3
end

@testset "early_reset_vars, assignments: dropped, undone, or kept and merged" begin
    # at `top`: both entries go, the slot keeps the new value
    ld, i = _l4_engine(2)
    ld.slots[i + 1] = old = _l4_atom(ld, :old)
    m = LK.Mark(ld)
    new = _l4_assign!(ld, i + 1, :new)
    st = LK.gc_mark_counts()
    @test LK.early_reset_vars(ld, st, m, -(i + 1), length(ld.trail)) == m.trailtop
    @test ld.trail[(m.trailtop + 1):end] == [0, 0] && st.trailcells_deleted == 2
    @test ld.slots[i + 1] == new

    # below `top`, not marked: the old value is put back
    ld, i = _l4_engine(2)
    ld.slots[i + 1] = old = _l4_atom(ld, :old)
    m = LK.Mark(ld)
    _l4_assign!(ld, i + 1, :new)
    st = LK.gc_mark_counts()
    @test LK.early_reset_vars(ld, st, m, -(i + 2), length(ld.trail)) == m.trailtop
    @test ld.trail[(m.trailtop + 1):end] == [0, 0] && st.trailcells_deleted == 2
    @test ld.slots[i + 1] == old

    # marked, assigned twice: the first pair stays with its old value marked, the second is merged away
    ld, i = _l4_engine(2)
    ld.slots[i + 1] = old = _l4_atom(ld, :old)
    m = LK.Mark(ld)
    _l4_assign!(ld, i + 1, :new)
    newer = _l4_assign!(ld, i + 1, :newer)
    pair = ld.trail[(m.trailtop + 1):(m.trailtop + 2)]
    ld.slots[i + 1] = LK.set_marked(newer)
    st = LK.gc_mark_counts()
    @test LK.early_reset_vars(ld, st, m, -(i + 2), length(ld.trail)) == m.trailtop
    @test ld.trail[(m.trailtop + 1):end] == [pair[1], pair[2], 0, 0]
    @test st.trailcells_deleted == 2
    @test ld.gstack[LK.trailValP(pair[2])] == LK.set_marked(old)
    @test ld.slots[i + 1] == LK.set_marked(newer)                # no FIRST bit left behind
end

@testset "mark_foreign_frame: `top` is the frame itself" begin
    ld, i = _l4_engine(2)
    LK.PL_open_foreign_frame(ld)
    fi = ld.fli_context
    j = LK.PL_new_term_refs(ld, 1)
    ld.slots[j + 1] = LK.word(0)
    n0 = length(ld.trail)
    @test ld.fliframes[fi].mark.trailtop == n0
    a = _l4_bind!(ld, i + 1, :a)
    b = _l4_bind!(ld, i + 2, :b)
    c = _l4_bind!(ld, j + 1, :c)
    ld.slots[i + 1] = LK.set_marked(a)
    st = LK.gc_mark_counts()
    @test LK.mark_foreign_frame(ld, st, fi, length(ld.trail)) == n0
    @test ld.trail[(n0 + 1):end] == [_l4_entry(i + 1), 0, 0]
    @test ld.slots[i + 1] == LK.set_marked(a) && ld.slots[i + 2] == 0    # below the frame: kept, reset
    @test ld.slots[j + 1] == c                                   # a reference of the frame: only its entry goes
end

@testset "early_reset_choicepoint: `top` is above the arguments of a clause choice, else the choice itself" begin
    clauses = Tuple{_R, Union{Nothing, _R}}[
        (_rf("m", _rs("a"), _rs("d")), nothing), (_rf("m", _rs("b"), _rs("c")), nothing)
    ]
    db = _rdb(clauses)
    ld = db.ld
    ran = Ref(0)
    function look(chi, below::Int, at_top::Int)
        g, s, tr = copy(ld.gstack), copy(ld.slots), copy(ld.trail)
        w = _l4_atom(ld, :w)
        ld.slots[below] = w
        ld.slots[at_top] = w
        push!(ld.trail, _l4_entry(below), _l4_entry(at_top))
        n = length(ld.trail)
        ms = LK.mark_state(LK.vm_state())                        # flictx 0: no foreign frame is looked at
        ms.reset_entry = n
        LK.early_reset_choicepoint(ld, LK.gc_mark_counts(), ms, chi)
        @test ms.reset_entry == ld.choices[chi].mark.trailtop
        @test ld.trail[(n - 1):n] == [0, 0]
        @test ld.slots[below] == 0                               # reset
        @test ld.slots[at_top] == w                              # dropped only
        resize!(ld.trail, length(tr))
        copyto!(ld.trail, tr)
        copyto!(ld.gstack, g)
        copyto!(ld.slots, s)
        return nothing
    end
    ans = _rcall(
        db, _rf("m", _rv(90), _rv(91));
        at=(qid, k) -> begin
            k == 1 || return nothing
            cl, ct, ch = 0, 0, ld.BFR
            while ch != 0
                cl == 0 && ld.choices[ch].type == LK.CHP_CLAUSE && (cl = ch)
                ct == 0 && ld.choices[ch].type == LK.CHP_TOP && (ct = ch)
                ch = ld.choices[ch].parent
            end
            @test cl != 0 && ct != 0
            f = ld.frames[ld.choices[cl].frame]
            @test f.predicate.arity == 2
            sp = LK.argFrameP(f.base, 0)
            look(cl, sp + 2, sp + 3)                             # the last argument, the slot after it
            look(ct, ld.choices[ct].base, ld.choices[ct].base + 1)
            ran[] += 1
        end
    )
    @test length(ans) == 2 && ran[] == 1                         # the stacks were put back: the second clause still answers
end

@testset "mark_local_variable follows a reference to a slot" begin
    ld, i = _l4_engine(4)
    a = _l4_atom(ld, :a)
    g = LK.allocGlobalCells!(ld, 1)
    ld.gstack[g] = a
    ld.slots[i + 1] = r1 = LK.makeRefLok(i + 2)
    ld.slots[i + 2] = r2 = LK.makeRefG(g)
    ld.slots[i + 3] = r3 = LK.makeRefLok(i + 2)
    st = LK.gc_mark_counts()
    LK.mark_local_variable(ld, st, -(i + 1))
    @test ld.slots[(i + 1):(i + 4)] == [LK.set_marked(r1), LK.set_marked(r2), r3, 0]
    @test ld.gstack[g] == LK.set_marked(a)
    n = st.total_marked
    LK.mark_local_variable(ld, st, -(i + 3))                     # ends at a marked slot
    @test ld.slots[i + 3] == LK.set_marked(r3) && st.total_marked == n
    LK.mark_local_variable(ld, st, -(i + 4))                     # an unbound slot
    @test ld.slots[i + 4] == LK.set_marked(LK.word(0))
end

@testset "the checker accepts a trailed slot and refuses one outside the stack" begin
    bad(ld) = filter(v -> startswith(v, "[trail]"), LK.stack_violations(ld))
    ld, i = _l4_engine(1)
    _l4_bind!(ld, i + 1, :a)
    _l4_assign!(ld, i + 1, :b)
    @test isempty(bad(ld))
    push!(ld.trail, _l4_entry(length(ld.slots)))                 # above lTop, as after its frame has left
    @test isempty(bad(ld))
    ld.trail[end] = _l4_entry(length(ld.slots) + 1)
    @test length(bad(ld)) == 1
    ld.trail[end] = _l4_entry(0)
    @test length(bad(ld)) == 1
    pop!(ld.trail)
    # the saved value of a slot has no order against the slot's number, that of a cell has
    push!(ld.trail, _l4_entry(5), LK.tagTrailPtr(3))
    @test isempty(bad(ld))
    ld.trail[end - 1] = LK._trail_addr(5, LK.TRAIL_GLOBAL)
    @test length(bad(ld)) == 1
end

@testset "a whole collection keeps the entries of live slots, and Undo reads them afterwards" begin
    ld, i = _l4_engine(2)
    ld.slots[i + 2] = old = _l4_atom(ld, :old)
    fid = LK.PL_open_foreign_frame(ld)
    j = LK.PL_new_term_refs(ld, 1)
    ld.slots[j + 1] = LK.word(0)
    n0 = length(ld.trail)
    a = _l4_bind!(ld, i + 1, :a)
    c = _l4_bind!(ld, j + 1, :c)
    new = _l4_assign!(ld, i + 2, :new)
    @test length(ld.trail) == n0 + 4
    @test LK.garbageCollect(ld, Int(LK.GC_USER)) == LK.BOOLEX_TRUE
    n1 = ld.fliframes[ld.fli_context].mark.trailtop
    @test length(ld.trail) == n1 + 3                             # c's entry is gone
    @test ld.trail[n1 + 1] == _l4_entry(i + 1) && ld.trail[n1 + 2] == _l4_entry(i + 2)
    @test LK.isTrailVal(ld.trail[n1 + 3])
    @test ld.slots[[i + 1, i + 2, j + 1]] == [a, new, c]         # and no gc bit is left on a slot
    LK.PL_rewind_foreign_frame(ld, fid)
    @test ld.slots[i + 1] == 0 && ld.slots[i + 2] == old
end
