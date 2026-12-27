# ORIGINAL: white-box cases of atom GC's marks of the stacks (src/pl-gcdriver.jl, S13AGM1); upstream has no unit test of them.
# test/core_lang/test_s13agm1_swipl.jl — S13AGM1: markAtomsOnGlobalStack, markAtomsOnLocalStack, markAtomsOnStacks (pl-gc.c:5740-5870).
#   * the functions are C functions with no swipl predicate and no collection runs them yet: each case reads the mark bit
#     (`ATOM_MARKED_REFERENCE`) of the atom table, and the expected values are written from the C at the pin 18168e629eab;
#   * every case puts a new atom in ONE place and asks which atoms are marked beside those marked before it was put there;
#   * UNVERIFIED on the kernel: gate decides (written without a Julia run).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _M1T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_m1_bytes(s::String) = Vector{UInt8}(codeunits(s))
_m1_ld() = LK.PL_local_data{_M1T}(LK.PL_global_data{_M1T}())
_m1_atom(ld, s::String)::UInt64 = LK.lookupAtom(ld.atoms, _m1_bytes(s))

"The words of the atoms `mark(ld)` marks, every mark cleared before."
function _m1_marked(mark, ld)::Set{UInt64}
    at = ld.atoms
    LK.unmarkAtoms(at)
    @test mark(ld) === nothing
    found = Set{UInt64}()
    for i in (at.builtin):((@atomic at.highest) - 1)
        a = LK.fetchAtomArray(at, i)
        if LK.ATOM_IS_VALID(@atomic a.references) && LK.ATOM_IS_MARKED(@atomic a.references)
            push!(found, a.atom)
        end
    end
    return found
end

"Push `w` as a new cell of the global stack; its position."
function _m1_push!(ld, w::UInt64)::Int
    p = LK.allocGlobalCells!(ld, 1)
    ld.gstack[p] = w
    return p
end

@testset "markAtomsOnGlobalStack: an atom in a cell, up to gTop (pl-gc.c:5783-5789)" begin
    ld = _m1_ld()
    g0 = _m1_marked(LK.markAtomsOnGlobalStack, ld)
    l0 = _m1_marked(LK.markAtomsOnLocalStack, ld)
    w = _m1_atom(ld, "agm1_global")
    top = _m1_atom(ld, "agm1_top")
    above = _m1_atom(ld, "agm1_above")
    named = _m1_atom(ld, "agm1_functor_name")
    @test _m1_marked(LK.markAtomsOnGlobalStack, ld) == g0           # no stack names them yet
    _m1_push!(ld, w)
    _m1_push!(ld, named | LK.STG_GLOBAL)                            # a functor word is no atom: isAtom()
    _m1_push!(ld, top)
    p = _m1_push!(ld, above)
    ld.gTop = p - 1                                                 # current < gtop
    @test _m1_marked(LK.markAtomsOnGlobalStack, ld) == union(g0, [w, top])
    @test _m1_marked(LK.markAtomsOnLocalStack, ld) == l0
    @test _m1_marked(LK.markAtomsOnStacks, ld) == union(g0, l0, [w, top])
end

@testset "markAtomsOnLocalStack: a term reference and a frame argument above lTop (pl-gc.c:5804-5822)" begin
    ld = _m1_ld()
    l0 = _m1_marked(LK.markAtomsOnLocalStack, ld)
    g0 = _m1_marked(LK.markAtomsOnGlobalStack, ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, lk_sym(_M1T, :agm1_term_ref))
    r = _m1_atom(ld, "agm1_term_ref")
    @test _m1_marked(LK.markAtomsOnLocalStack, ld) == union(l0, [r])

    # the header of a frame and the arguments of the largest one, in words
    @test LK.AGC_LOCAL_MARGIN == LK.SIZEOF_LOCALFRAME + LK.MAXARITY
    @test ld.lMax - ld.lTop > LK.AGC_LOCAL_MARGIN + 1
    arg = _m1_atom(ld, "agm1_frame_argument")
    last_arg = _m1_atom(ld, "agm1_last_argument")
    over = _m1_atom(ld, "agm1_over_the_margin")
    ld.slots[LK.argFrameP(ld.lTop, 0) + 1] = arg                    # the first argument of a frame at lTop
    ld.slots[LK.argFrameP(ld.lTop, LK.MAXARITY - 1) + 1] = last_arg
    ld.slots[LK.argFrameP(ld.lTop, LK.MAXARITY) + 1] = over
    @test _m1_marked(LK.markAtomsOnLocalStack, ld) == union(l0, [r, arg, last_arg])
    @test _m1_marked(LK.markAtomsOnGlobalStack, ld) == g0
    @test _m1_marked(LK.markAtomsOnStacks, ld) == union(l0, g0, [r, arg, last_arg])
end

@testset "markAtomsOnLocalStack: near its end the scan stops at lMax (pl-gc.c:5813)" begin
    ld = _m1_ld()
    l0 = _m1_marked(LK.markAtomsOnLocalStack, ld)
    lmax = ld.lMax
    @test length(ld.slots) > lmax                                   # the spare cells lie above it
    inside = _m1_atom(ld, "agm1_at_lmax")
    spare = _m1_atom(ld, "agm1_in_the_spare")
    ld.slots[lmax] = inside
    ld.slots[lmax + 1] = spare
    ltop = ld.lTop
    ld.lTop = lmax - 2
    @test _m1_marked(LK.markAtomsOnLocalStack, ld) == union(l0, [inside])
    ld.lTop = lmax - LK.AGC_LOCAL_MARGIN                            # exactly the margin: up to lmax
    @test _m1_marked(LK.markAtomsOnLocalStack, ld) == union(l0, [inside])
    ld.lTop = lmax - LK.AGC_LOCAL_MARGIN - 1                        # one word more: the margin ends below lmax
    @test _m1_marked(LK.markAtomsOnLocalStack, ld) == l0
    ld.lTop = ltop
end

@testset "markAtomsOnStacks: the atom an engine is unregistering (pl-gc.c:5853)" begin
    ld = _m1_ld()
    s0 = _m1_marked(LK.markAtomsOnStacks, ld)
    w = _m1_atom(ld, "agm1_unregistering")
    @test _m1_marked(LK.markAtomsOnStacks, ld) == s0
    LK.PL_unregister_atom(ld.atoms, w, ld)
    @test (@atomic ld.atoms_unregistering) == w
    @test LK.ATOM_REF_COUNT(@atomic LK.atomValue(ld.atoms, w).references) == 0
    @test _m1_marked(LK.markAtomsOnStacks, ld) == union(s0, [w])
    @test !(w in _m1_marked(LK.markAtomsOnLocalStack, ld))
    @test !(w in _m1_marked(LK.markAtomsOnGlobalStack, ld))
end

@testset "markAtomsOnStacks: the engine's own message queue (pl-gc.c:5858)" begin
    ld = _m1_ld()
    @atomic ld.atoms_unregistering = LK.word(0)
    s0 = _m1_marked(LK.markAtomsOnStacks, ld)
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, lk_sym(_M1T, :agm1_message))
    w = _m1_atom(ld, "agm1_message")
    q = LK.message_queue{_M1T}()
    LK.init_message_queue!(q, 0)
    @test LK.queue_message!(ld, q, LK.create_thread_message(ld, t), nothing, nothing) == 1
    ld.slots[t + 1] = UInt64(0)                                     # only the message holds the atom,
    @atomic ld.atoms_unregistering = LK.word(0)                     # which the engine published when it looked it up
    @test _m1_marked(LK.markAtomsOnStacks, ld) == s0
    ld.thread_messages = q
    @test _m1_marked(LK.markAtomsOnStacks, ld) == union(s0, [w])
end

@testset "markAtomsOnStacks: a collection of the stacks, a finished thread (pl-gc.c:5839-5842)" begin
    ld = _m1_ld()
    w = _m1_atom(ld, "agm1_finished")
    LK.PL_unregister_atom(ld.atoms, w, ld)
    ld.gc.status.active = true
    @test_throws AssertionError LK.markAtomsOnStacks(ld)
    ld.gc.status.active = false
    @test w in _m1_marked(LK.markAtomsOnStacks, ld)
    @atomic ld.magic = UInt64(0)
    @test isempty(_m1_marked(LK.markAtomsOnStacks, ld))
end
