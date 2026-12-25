# Mutants of the library(janus) wiring and the look for libpython (S13JANUS10).
TARGETS = ["test/library/test_s13janus10.jl"]

P = "packages/swipy/mod_swipl_module.jl"

MUTANTS = [
    dict(id="JANUS10-1 a library that loads is taken as missing", file=P, targets=TARGETS,
         old="PL_dlopen(name, RTLD_NOW | RTLD_GLOBAL) == C_NULL || return true\n    end\n    PL_shared",
         new="PL_dlopen(name, RTLD_NOW | RTLD_GLOBAL) == C_NULL || return false\n    end\n    PL_shared"),
    dict(id="JANUS10-2 only the first name is tried", file=P, targets=TARGETS,
         old="for name in names\n        PL_dlopen",
         new="for name in names[1:1]\n        PL_dlopen"),
    dict(id="JANUS10-3 the action of the error is not open", file=P, targets=TARGETS,
         old='ld, :open,\n        "library(janus) needs',
         new='ld, :read,\n        "library(janus) needs'),
    dict(id="JANUS10-4 the message names one library", file=P, targets=TARGETS,
         old='join(names, ", ")): $(PL_dlerror())',
         new='first(names)): $(PL_dlerror())'),
    dict(id="JANUS10-5 the static extension skips the look", file="src/pl-load.jl", targets=TARGETS,
         old='("janus", install_janus_library),',
         new='("janus", install_janus),'),
]
