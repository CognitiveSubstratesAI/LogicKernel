# ORIGINAL: S13G1B's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13G1B.py - the automatic start of the atom GC (pl-atom.c considerAGC, considerAGCType, lookupBlob). NOT RUN (edit-only).
TARGETS = [
    "test/core_lang/test_s13g1b_swipl.jl",
    "test/thread/test_s13gct10_wb.jl",
    "test/core_lang/test_s13g1a_wb.jl",
]
A = "src/pl-atom.jl"
P = "src/os/pl-prologflag.jl"


def m(i, file, old, new):
    return dict(id=i, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('G1B-M1 the table budget signals nobody (KILL a drop asks exactly at non_garbage + margin)', A,
      '    if atoms.margin != 0 &&\n        (@atomic atoms.unregistered) % UInt >= (atoms.non_garbage + atoms.margin) % UInt\n'
      '        ld === nothing || ld.GD === nothing || signalGCThread(ld, SIG_ATOM_GC)\n',
      '    if atoms.margin != 0 &&\n        (@atomic atoms.unregistered) % UInt >= (atoms.non_garbage + atoms.margin) % UInt\n'),
    m('G1B-M2 the table budget is spent only above the margin (KILL a drop asks exactly at non_garbage + margin)', A,
      '    if atoms.margin != 0 &&\n        (@atomic atoms.unregistered) % UInt >= (atoms.non_garbage + atoms.margin) % UInt\n',
      '    if atoms.margin != 0 &&\n        (@atomic atoms.unregistered) % UInt > (atoms.non_garbage + atoms.margin) % UInt\n'),
    m('G1B-M3 the margin 0 asks (KILL the default margin is 0: 0 never asks)', A,
      '    if atoms.margin != 0 &&\n        (@atomic atoms.unregistered) % UInt >= (atoms.non_garbage + atoms.margin) % UInt\n',
      '    if (@atomic atoms.unregistered) % UInt >= (atoms.non_garbage + atoms.margin) % UInt\n'),
    m('G1B-M4 an engine of no database is signalled (KILL without an engine, or with one of no database)', A,
      '    if atoms.margin != 0 &&\n        (@atomic atoms.unregistered) % UInt >= (atoms.non_garbage + atoms.margin) % UInt\n'
      '        ld === nothing || ld.GD === nothing || signalGCThread(ld, SIG_ATOM_GC)\n',
      '    if atoms.margin != 0 &&\n        (@atomic atoms.unregistered) % UInt >= (atoms.non_garbage + atoms.margin) % UInt\n'
      '        ld === nothing || signalGCThread(ld, SIG_ATOM_GC)\n'),
    m('G1B-M5 a type budget signals nobody (KILL a type with its own gc_margin)', A,
      '        (@atomic reg.unregistered) % UInt >= (reg.non_garbage + reg.gc_margin) % UInt   # size_t\n'
      '        ld === nothing || ld.GD === nothing || signalGCThread(ld, SIG_ATOM_GC)\n',
      '        (@atomic reg.unregistered) % UInt >= (reg.non_garbage + reg.gc_margin) % UInt   # size_t\n'),
    m('G1B-M6 agc_margin 0 leaves the type budgets on (KILL a type with its own gc_margin: margin 0)', A,
      '    if atoms.margin != 0 &&                             # agc_margin 0 disables all AGC\n',
      '    if true &&\n'),
    m('G1B-M7 lookupBlob never asks (KILL lookupBlob asks at a multiple of 128)', A,
      '    natoms % 128 == 0 && considerAGC(atoms, ld)\n', ''),
    m('G1B-M8 lookupBlob asks for every atom (KILL lookupBlob asks at a multiple of 128 only)', A,
      '    natoms % 128 == 0 && considerAGC(atoms, ld)\n',
      '    considerAGC(atoms, ld)\n'),
    m('G1B-M9 a dropped reference asks for nothing (KILL S13GCT11 w04; the goals that spend the margin)', A,
      '    asked = considerAGC(atoms, ld)                      # considerAGC()\n',
      '    asked = false\n'),
    m('G1B-M10 a reference that does not reach 0 asks too (KILL a 2 -> 1 drop does not ask)', A,
      '    dropped || return false\n    asked = considerAGC(atoms, ld)',
      '    asked = considerAGC(atoms, ld)'),
    m('G1B-M11 the flag agc_margin is not stored (KILL the margin decides whether making atoms collects)', P,
      '            gd.atoms.margin = Int(i)\n', ''),
]
