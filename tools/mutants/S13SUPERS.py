# ORIGINAL: S13SUPERS's mutant list - a test tool with no twin in swipl-devel.
# A module's super modules read without a lock (src/pl-incl.jl `module_t.supers`, src/pl-modul.jl). The release/acquire order shows
# only as a race, so no mutant claims to test it. No row takes the lock of `delete_import_module/2` or `set_module/1` away: no test
# observes it. Written from the files' text, NOT run.
WB = "test/core_lang/test_s13supers_wb.jl"
TARGETS = [
    WB,
    "test/core_lang/test_module_swipl.jl",
    "test/core_lang/test_module_path.jl",
    "test/core_lang/test_qlfb.jl",
    "test/core_lang/test_qlfb_save2.jl",
    "test/db/test_gd_template.jl",
]
M = "src/pl-modul.jl"
I = "src/pl-incl.jl"
ADD = "return addSuperModule_no_lock(gd.modules, ld, m, s, where_)"
MUTANTS = [
    dict(id="S13SUPERS-1 a super is added in place", file=M, targets=TARGETS,
         old="new = where_ == 'A' ? pushfirst!(copy(supers), s.index) : push!(copy(supers), s.index)",
         new="new = where_ == 'A' ? pushfirst!(supers, s.index) : push!(supers, s.index)"),
    dict(id="S13SUPERS-2 a super is deleted in place", file=M, targets=TARGETS,
         old="@atomic :release m.supers = deleteat!(copy(supers), i)",
         new="@atomic :release m.supers = deleteat!(supers, i)"),
    dict(id="S13SUPERS-3 the supers are cleared in place", file=M, targets=TARGETS,
         old="    @atomic :release m.supers = Int[]\n",
         new="    empty!((@atomic :acquire m.supers))\n"),
    dict(id="S13SUPERS-4 the only super is replaced in place", file=M, targets=TARGETS,
         old="@atomic :release m.supers = [s.index]",
         new="supers[1] = s.index"),
    dict(id="S13SUPERS-5 addSuperModule takes no lock", file=M, targets=TARGETS,
         old="    PL_LOCK(gd, L_MODULE)\n    try\n        " + ADD,
         new="    " + ADD + "\n    try\n        " + ADD),
    dict(id="S13SUPERS-6 addSuperModule keeps the lock", file=M, targets=TARGETS,
         old=ADD + "\n    finally\n        PL_UNLOCK(gd, L_MODULE)",
         new=ADD + "\n    finally\n        nothing"),
    dict(id="S13SUPERS-7 clearSupersModule takes no lock", file=M, targets=TARGETS,
         old="    PL_LOCK(gd, L_MODULE)\n    try\n        clearSupersModule_no_lock(m)\n    finally\n        PL_UNLOCK(gd, L_MODULE)\n    end\n",
         new="    clearSupersModule_no_lock(m)\n"),
    dict(id="S13SUPERS-8 a copy of a module shares its supers", file=I, targets=TARGETS,
         old="isbits(x) || (x = Base.invokelatest(Base.deepcopy_internal, x, stay))\n        ccall",
         new="isbits(x) || x isa Vector{Int} || (x = Base.invokelatest(Base.deepcopy_internal, x, stay))\n        ccall"),
]
