# ORIGINAL: the mutant list of the functor collector of the upstream sync 10.1.20 -> 10.1.21 (swipl-devel V10.1.21, pl-funct.c and its callers); the
# list itself is the kernel's own. tools/mutants/SYNC10121H.py: each id names the testset that kills it. NOTHING was run when this list was written.
# No row: the lost compare-and-swaps and the second look of the lock-free lookups (races the tests do not make), the hide marks of factorize, copy and
# bisimulation (seen only by a collection beside the walk), the trie key, the reference `'$vm_assert'/3`, a state file and a copied predicate take.
TARGETS = [
    "test/core_lang/test_sync10121_functor.jl",
    "test/core_lang/test_functor_table.jl",
    "test/core_lang/test_misc1_swipl.jl",
    "test/core_lang/test_s13clit_wb.jl",
]
F = 'src/pl-funct.jl'
R = 'src/pl-rec.jl'
G = 'src/pl-gcdriver.jl'


def m(id, file, old, new):
    return dict(id=id, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('SYH-F1 lookupFunctorDef leaves a found functor collectable (KILL fc01)', F,
      '        @atomic f.references |= FUNCTOR_PERMANENT_REF\n        is_live_functor(f, atom, arity) && return f.functor\n',
      '        is_live_functor(f, atom, arity) && return f.functor\n'),
    m('SYH-F2 lookupFunctorDef creates a collectable functor (KILL fc01)', F,
      'create_functor(functors, atom, arity, FUNCTOR_PERMANENT_REF, ld)', 'create_functor(functors, atom, arity, UInt32(0))'),
    m('SYH-F3 acquireFunctor counts on a permanent functor (KILL fc01)', F,
      '    if (@atomic fd.references) & FUNCTOR_PERMANENT_REF == 0 &&\n        FUNCTOR_REF_COUNT(', '    if FUNCTOR_REF_COUNT('),
    m('SYH-F4 releaseFunctor counts on a permanent functor (KILL fc01)', F,
      '    if (@atomic fd.references) & FUNCTOR_PERMANENT_REF == 0\n        @atomic fd.references -= UInt32(1)\n    end\n',
      '    @atomic fd.references -= UInt32(1)\n'),
    m('SYH-F5 the volatile functor of the engine is not kept (KILL fc02)', F,
      '        if f.functor == w && (@atomic f.references) & FUNCTOR_DESTROY_REF != 0\n', '        if false\n'),
    m('SYH-F6 the volatile functor is not published (KILL fc02)', F,
      '    @atomic ld.volatile_functor = f\n', ''),
    m('SYH-F7 a collected functor keeps the reference on its name (KILL fc02)', F,
      (
          "functors.atoms === nothing ||\n"
          "                        PL_unregister_atom(functors.atoms, f.name, ld)"
      ), 'nothing'),
    m('SYH-F8 a collected functor stays in its chain (KILL fc02, fc03)', F,
      '                    unlink_functor(functors, f)\n', ''),
    m('SYH-F9 a collected functor is not kept for reuse (KILL fc03)', F,
      '                    functors.free = f\n', ''),
    m('SYH-F10 a reused definition keeps its old word (KILL fc03)', F,
      '        f.functor = MK_FUNCTOR(UInt64(indexFunctor(f.functor)), amask)\n', ''),
    m('SYH-F11 lookupFunctorRef creates without a reference (KILL fc04)', F,
      'create_functor(functors, atom, arity, UInt32(1), ld)', 'create_functor(functors, atom, arity, UInt32(0), ld)'),
    m('SYH-F12 a counted functor is a candidate (KILL fc04)', F,
      'ref & FUNCTOR_MARKED_REF != 0 || FUNCTOR_REF_COUNT(ref) != 0', 'ref & FUNCTOR_MARKED_REF != 0'),
    m('SYH-F13 lookupFunctorRef never saturates (KILL fc04)', F,
      '                nref |= FUNCTOR_PERMANENT_REF\n', '                nothing\n'),
    m('SYH-F14 acquireFunctor never saturates (KILL fc04)', F,
      '        @atomic fd.references |= FUNCTOR_PERMANENT_REF               # avoid overflow\n', '        nothing\n'),
    m('SYH-F15 markFunctor is misled by the mark of a walker (KILL fc05)', F,
      '    w &= ~(MARK_MASK | FIRST_MASK)', '    w &= ~FIRST_MASK'),
    m('SYH-F16 the mark outlives the collection (KILL fc05)', F,
      '                        @atomic f.references &= ~FUNCTOR_MARKED_REF\n', '                        nothing\n'),
    m('SYH-F17 markFunctor does not compare the word (KILL fc05)', F,
      '        if f !== nothing && f.functor == w\n            ref', '        if f !== nothing\n            ref'),
    m('SYH-F18 hidden functors are collected (KILL fc06)', F,
      'if hidden[] || ref & FUNCTOR_MARKED_REF != 0', 'if ref & FUNCTOR_MARKED_REF != 0'),
    m('SYH-F19 endHideFunctors leaves the engine hiding (KILL fc06)', F,
      '@inline function endHideFunctors(ld::L)::Nothing where {L}\n    @atomic ld.functor_hide += UInt32(1)\n',
      '@inline function endHideFunctors(ld::L)::Nothing where {L}\n'),
    m('SYH-F20 a functor published during a collection is not marked (KILL fc07)', F,
      '    @atomic ld.volatile_functor = f\n    (@atomic ld.atoms.gc_active) && markFunctor(ld.functors, f)\n', '    @atomic ld.volatile_functor = f\n'),
    m('SYH-F21 a restored functor is not marked (KILL fc07)', F,
      '    Threads.atomic_fence()\n    (@atomic ld.atoms.gc_active) && markFunctor(ld.functors, f)\n', ''),
    m('SYH-G1 the global stack marks no functor (KILL fc08)', G,
      '        elseif functors && isFunctor(w)\n            markFunctor(ld.functors, w)\n        end\n', '        end\n'),
    m('SYH-G2 the volatile functor is not marked (KILL fc08)', G,
      '        w == 0 || markFunctor(ld.functors, w)\n', ''),
    m('SYH-G3 a local sweep marks functors (KILL fc08)', G,
      '    ld::PL_local_data{T}, mark::F, functors::Bool=false\n', '    ld::PL_local_data{T}, mark::F, functors::Bool=true\n'),
    m('SYH-A1 atom garbage collection collects no functor (KILL fc08)', 'src/pl-fli.jl',
      "        collectFunctors(gd, ld)                     # unreg", "        nothing                                     # unreg"),
    m('SYH-R1 a record takes no reference on its functors (KILL fc09)', R,
      '                    info.lock && acquireFunctor(ld.functors, fd)    # SYNC: 10.1.21\n', ''),
    m('SYH-R2 a record without references takes them (KILL fc09)', R,
      'info.lock && acquireFunctor(ld.functors, fd)', 'acquireFunctor(ld.functors, fd)'),
    m('SYH-R3 freeRecord keeps the references (KILL fc09)', R,
      'f -> releaseFunctor(ld.functors, f)', 'f -> nothing'),
    m('SYH-R4 freeRecord without an engine keeps the references (KILL fc09)', R,
      'f -> releaseFunctor(gd.functors, f)', 'f -> nothing'),
    m('SYH-R5 a second holder takes no reference (KILL fc09)', R,
      'f -> acquireFunctor(db.functors, f)', 'f -> nothing'),
    m('SYH-R6 a record list keeps its key collectable (KILL fc10)', R,
      '    isFunctor(key) && permanentFunctor(gd.functors, key)        # SYNC', '    # SYNC'),
    m('SYH-K1 a flag keeps its key collectable (KILL fc10)', 'src/pl-flag.jl',
      '        isFunctor(key) && permanentFunctor(gd.functors, key)    # SYNC', '        # SYNC'),
    m('SYH-P1 PL_register_functor does not test the word (KILL fc11)', 'src/pl-fli.jl',
      '    _valid_functor_t(ld.functors, f) && acquireFunctor(ld.functors, f)\n', '    acquireFunctor(ld.functors, f)\n'),
    m('SYH-P2 the arity of a functor word is not compared (KILL fc11)', 'src/pl-fli.jl',
      ' && FUNCTOR_IS_VALID(fd.flags) && fd.functor == f\n', ' && FUNCTOR_IS_VALID(fd.flags)\n'),
    m('SYH-C1 for_atoms_in_codes names no functor (KILL fc12)', 'src/pl-comp.jl',
      'ffunc === nothing || ffunc(_func_op', 'true || ffunc(_func_op'),
    m('SYH-C2 freeClause keeps the references on functors (KILL fc12)', 'src/pl-proc.jl',
      "gd, c, f -> releaseFunctor(gd.functors, f),\n        ld,", "gd, c, nothing,\n        ld,"),
]
