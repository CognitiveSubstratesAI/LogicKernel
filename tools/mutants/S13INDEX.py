# ORIGINAL: S13INDEX's mutant list — no swipl-devel counterpart.
# tools/mutants/S13INDEX.py — the autoload indexes of the home tree and the library files a Linux build installs.
TARGETS = ["test/library/test_s13index_swipl.jl", "test/test_home_tree.jl"]
BOTH = TARGETS
ONE = ["test/library/test_s13index_swipl.jl"]
F = "tools/build_home.jl"
MUTANTS = [
    dict(id="IX-M1 the files of no Linux build are linked (KILL `one per vendored file`)",
         file=F, targets=BOTH,
         old="    name in _BH_NOT_INSTALLED && return false\n",
         new=""),
    dict(id="IX-M2 dde.pl and progman.pl are linked without Windows (KILL `one per vendored file`)",
         file=F, targets=BOTH,
         old="    return windows || !(name in _BH_WIN32_LIBRARY)\n",
         new="    return true\n"),
    dict(id="IX-M3 a Windows index has no line of the Windows files (KILL `a Windows tree`)",
         file=F, targets=ONE,
         old=' * join(lines .* "\\n")\n',
         new="\n"),
    dict(id="IX-M4 the pengines index lacks pengine_property/2 (KILL `the autoload indexes are swipl's`)",
         file="packages/pengines/INDEX.pl", targets=ONE,
         old="index(pengine_property(?,?), pengines, pengines).\n",
         new=""),
    dict(id="IX-M5 the stomp index has another arity (KILL `the autoload indexes are swipl's`)",
         file="packages/stomp/INDEX.pl", targets=ONE,
         old="index(stomp_connection_property(?,?), stomp, stomp).\n",
         new="index(stomp_connection_property(?), stomp, stomp).\n"),
]
