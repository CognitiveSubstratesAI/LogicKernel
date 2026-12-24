# ORIGINAL: S13GCLIFT3's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13GCLIFT3.py - the atom collector over the engines the host made. NOT RUN (edit-only).
# No mutant for `a.thread_info === b.thread_info`: every engine in the list shares one record, so dropping it changes nothing. None for
# `e.atoms_gc_active` alone (needs a `release` hook that looks an atom up) and none for `scan_lock` (a race no test can force).
TARGETS = [
    "test/core_lang/test_s13gclift3_wb.jl",
    "test/core_lang/test_s13t1_wb.jl",
    "test/core_lang/test_s13g1a_wb.jl",
    "test/core_lang/test_s13b1a_wb.jl",
    "test/core_lang/test_s13t3b_wb.jl",
    "test/core_lang/test_s13agm3_wb.jl",
    "test/core_lang/test_s13gcraise_wb.jl",
    "test/core_lang/test_thr_a17_swipl.jl",
    "test/core_lang/test_s13qrefs_wb.jl",
    "test/thread/test_s13gct7_swipl.jl",
    "test/thread/test_s13gct12_wb.jl",
]
A = "src/pl-atom.jl"
F = "src/pl-fli.jl"
G = "src/pl-global.jl"
P = "src/pl-thread.jl"
C = "src/gd_template.jl"


def m(i, file, old, new):
    return dict(id=i, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('GCL3-M1 the constructor does not enter the engine (KILL at rest)', G,
      '    _note_host_engine!(gd, ld)      # its stacks are made: an atom collection may read them from now on\n', ''),
    m('GCL3-M2 the collector does not mark the host engines (KILL at rest)', F,
      '            markAtomsHostEngines(gd, ld)                # see DIVERGES (3)\n', ''),
    m("GCL3-M3 an engine its record names is skipped even for the caller's record (KILL s13g1a: named by the record)", P,
      '        info !== ld.thread_info && info.thread_data === e &&\n', '        info.thread_data === e &&\n'),
    m('GCL3-M4 entering an engine keeps the dead entries (KILL the list: entering drops them)', G,
      '        filter!(w -> w.value !== nothing, ts.host_engines)\n        push!(ts.host_engines, WeakRef(ld))\n',
      '        push!(ts.host_engines, WeakRef(ld))\n'),
    m('GCL3-M5 reading the list keeps the dead entries (KILL the list: a dead entry leaves)', G,
      '            e === nothing || push!(engines, e::PL_local_data{T})\n        end\n        filter!(w -> w.value !== nothing, ts.host_engines)\n',
      '            e === nothing || push!(engines, e::PL_local_data{T})\n        end\n'),
    m('GCL3-M6 the sweep frees beside two running engines (KILL no slot is freed)', A,
      '    shared = gd !== nothing && _host_engines_share_bucket(gd)\n', '    shared = false\n'),
    m('GCL3-M7 one running engine counts as two (KILL one runs)', P,
      'running(a) && running(b) && return true\n', '(running(a) || running(b)) && return true\n'),
    m('GCL3-M8 an engine with a query does not count as running (KILL two engines)', P,
      '    running(e) = e.query != 0 || e.atoms_gc_active\n', '    running(e) = e.atoms_gc_active\n'),
    m('GCL3-M9 the copy takes the host engines of the source (KILL a copy starts empty)', C,
      '            f in (:ld_free_list, :host_engines) && continue\n', '            f === :ld_free_list && continue\n'),
]
