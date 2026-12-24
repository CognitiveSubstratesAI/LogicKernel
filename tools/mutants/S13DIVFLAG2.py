# ORIGINAL: S13DIVFLAG2's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13DIVFLAG2.py - the flags the command line sets, abi_version, and the repairs of the os/ files compared after them.
# NOT RUN (edit-only).
F = "test/core_lang/test_s13divflag2_swipl.jl"
G = "test/core_lang/test_flaggap1_swipl.jl"
B = "test/core_lang/test_lb7_swipl.jl"
TARGETS = [F, G, B, "test/core_lang/test_prolog_flag_swipl.jl"]
I = "src/pl-init.jl"


def m(id, old, new, targets=[F, B], file=I):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("S13DF2-I1 PL_initialise! does not apply the early defines (KILL row case_insensitive)",
      "    setEarlyDefines(gd, ld, cmd.os_argv)                            # :1507, before initPaths\n", "    nothing\n"),
    m("S13DF2-I2 PL_initialise! goes on after the fatal error (KILL: the answer is not false)",
      "    length(gd.halt_exited) == nhalt || return false                 # fatalError ended the process: here the halt seam returned\n",
      "    nothing\n"),
    m("S13DF2-I3 the database's mask keeps the case bits it had (KILL row case_insensitive)",
      "            gd.prolog_flag.mask &= ~prologFlagMask(bit)\n", "            nothing\n"),
    m("S13DF2-I4 shared_table_space keeps its default (KILL row 1048576)",
      "    setPrologFlag(gd, \"shared_table_space\", FT_INTEGER, o.sharedTableSpace)       # :2592\n", "    nothing\n"),
    m("S13DF2-I5 the flag xpce exists without --pce (KILL row none)",
      "    o.xpce >= 0 && setPrologFlag(gd, \"xpce\", FT_BOOL, o.xpce != 0, 0)", "    setPrologFlag(gd, \"xpce\", FT_BOOL, o.xpce != 0, 0)"),
    m("S13DF2-I6 --no-pce sets xpce to true (KILL row false)",
      "    o.xpce >= 0 && setPrologFlag(gd, \"xpce\", FT_BOOL, o.xpce != 0, 0)", "    o.xpce >= 0 && setPrologFlag(gd, \"xpce\", FT_BOOL, true, 0)"),
    m("S13DF2-A1 the setup does not define abi_version (KILL abi0)",
      "    setABIVersionPrologFlag(gd, _bare_local_data(gd))   # setup:178 (src/os/pl-prologflag.jl)\n", "    nothing\n",
      targets=[G, "test/core_lang/test_prolog_flag_swipl.jl"], file="src/pl-setup.jl"),
    m("S13DF2-A2 abi_version has the record and the interface numbers in each other's place (KILL abi0)",
      "        Int(PL_version_info(PL_VERSION_FLI)), Int(PL_version_info(PL_VERSION_REC)),\n",
      "        Int(PL_version_info(PL_VERSION_REC)), Int(PL_version_info(PL_VERSION_FLI)),\n",
      targets=[G], file="src/os/pl-prologflag.jl"),
    m("S13DF2-L1 a new thread starts with no current locale (KILL rows 2, 3)",
      "    ldnew.locale_current = locale === nothing ? nothing : acquireLocale(locale)\n", "    nothing\n",
      targets=[F], file="src/pl-thread.jl"),
    m("S13DF2-L2 the end of a thread keeps its reference on the locale (KILL wb: the count)",
      "        ld.locale_current = nothing\n        releaseLocale(locale)\n", "        ld.locale_current = nothing\n",
      targets=[F], file="src/pl-setup.jl"),
    m("S13DF2-L3 an engine starts with no current locale (KILL rows 1, 4)",
      "    dl === nothing || (ld.locale_current = acquireLocale(dl))\n", "    nothing\n",
      targets=[F, "test/core_text/test_locale_swipl.jl"], file="src/pl-global.jl"),
    m("S13DF2-C1 the instantiation error names the running predicate (KILL row 5: system:code_type/2)",
      "            PL_error(ld, \"char_type\", 2, \"\", ERR_INSTANTIATION)\n", "            PL_error(ld, ERR_INSTANTIATION)\n",
      targets=[F], file="src/os/pl-ctype-pred.jl"),
    m("S13DF2-C2 the class error names the running predicate (KILL row 6)",
      "                PL_error(ld, \"char_type\", 2, \"\", ERR_TYPE, mk_sym(T, :char_type), class)\n",
      "                PL_error(ld, ERR_TYPE, mk_sym(T, :char_type), class)\n",
      targets=[F], file="src/os/pl-ctype-pred.jl"),
]

# Every file a mutant above names is run by the baseline (the target rule of tools/mutate_ci.py).
TARGETS = TARGETS + [
    "test/core_text/test_locale_swipl.jl",
]
