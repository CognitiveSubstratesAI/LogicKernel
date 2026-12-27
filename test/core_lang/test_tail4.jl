# ORIGINAL: TAIL4's rows — seven single-name constructs of swipl-devel 18168e629eab (the pin): pl-funct.c `FUNCTOR` (the macro, :297),
# pl-termwalk.c `ac_clearTermAgenda` (:151-157), pl-prof.c `prof_clear_environments` and `prof_clear_choicepoints` (:1444-1469),
# pl-tabling.c `sdg_init` (:9583-9598), pl-variant.c `add_node_buffer` (:140-149) and pl-rec.c `markAtomsRecord` (:1784-1797).
# The expected values are the C at the pin, hand-written: each is a file-local static, a macro or a hook of the atom GC that swipl
# 10.1.20 cannot be asked about from Prolog, so each testset names the lines it follows (the convention of test_locgap1.jl).
# test/core_lang/test_tail4.jl — on every term type:
#   * FUNCTOR: the pair `{ n, a }` in that order, equal to every entry of the generated `_BUILTIN_FUNCTORS`;
#   * ac_clearTermAgenda: the stack is drained and the current work is the BOTTOM node (the last `popSegStack`); an agenda with an
#     empty stack stays as it is;
#   * prof_clear_environments / prof_clear_choicepoints (white-box, on a live query's frames and choice points): the chain of
#     parents gets `FR_MARKED` and nothing else does, the result is the query the chain ends in, a marked frame stops the walk
#     with 0, and the choice-point walk marks the union of the chains of its frames; the model of the marked set is a plain walk
#     of `.parent` written in the test;
#   * sdg_init: the six atoms (text, order) and the four functors (name, arity) are made on the first call, a second call
#     changes nothing, and a record whose `dependency5` is already set is left alone (the C's `if ( !FUNCTOR_sdg_dependency5 )`);
#   * add_node_buffer: the node is appended, in order, and `vt_node_id` (the caller, `term_id` of the C; `var_id` is `LK.var_id`, tested in test_variant_cells.jl) numbers a new
#     location by it and a known location by the side vector;
#   * markAtomsRecord: the marking function is called on the record's atoms in the order of its code (`[]` as `ld.atom_nil_w`) and on
#     nothing else, exactly as `scanAtomsRecord`.
# NOT HERE: the `fr->prof_node = NULL` statement and the `LD->gc._local_frames` / `_choice_count` counters (no field, not kept:
# DIVERGES blocks); `clear_marked` of `ac_clearTermAgenda` (interface terms carry no mark).
# Mutation-tested by tools/mutants/TAIL4.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

@testset "FUNCTOR (pl-funct.c:297): the initialiser { n, a } of a builtin_functor" begin
    # UNVERIFIED on the kernel: gate decides
    @test LK.FUNCTOR(33, 2) == (33, 2)                          # the name first, the arity second
    @test LK.FUNCTOR(33, 2) != (2, 33)
    @test LK.FUNCTOR(10, 1) == (10, 1)
    @test LK.FUNCTOR(UInt32(40), Int8(2)) === (40, 2)           # a plain Int pair whatever the argument types
    @test length(LK._BUILTIN_FUNCTORS) > 300                    # the table is not empty: the next loop is not vacuous
    for e in LK._BUILTIN_FUNCTORS
        @test LK.FUNCTOR(e[1], e[2]) == e                       # every entry of pl-funct.ic is a FUNCTOR(name, arity)
    end
end

@testset "ac_clearTermAgenda (pl-termwalk.c:151-157): the stack is drained down to the bottom node" begin
    # UNVERIFIED on the kernel: gate decides
    t = _rf("f", _rf("g", _rs("a")), _rs("b"))
    a = LK.ac_initTermAgenda(t)
    w0 = a.work
    @test isempty(a.stack)
    LK.ac_clearTermAgenda(a)                                    # nothing pushed: the loop pops nothing
    @test isempty(a.stack)
    @test a.work === w0

    @test LK.ac_nextTermAgenda(a) === t                         # the root term itself
    LK.ac_pushTermAgenda(a, t)                                  # f(g(a), b): its arguments are next
    g = LK.ac_nextTermAgenda(a)
    @test nchildren(g) == 2                                     # g(a)
    LK.ac_pushTermAgenda(a, g)
    @test length(a.stack) == 2
    bottom = a.stack[1]                                         # the node pushed first: popped last by the loop
    @test a.work !== bottom
    LK.ac_clearTermAgenda(a)
    @test isempty(a.stack)                                      # while(popSegStack(...)) ran to the end
    @test a.work === bottom                                     # the last pop left its node in a->work
    @test LK.ac_nextTermAgenda(a) === nothing                   # the bottom node's work was used up before it was pushed aside
end

"The indexes of the frames flagged `FR_MARKED`."
_t4_marked(ld) = Set(i for i in 1:(ld.nframes) if (ld.frames[i].flags & LK.FR_MARKED) != 0)

"The parent chain of frame `fr`, `fr` first (plain Julia: no kernel walk)."
function _t4_chain(ld, fr::Int)
    out = Int[]
    while fr != 0
        push!(out, fr)
        fr = ld.frames[fr].parent
    end
    return out
end

@testset "prof_clear_environments / prof_clear_choicepoints (pl-prof.c:1444-1469): FR_MARKED along the parent chains" begin
    # UNVERIFIED on the kernel: gate decides
    clauses = Tuple{_R, Union{Nothing, _R}}[
        (_rf("n", _rf("p", _rg(Int64(1)), _rg(2.25))), nothing),
        (_rf("n", _rf("p", _rg(Int64(2)), _rg(3.25))), nothing),
        (_rf("n", _rf("p", _rg(Int64(3)), _rg(4.25))), nothing)
    ]
    db = _rdb(clauses)
    ld = db.ld
    ran = Ref(0)
    _rcall(
        db, _rf("n", _rv(90));
        at=(qid, k) -> begin
            k == 1 || return nothing
            ran[] += 1
            cl = 0                                              # a CHP_CLAUSE choice point: the alternatives of n/1
            ch = ld.BFR
            while ch != 0
                c = ld.choices[ch]
                (c.type == LK.CHP_CLAUSE && cl == 0) && (cl = ch)
                ch = c.parent
            end
            @test cl != 0
            fi = ld.choices[cl].frame
            chain = _t4_chain(ld, fi)
            @test length(chain) >= 2                            # n/1's frame has a parent: the query's top frame
            top = chain[end]
            @test ld.frames[top].parent == 0
            @test isempty(_t4_marked(ld))                       # nothing is marked before

            @test LK.prof_clear_environments(ld, 0) == 0        # if ( fr == NULL ) return NULL
            @test isempty(_t4_marked(ld))
            # the parent first: the walk reaches the top frame, marks the chain and returns its query
            p = ld.frames[fi].parent
            for i in chain
                ld.frames[i].prof_node = 7                      # any non-NULL node pointer
            end
            qf = LK.prof_clear_environments(ld, p)
            @test all(i -> ld.frames[i].prof_node == 0, _t4_chain(ld, p))  # fr->prof_node = NULL
            @test ld.frames[fi].prof_node == 7                  # the walk goes up, not down
            @test qf == LK.queryOfFrame(ld, top)
            @test qf != 0
            @test _t4_marked(ld) == Set(_t4_chain(ld, p))
            # the frame below the marked parent: it is marked, the walk stops at the marked frame and returns NULL
            @test LK.prof_clear_environments(ld, fi) == 0
            @test _t4_marked(ld) == Set(chain)
            @test ld.frames[fi].prof_node == 0
            @test LK.prof_clear_environments(ld, fi) == 0       # a marked frame: nothing changes
            @test _t4_marked(ld) == Set(chain)
            LK.unmark_stacks(ld, fi, ld.BFR, LK.FR_MARKED)
            @test isempty(_t4_marked(ld))

            # the choice points: the union of the chains of their frames, and nothing else
            model = Set{Int}()
            ch = ld.BFR
            while ch != 0
                union!(model, _t4_chain(ld, ld.choices[ch].frame))
                ch = ld.choices[ch].parent
            end
            @test fi in model
            @test top in model
            @test LK.prof_clear_choicepoints(ld, 0) === nothing  # for( ; ch; ...) with ch NULL
            @test isempty(_t4_marked(ld))
            @test LK.prof_clear_choicepoints(ld, ld.BFR) === nothing
            @test _t4_marked(ld) == model
            @test !isempty(_t4_marked(ld))
            LK.unmark_stacks(ld, fi, ld.BFR, LK.FR_MARKED)
            @test isempty(_t4_marked(ld))

            # prof_clear_stacks (pl-prof.c:1474-1491): the frames of `fi`'s chain and of the choice points, then the parent queries
            @test LK.prof_clear_stacks(ld, 0, ld.BFR) === nothing   # while(fr) with fr NULL
            @test isempty(_t4_marked(ld))
            @test LK.prof_clear_stacks(ld, fi, ld.BFR) === nothing
            @test issubset(Set(chain), _t4_marked(ld))
            @test issubset(model, _t4_marked(ld))
            if ld.queries[LK.queryOfFrame(ld, top)].parent == 0     # the outermost query: the walk ends there
                @test _t4_marked(ld) == union(Set(chain), model)
            end
            LK.unmark_stacks(ld, fi, ld.BFR, LK.FR_MARKED)
            @test isempty(_t4_marked(ld))

            # resetProfiler (pl-prof.c:1501-1502): the node pointers of the environment's and the choice points' frames are
            # cleared and the marks are taken off again
            @test ld.environment_frame != 0
            held = union(Set(_t4_chain(ld, ld.environment_frame)), model)
            for i in held
                ld.frames[i].prof_node = 7
            end
            @test LK.resetProfiler(ld) === true
            @test all(i -> ld.frames[i].prof_node == 0, held)
            @test isempty(_t4_marked(ld))
            return nothing
        end
    )
    @test ran[] == 1
end

@testset "the frames two choice points do not share, and a frame without a choice point (TAIL4-pc-next, TAIL4-ps-frame)" begin
    # with one goal the chain of the youngest choice point's frame holds every other frame of the walk; m(X, Y) :- n(X), n(Y) leaves a choice
    # point in each n/1, and neither frame is a parent of the other
    db = _rdb(
        Tuple{_R, Union{Nothing, _R}}[
            (_rf("n", _rs("a")), nothing),
            (_rf("n", _rs("b")), nothing),
            (_rf("m", _rv(1), _rv(2)), _rconj(_rf("n", _rv(1)), _rf("n", _rv(2))))
        ]
    )
    ld = db.ld
    ran = Ref(0)
    _rcall(
        db, _rf("m", _rv(90), _rv(91));
        at=(qid, k) -> begin
            k == 1 || return nothing
            ran[] += 1
            frs = Int[]                                         # the frames of the clause choice points, the youngest first
            ch = ld.BFR
            while ch != 0
                c = ld.choices[ch]
                c.type == LK.CHP_CLAUSE && push!(frs, c.frame)
                ch = c.parent
            end
            @test length(frs) >= 2
            young, old = frs[1], frs[2]
            @test !(old in _t4_chain(ld, young)) && !(young in _t4_chain(ld, old))
            @test isempty(_t4_marked(ld))
            LK.prof_clear_choicepoints(ld, ld.BFR)              # for( ; ch; ch = ch->parent)
            @test young in _t4_marked(ld)
            @test old in _t4_marked(ld)
            LK.unmark_stacks(ld, young, ld.BFR, LK.FR_MARKED)
            @test isempty(_t4_marked(ld))
            # prof_clear_stacks with no choice point (ch NULL): the chain of the frame is marked all the same
            LK.prof_clear_stacks(ld, old, 0)
            @test issubset(Set(_t4_chain(ld, old)), _t4_marked(ld))
            LK.unmark_stacks(ld, old, 0, LK.FR_MARKED)
            @test isempty(_t4_marked(ld))
            return nothing
        end
    )
    @test ran[] == 1
end

@testset "sdg_init (pl-tabling.c:9583-9598): the six atoms and four functors, once" begin
    # UNVERIFIED on the kernel: gate decides
    gd = LK.PL_global_data{_R}()
    ld = LK.PL_local_data{_R}(gd)
    st = LK.sdg_statics()
    @test length(st.atoms) == 6                                 # SDG_ATOMS
    @test all(==(0), st.atoms)
    @test st.scc3 == 0 && st.table5 == 0 && st.edge4 == 0 && st.dependency5 == 0   # zero-initialised statics
    aw(s) = LK._atom_word!(ld, _rs(s))

    LK.sdg_init(ld, st)
    names = ["null", "positive", "negative", "pending", "executing", "delays"]   # names[SDG_ATOMS] of pl-tabling.c:9585
    for (i, n) in enumerate(names)
        @test st.atoms[i] == aw(n)                              # sdg_atoms[i] = PL_new_atom(names[i]), in the enum's order
        @test String(sym_text(LK._atom_value(ld, st.atoms[i]))) == n
    end
    @test length(unique(st.atoms)) == 6
    @test LK.nameFunctor(ld.functors, st.scc3) == aw("scc") &&
        LK.arityFunctor(ld.functors, st.scc3) == 3
    @test LK.nameFunctor(ld.functors, st.table5) == aw("table") &&
        LK.arityFunctor(ld.functors, st.table5) == 5
    @test LK.nameFunctor(ld.functors, st.edge4) == aw("edge") &&
        LK.arityFunctor(ld.functors, st.edge4) == 4
    @test LK.nameFunctor(ld.functors, st.dependency5) == aw("dependency") &&
        LK.arityFunctor(ld.functors, st.dependency5) == 5
    @test length(unique([st.scc3, st.table5, st.edge4, st.dependency5])) == 4
    @test st.table5 == LK.lookupFunctorDef(ld.functors, aw("table"), 5)    # PL_new_functor: the table's own functor

    saved = (copy(st.atoms), st.scc3, st.table5, st.edge4, st.dependency5)
    LK.sdg_init(ld, st)                                         # the second call finds FUNCTOR_sdg_dependency5 set
    @test (st.atoms, st.scc3, st.table5, st.edge4, st.dependency5) == saved

    st2 = LK.sdg_statics()                                      # a record whose guard is already set is left alone
    st2.dependency5 = LK.word(7)
    LK.sdg_init(ld, st2)
    @test all(==(0), st2.atoms)
    @test st2.scc3 == 0 && st2.table5 == 0 && st2.edge4 == 0
    @test st2.dependency5 == 7
end

@testset "add_node_buffer (pl-variant.c:140-149) and its caller term_id (as vt_node_id)" begin
    # UNVERIFIED on the kernel: gate decides
    b = LK.vt_node[]
    n1 = LK.vt_node(5, UInt64(9), 1, 2)
    n2 = LK.vt_node(6, UInt64(10), 3, 4)
    @test LK.add_node_buffer(b, n1) === true
    @test b == [n1]
    @test LK.add_node_buffer(b, n2) === true
    @test b == [n1, n2]                                         # appended at the top, in order
    for i in 1:200                                              # growBuffer: the buffer grows past its first size
        @test LK.add_node_buffer(b, LK.vt_node(i, UInt64(i), 0, 0))
    end
    @test length(b) == 202 && b[1] == n1 && b[2] == n2 &&
        b[202] == LK.vt_node(200, UInt64(200), 0, 0)

    gd = LK.PL_global_data{_R}()
    ld = LK.PL_local_data{_R}(gd)
    @test isempty(ld.vt_nodes)
    @test LK.vt_node_id(ld, 12, UInt64(99)) == 1                # a new location: node 1 = {p, w, 0, 0}
    @test ld.vt_nodes == [LK.vt_node(12, UInt64(99), 0, 0)]
    @test LK.vt_node_id(ld, 12, UInt64(99)) == 1                # a known one: its number, no new node
    @test length(ld.vt_nodes) == 1
    @test LK.vt_node_id(ld, 13, UInt64(7)) == 2
    @test ld.vt_nodes[2] == LK.vt_node(13, UInt64(7), 0, 0)
    @test LK.vt_node_id(ld, 0, UInt64(5)) == 3                  # a slot (location 0) is never recorded: each call numbers it anew
    @test LK.vt_node_id(ld, 0, UInt64(5)) == 4
    @test length(ld.vt_nodes) == 4
end

"A record of the opcodes `ops` (each `(opcode, args...)`; an `Int` is a size, an `(:i, v)` a signed integer, else a word)."
function _t4_record(ops...)
    info = LK.compile_info{_R}(UInt8[], Int[], _R[], Tuple{Int, LK.word}[], 0, 0)
    for op in ops
        LK.addOpCode(info, op[1])
        for a in op[2:end]
            if a isa Tuple
                LK.addInt64(info, a[2])
            elseif a isa Int
                LK.addSizeInt(info, a)
            else
                LK.addWord(info, a)
            end
        end
    end
    return LK.record{_R}(0, 0, UInt32(0), info.code, _R[])
end

"The atoms `scanAtomsRecord` finds, in order."
function _scan_t4(ld, r)
    got = LK.word[]
    LK.scanAtomsRecord(ld, r, w -> push!(got, w))
    return got
end

@testset "markAtomsRecord (pl-rec.c:1784-1797): the marking function on the record's atoms, in order" begin
    # UNVERIFIED on the kernel: gate decides
    gd = LK.PL_global_data{_R}()
    ld = LK.PL_local_data{_R}(gd)
    aw(s) = LK._atom_word!(ld, _rs(s))
    a, b = aw("alpha"), aw("beta")
    f2 = LK.lookupFunctorDef(ld.functors, aw("f"), 2)
    marked = LK.word[]
    mark(w) = push!(marked, w)

    r = _t4_record((LK.PL_TYPE_ATOM, a))                        # the atom alone
    LK.markAtomsRecord(ld, r, mark)
    @test marked == [a]

    empty!(marked)
    r = _t4_record((LK.PL_TYPE_COMPOUND, f2), (LK.PL_TYPE_ATOM, b), (LK.PL_TYPE_NIL,))   # f(beta, [])
    @test LK.markAtomsRecord(ld, r, mark) === nothing
    @test marked == [b, ld.atom_nil_w]                          # the code's order, [] as ATOM_nil; the functor's name is no atom of the record
    @test marked == _scan_t4(ld, r)                             # scanAtomsRecord is the whole of it

    empty!(marked)
    r = _t4_record((LK.PL_TYPE_TAGGED_INTEGER, (:i, 5)))        # an integer: no atom
    LK.markAtomsRecord(ld, r, mark)
    @test isempty(marked)

    empty!(marked)
    r = _t4_record((LK.PL_TYPE_CONS,), (LK.PL_TYPE_ATOM, a), (LK.PL_TYPE_ATOM, a))   # '[|]'(alpha, alpha): the same atom twice
    LK.markAtomsRecord(ld, r, mark)
    @test marked == [a, a]                                      # one call per occurrence
end
