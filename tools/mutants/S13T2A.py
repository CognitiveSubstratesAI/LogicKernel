# ORIGINAL: S13T2A's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13T2A.py - the atomic reference word of an atom. NOT RUN (edit-only).
# M1 to M7 turn a compare-and-swap or an atomic or/and into a read and a store: they need two threads in the default pool (`-t 2`).
# No mutant for the sweep's `ATOMIC_AND` in `collectAtoms` nor for the order of the publishing store: no test can force either race.
TARGETS = [
    "test/core_lang/test_s13t2a_wb.jl",
    "test/core_lang/test_atom2_swipl.jl",
    "test/core_lang/test_atom3_swipl.jl",
    "test/core_lang/test_atom_api_swipl.jl",
    "test/core_lang/test_atomgap1_swipl.jl",
    "test/core_lang/test_s13agc1_swipl.jl",
    "test/core_lang/test_s13agm3_wb.jl",
]
F = "src/pl-atom.jl"


def m(i, old, new):
    return dict(id=i, file=F, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('S13T2A-M1 register_atom stores without comparing (KILL two tasks count: register)',
      '        if (@atomicreplace p.references ref => nref).success ',
      '        if (@atomicswap p.references = nref) !== nothing '),
    m('S13T2A-M2 unregister_atom stores without comparing, no collection (KILL two tasks count: unregister)',
      '                    dropped = true\n                end\n            end\n            (@atomicreplace p.references oldref => newref).success && break',
      '                    dropped = true\n                end\n            end\n            (@atomicswap p.references = newref) !== nothing && break'),
    m('S13T2A-M3 unregister_atom stores without comparing, in a collection (KILL two tasks count: gc_active)',
      '                newref |= ATOM_MARKED_REFERENCE\n            end\n            (@atomicreplace p.references oldref => newref).success && break',
      '                newref |= ATOM_MARKED_REFERENCE\n            end\n            (@atomicswap p.references = newref) !== nothing && break'),
    m('S13T2A-M4 bump_atom_references stores without comparing (KILL bump of an invalid atom; two tasks count: bump)',
      '        if (@atomicreplace a.references ref => nref).success ',
      '        if (@atomicswap a.references = nref) !== nothing '),
    m('S13T2A-M5 claimAtomSlot stores without comparing (KILL a free slot goes to one of two claims)',
      '(@atomicreplace a.references ref => ATOM_RESERVED_REFERENCE).success',
      '(@atomicswap a.references = ATOM_RESERVED_REFERENCE) !== nothing'),
    m('S13T2A-M6 markAtom reads and stores (KILL the collector marks and unmarks)',
      '        @atomic ap.references |= ATOM_MARKED_REFERENCE ',
      '        @atomic ap.references = (@atomic ap.references) | ATOM_MARKED_REFERENCE '),
    m('S13T2A-M7 unmarkAtoms reads and stores (KILL the collector marks and unmarks)',
      '            if ATOM_IS_MARKED(@atomic a.references)\n                @atomic a.references &= ~ATOM_MARKED_REFERENCE ',
      '            if ATOM_IS_MARKED(@atomic a.references)\n                @atomic a.references = (@atomic a.references) & ~ATOM_MARKED_REFERENCE '),
    m('S13T2A-M8 a bump of an atom no longer valid answers true (KILL bump of an invalid atom)',
      '            ATOM_IS_VALID(ref) || return false\n',
      '            ATOM_IS_VALID(ref) || return true\n'),
    m('S13T2A-M9 a refusing release hook overwrites a changed word (KILL invalidateAtom)',
      '        if !_ask_agc_hook(a, release)\n            @atomicreplace a.references ATOM_PRE_DESTROY_REFERENCE => ref\n',
      '        if !_ask_agc_hook(a, release)\n            @atomic a.references = ref\n'),
    m('S13T2A-M10 a refusing gc hook overwrites a changed word (KILL invalidateAtom)',
      '        if !_ask_agc_hook(a, gc_hook)\n            @atomicreplace a.references ATOM_PRE_DESTROY_REFERENCE => ref\n',
      '        if !_ask_agc_hook(a, gc_hook)\n            @atomic a.references = ref\n'),
    m('S13T2A-M11 invalidateAtom stores without comparing (KILL invalidateAtom)',
      '    (@atomicreplace a.references ref => ATOM_PRE_DESTROY_REFERENCE).success || return false\n',
      '    (@atomicswap a.references = ATOM_PRE_DESTROY_REFERENCE) !== nothing || return false\n'),
]
