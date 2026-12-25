# ORIGINAL: S13CZ's mutant list: no swipl-devel counterpart.
# tools/mutants/S13CZ.py: the S13CZ changes of src/pl-load.jl (RTLD_NOW binding, the refusal of objects that bring swipl's C interface, the NUL cut
# of a function name). Run ONCE, in CI. Format: tools/mutate_drive.py's (as S13BD.py). NOT RUN when written.
# TARGETS (audit D-0238): open_shared_object/2,3 and call_shared_object_function/2 are exercised by the two files below.
TARGETS = [
    "test/db/test_s13cz_swipl.jl",
    "test/db/test_loadgap1_swipl.jl",
]
P = "src/pl-load.jl"
# No mutant removes the RTLD_NOW line or the refusal before a function call of `need.so`: no test row calls into that object.
MUTANTS = [
    dict(id="S13CZ-1 open_shared_object: RTLD_NOW is not added (KILL u01/u02: the object opens under lazy binding)",
         file=P, targets=TARGETS,
         old="    dlflags = (dlflags & ~RTLD_LAZY) | RTLD_NOW\n",
         new="    dlflags = dlflags\n"),
    dict(id="S13CZ-2 open_shared_object: the interface probe is inverted (KILL p01 and u03)",
         file=P, targets=TARGETS,
         old="    if dlhandle != _DL_STATIC_JPL && PL_dlsym(dlhandle, _DL_SWIPL_INTERFACE) != C_NULL\n",
         new="    if dlhandle != _DL_STATIC_JPL && PL_dlsym(dlhandle, _DL_SWIPL_INTERFACE) == C_NULL\n"),
    dict(id="S13CZ-3 _DL_SWIPL_INTERFACE: a name no object has (KILL u03)",
         file=P, targets=TARGETS,
         old="const _DL_SWIPL_INTERFACE = \"PL_register_foreign_in_module\"",
         new="const _DL_SWIPL_INTERFACE = \"PL_no_such_function\""),
    dict(id="S13CZ-4 call_shared_object_function: the name is not cut at its NUL (KILL n01)",
         file=P, targets=TARGETS,
         old="    nul === nothing || (fname = fname[1:prevind(fname, nul)])\n",
         new="    nul === nothing || (fname = fname)\n"),
    dict(id="S13CZ-5 call_shared_object_function: the cut keeps nothing (KILL n01)",
         file=P, targets=TARGETS,
         old="    nul === nothing || (fname = fname[1:prevind(fname, nul)])\n",
         new="    nul === nothing || (fname = \"\")\n"),
]
