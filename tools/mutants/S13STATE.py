# ORIGINAL: S13STATE's mutant list — no swipl-devel counterpart.
# tools/mutants/S13STATE.py — a fault for each place of the load of a saved state (pl-init.c PL_initialise, the resource database).
TG = ["test/core_lang/test_s13state_swipl.jl"]
TARGETS = TG
I = "src/pl-init.jl"
Q = "src/pl-qlf.jl"

MUTANTS = [
    dict(id="S13STATE-1 the state of the resource database is not loaded", file=I, targets=TG,
         old="        _load_state!(gd, ld) || return false\n",
         new="        true || return false\n"),
    dict(id="S13STATE-2 the options of the state are not read", file=I, targets=TG,
         old="    loadStateOptions(gd, ld, opts)\n    Sclose(opts, ld)",
         new="    Sclose(opts, ld)"),
    dict(id="S13STATE-3 the command line is not read again after the state's options", file=I, targets=TG,
         old="    if _state_options!(gd, ld, db, space)\n",
         new="    if _state_options!(gd, ld, db, space) && false\n"),
    dict(id="S13STATE-4 a plain start has no resource database", file=I, targets=TG,
         old="        gd.resources_DB = _template_resources(ld)\n",
         new="        gd.resources_DB = nothing\n"),
    dict(id="S13STATE-5 a state is loaded into a database that has a program", file=I, targets=TG,
         old="    _has_program(gd) && throw(\n",
         new="    false && throw(\n"),
]
