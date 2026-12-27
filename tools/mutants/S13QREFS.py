# ORIGINAL: S13QREFS's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13QREFS.py - the registries read without a lock. NOT RUN (edit-only).
TQ = "test/core_lang/test_s13qrefs_wb.jl"
TM = "test/core_lang/test_mutex1.jl"
TT = "test/core_lang/test_thr_t4_class_a_swipl.jl"
TZ = "test/core_lang/test_zip1_swipl.jl"
TF = "test/core_lang/test_fastrecord_swipl.jl"
TB = "test/core_lang/test_s13blobrel_wb.jl"
TG = "test/core_lang/test_s13gdmod_wb.jl"
M18 = "test/core_lang/test_s13mut18.jl"     # no boot: under QR-5 a boot ends the process
TARGETS = [TQ, TM, TT, TZ, TF, TB, TG, M18]
I = "src/pl-incl.jl"


def m(i, file, old, new, targets):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('QR-1 registry_add! takes no lock (KILL: each thread gets its own number)', I,
      '    lock(a.lock)\n    try\n        push!(a, x)\n        return @atomic :monotonic a.count\n    finally\n        unlock(a.lock)\n    end\n',
      '    push!(a, x)\n    return @atomic :monotonic a.count\n', [TQ]),
    m('QR-2 a copy of a registry is the registry (KILL: b[1] !== a[1])', I,
      '    y = module_blocks{M}()\n    stay[a] = y', '    return a\n    y = module_blocks{M}()\n    stay[a] = y', [TQ, TT]),
    m('QR-3 setindex! writes nothing (KILL: a released slot reads nothing)', I,
      '    (a.blocks[k + 1]::Vector{M})[i - (1 << k) + 1] = x\n    return a\n', '    return a\n', [TQ, TM, TB, TZ]),
    m('QR-4 the copied thread state keeps empty registries (KILL: the copy has the mutexes)', "src/gd_template.jl",
      'if ft <: Union{Vector, module_blocks}\n', 'if ft <: Vector\n', [TQ, TT]),
    m('QR-5 the reserved mutex slot is not filled (KILL M18)', "src/pl-mutex.jl",
      '    ts.mutex_refs[serial] = m\n', '', [M18]),
]
