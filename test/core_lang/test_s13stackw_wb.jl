# ORIGINAL: S13STACKW — white-box test of the atom GC's scan of the stacks of an engine that runs, on every term type (src/pl-gcdriver.jl).
#   * no way into the value table or a cell's side value puts a symbol or a blob there: a stack has its atom word, which the scan finds;
#   * the stack check names an entry that breaks the rule;
#   * a scan goes on beside an engine that pushes, pops and stores (pl-gc.c:5746-5870: the scanned thread is not stopped).
# A mark bit is no answer of swipl, so the expected values are read from the C code at the pin 18168e629eab.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the atom GC's scan of running stacks: src/pl-gcdriver.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _SW_BLOB = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "s13stackw_blob")

_sw_ld() = LK.PL_local_data{_SW}(LK.PL_global_data{_SW}())
_sw_ap(ld, w) = LK.fetchAtomArray(ld.atoms, LK.indexAtom(w))

"A new blob of the engine's atom table: its atom word and its term."
function _sw_blob(ld, s::String)
    reg = LK.PL_register_blob_type(ld.atoms, _SW_BLOB)
    w, _ = LK.lookupBlob(ld.atoms, Vector{UInt8}(codeunits(s)), ncodeunits(s), _SW_BLOB)
    return w, LK.mk_blob(_SW, w, :s13stackw_blob, reg.rank)
end

"Whether `mark(ld)` marks the atom of the word `w`; its mark is cleared before."
function _sw_marked(mark, ld, w)::Bool
    LK.unmarkAtoms(ld.atoms)
    mark(ld)
    return LK.ATOM_IS_MARKED(@atomic _sw_ap(ld, w).references)
end

"Whether every value-table entry, and every side value a cell uses, is a grounded value."
_sw_grounded(ld)::Bool =
    all(v -> LK.kind(v) === LK.GND, ld.vtable) && all(
        i -> ld.slots[i] != LK.SLOT_VALUE || LK.kind(ld.slot_values[i]) === LK.GND,
        1:(ld.lTop)
    )

@testset "a blob goes on a stack as its atom word, not as a value" begin
    ld = _sw_ld()
    w, b = _sw_blob(ld, "in a slot")
    n, inner = _sw_blob(ld, "in a compound")
    @test LK.indexAtom(w) >= ld.atoms.builtin && LK.indexAtom(n) >= ld.atoms.builtin
    nv = length(ld.vtable)
    t = LK.PL_new_term_ref(ld)
    @test !_sw_marked(LK.markAtomsOnLocalStack, ld, w)
    LK._slot_store!(ld, t + 1, b)
    @test ld.slots[t + 1] == w
    @test _sw_marked(LK.markAtomsOnLocalStack, ld, w)
    @test length(ld.vtable) == nv

    u = LK.PL_new_term_ref(ld)
    f = lk_sym(_SW, :f)
    @test !_sw_marked(LK.markAtomsOnGlobalStack, ld, n)
    LK._slot_store!(
        ld, u + 1, LK.mk_expr(_SW, _SW[f, lk_gnd(_SW, 1.5), LK.mk_expr(_SW, _SW[f, inner])])
    )
    @test _sw_marked(LK.markAtomsOnGlobalStack, ld, n)
    @test length(ld.vtable) == nv + 1                               # the float
    @test _sw_grounded(ld)

    r = LK.compileTermToHeap(ld, u, LK.R_NOLOCK)                    # the way of a record and its copy
    out = LK.PL_new_term_ref(ld)
    @test LK.copyRecordToGlobal(ld, out, r)
    @test length(ld.vtable) == nv + 2
    @test _sw_grounded(ld)
    @test isempty(LK.stack_violations(ld))
end

@testset "a cell older than the foreign frame: a blob is its word, a float the side value" begin
    ld = _sw_ld()
    w, b = _sw_blob(ld, "in an older cell")
    t = LK.PL_new_term_ref(ld)
    u = LK.PL_new_term_ref(ld)
    fid = LK.PL_open_foreign_frame(ld)
    LK._slot_store!(ld, t + 1, b)
    LK._slot_store!(ld, u + 1, lk_gnd(_SW, 4.75))
    @test ld.slots[t + 1] == w
    @test ld.slots[u + 1] == LK.SLOT_VALUE
    @test _sw_grounded(ld)
    @test _sw_marked(LK.markAtomsOnLocalStack, ld, w)
    LK.PL_discard_foreign_frame(ld, fid)
end

@testset "the stack check names a value that is not grounded" begin
    ld = _sw_ld()
    _, b = _sw_blob(ld, "out of place")
    @test isempty(LK.stack_violations(ld))
    LK._vword!(ld, b)
    @test any(contains("vtable["), LK.stack_violations(ld))
    ld = _sw_ld()
    _, b = _sw_blob(ld, "out of place")
    t = LK.PL_new_term_ref(ld)
    lk_side_value!(ld, t + 1, b)
    @test any(contains("slot_values["), LK.stack_violations(ld))
end

# With one Julia thread the scans run before or after the pushes, not beside them: the case then shows only that both work.
@testset "a scan beside an engine that pushes, pops and stores" begin
    ld = _sw_ld()
    w, b = _sw_blob(ld, "kept")
    t = LK.PL_new_term_ref(ld)
    LK._slot_store!(ld, t + 1, b)
    ap = _sw_ap(ld, w)
    values = _SW[lk_gnd(_SW, "s13stackw"), lk_gnd(_SW, 2.5), lk_gnd(_SW, big(2)^80)]
    done = Threads.Atomic{Bool}(false)
    scans = Threads.@spawn begin
        n = missed = 0
        while true
            last = done[]
            @lock ld.scan_lock begin
                @atomic ap.references &= ~LK.ATOM_MARKED_REFERENCE
                LK.markAtomsOnLocalStack(ld)
                LK.markAtomsOnReadTerms(ld)
                LK.markAtomsOnGlobalStack(ld)
                missed += !LK.ATOM_IS_MARKED(@atomic ap.references)
            end
            n += 1
            last && break
            yield()
        end
        (n, missed)
    end
    try
        for round in 1:300
            fid = LK.PL_open_foreign_frame(ld)
            for i in 1:50
                s = LK.PL_new_term_ref(ld)
                LK._slot_store!(ld, s + 1, values[mod1(i, 3)])
                LK._slot_store!(ld, t + 1, b)
            end
            LK.PL_discard_foreign_frame(ld, fid)
            round % 50 == 0 && yield()
        end
    finally
        done[] = true
    end
    n, missed = fetch(scans)
    @test n >= 1
    @test missed == 0
    @test isempty(LK.stack_violations(ld))
end

# S13UPROWS2. Upstream writes a frame, a choice point and a foreign frame over the words of an older call; here they are records and the words stay.
@testset "garbage_collect_atoms/0: words of an older call under a record's header or above lTop keep no atom" begin
    ld = _sw_ld()
    w, b = _sw_blob(ld, "left by an older call")
    k, c = _sw_blob(ld, "in a cell")
    t = LK.PL_new_term_ref(ld)
    LK._slot_store!(ld, t + 1, c)
    # whether the scan finds the atom `w` with its word at the position `p`, before and after the clearing
    function found(p::Int)::Tuple{Bool, Bool}
        ld.slots[p + 1] = w
        before = _sw_marked(LK.markAtomsOnLocalStack, ld, w)
        LK._clear_unread_words!(ld)
        after = _sw_marked(LK.markAtomsOnLocalStack, ld, w)
        ld.slots[p + 1] = LK.word(0)
        return before, after
    end
    fr = LK.pushFrame!(ld, ld.lTop)
    p1 = ld.frames[fr].base
    ld.lTop = p1 + LK.SIZEOF_LOCALFRAME
    ch = LK.pushChoice!(ld, ld.lTop)
    p2 = ld.choices[ch].base
    ld.lTop = p2 + LK.SIZEOF_CHOICE
    fid = LK.PL_open_foreign_frame(ld)
    p3 = Int(fid)
    @test found(p1) == (true, false)
    @test found(p1 + LK.SIZEOF_LOCALFRAME - 1) == (true, false)
    @test found(p2) == (true, false)
    @test found(p2 + LK.SIZEOF_CHOICE - 1) == (true, false)
    @test found(p3) == (true, false)
    @test found(p3 + LK.SIZEOF_FLIFRAME - 1) == (true, false)
    @test found(ld.lTop) == (true, false)
    @test found(ld.lTop + LK.AGC_LOCAL_MARGIN - 1) == (true, false)
    # a cell below lTop is in use: it stays, in the older frame and in the new one
    u = LK.PL_new_term_ref(ld)
    LK._slot_store!(ld, u + 1, b)
    LK._clear_unread_words!(ld)
    @test ld.slots[t + 1] == k && ld.slots[u + 1] == w
    @test _sw_marked(LK.markAtomsOnLocalStack, ld, w)
    @test _sw_marked(LK.markAtomsOnLocalStack, ld, k)
end

# S13UPROWS12. The C writes `struct queryFrame` (pl-incl.h) over the words; here a query is a record too, with 47 positions.
@testset "words of an older call under the record of an open query keep no atom" begin
    ld = _sw_ld()
    w, b = _sw_blob(ld, "left by an older call")
    @test LK.ensureLocalSpace(ld, LK.SIZEOF_QUERYFRAME + LK.MAXARITY)
    qf = LK.pushQuery!(ld, ld.lTop)
    base = ld.queries[qf].base
    ld.lTop = base + LK.SIZEOF_QUERYFRAME + 1                       # the query and one argument
    for p in (base, base + LK.QF_CHOICE - 1, base + LK.QF_SAVED_ENVIRONMENT)
        ld.slots[p + 1] = w
        @test _sw_marked(LK.markAtomsOnLocalStack, ld, w)
        LK._clear_unread_words!(ld)
        @test !_sw_marked(LK.markAtomsOnLocalStack, ld, w)
    end
    LK._slot_store!(ld, base + LK.SIZEOF_QUERYFRAME + 1, b)         # the argument is in use
    LK._clear_unread_words!(ld)
    @test _sw_marked(LK.markAtomsOnLocalStack, ld, w)
end

# S13TGTHOLD3. The C builds the clause of a meta-called goal on the local stack, above the variables of its frame (pl-comp.c compileClause), over the
# words of an older call; here the clause is a record. tests/GC/test_local_blobs.pl local_streams:no_local_close needs it: the frame of forall/2's goal.
@testset "words of an older call under the clause of a meta-called goal keep no atom" begin
    ld = _sw_ld()
    w, _ = _sw_blob(ld, "left by an older call")
    k, c = _sw_blob(ld, "in the goal")
    t = LK.PL_new_term_ref(ld)
    LK._slot_store!(ld, t + 1, LK.mk_expr(_SW, _SW[lk_sym(_SW, :s13stackw_g), c]))
    @test LK.ensureLocalSpace(ld, 2_000)                            # so that the compiler moves no stack
    base = ld.lTop
    for i in (base + 1):(base + 200)
        ld.slots[i] = w
    end
    cl = LK.compileGoalClause(ld.GD, ld, -(t + 1), LK.MODULE_user(ld.GD), base)
    @test cl isa LK.Clause{_SW}
    from = LK.argFrameP(base, Int(cl.prolog_vars)) + 1
    to = LK.argFrameP(base, Int(cl.variables))
    @test to - from + 1 == LK.SIZEOF_CREF_CLAUSE + LK.sizeofClause(length(cl.codes))
    @test !(w in ld.slots[from:to])
    @test k in ld.slots[from:to]                                    # the goal's own atom is found there
    @test ld.slots[to + 1] == w
    # a goal with a variable: its first word of the clause is one nothing but the clearing writes
    LK._slot_store!(ld, t + 1, c)
    goal = LK.mk_expr(
        _SW, _SW[lk_sym(_SW, :s13stackw_g), mk_var(_SW, LK.fresh_var_keys!(1))]
    )
    LK.putSlotValue!(ld, t + 1, goal, LK.PutVarMap())
    base = ld.lTop
    for i in (base + 1):(base + 200)
        ld.slots[i] = w
    end
    cl = LK.compileGoalClause(ld.GD, ld, -(t + 1), LK.MODULE_user(ld.GD), base)
    from = LK.argFrameP(base, Int(cl.prolog_vars)) + 1
    @test !(w in ld.slots[from:LK.argFrameP(base, Int(cl.variables))])
end
