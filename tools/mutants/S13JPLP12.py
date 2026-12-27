# ORIGINAL: S13JPLP12's mutant list, no swipl-devel counterpart. NOT RUN.
"""Mutants of S13JPLP12 (packages/jpl wired up: install, the libjpl route, the Java side)."""

T = ["test/foreign/test_s13jplp12_jpl.jl"]
TARGETS = T
P = "packages/jpl/jpl_pool.jl"
J = "packages/jpl/jpl_jvm.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="JPLP12-1 one registration is dropped", file=P, targets=T,
         old=',\n    ("get_syntax", "()I",\n        () -> @cfunction(Java_org_jpl7_fli_Prolog_get_1syntax, jint, (Ptr{Cvoid}, jobject))\n    )\n',
         new='\n'),
    dict(id="JPLP12-2 libjpl is handed to dlopen", file=L, targets=T,
         old='    dlhandle = fn == "libjpl" ? _DL_STATIC_JPL : PL_dlopen(fn, Int(dlflags))\n',
         new='    dlhandle = PL_dlopen(fn, Int(dlflags))\n'),
    dict(id="JPLP12-3 the install function is not run", file=L, targets=T,
         old='        Base.invokelatest(\n            install_jpl, gd, ld, gd.modules[contextModule(gd, ld, ld.environment_frame)]\n        )\n', new=''),
    dict(id="JPLP12-4 the static extension jpl is not listed", file=L, targets=T,
         old='    ("jpl", install_jpl),\n', new=''),
    dict(id="JPLP12-5 Java is not told where its native library is", file=J, targets=T,
         old='(\n        jpl_set_native_library(jpl, env, Base.Libc.Libdl.dlpath(lib)) &&\n        jpl_register_natives(jpl, ld, env)\n    ) ||',
         new='jpl_register_natives(jpl, ld, env) ||'),
    dict(id="JPLP12-6 the probe does not ask for jni.h", file=J, targets=T,
         old='    isfile(joinpath(home, "include", "jni.h")) || return (nothing, "include/jni.h")\n', new=''),
]
