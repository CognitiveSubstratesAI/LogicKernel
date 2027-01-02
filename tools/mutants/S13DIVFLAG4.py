# ORIGINAL: S13DIVFLAG4's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13DIVFLAG4.py - the flags of the build, cleanupPrologFlags!, System, Sread_terminal, the flag readers without an engine.
# NOT RUN (edit-only).
F = "test/core_lang/test_s13divflag4_swipl.jl"
P = "test/core_lang/test_prolog_flag_swipl.jl"
G = "test/core_lang/test_pflag1_swipl.jl"
K = "test/core_lang/test_s13clean1_swipl.jl"
W = "test/core_lang/test_locgap1.jl"
TARGETS = [F, P, G, K, W]
R = "src/os/pl-prologflag.jl"
O = "src/os/pl-os.jl"
A = "src/pl-alloc.jl"


def m(id, old, new, targets=[F], file=R):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("S13DF4-F1 the search path is writable (KILL row 1)",
      'setPrologFlag(gd, "shared_object_search_path", FT_ATOM | FF_READONLY, SO_PATH)',
      'setPrologFlag(gd, "shared_object_search_path", FT_ATOM, SO_PATH)', [F, P]),
    m("S13DF4-F2 c_cc is read only (KILL row 2)",
      'setPrologFlag(gd, "c_cc", FT_ATOM, C_CC)', 'setPrologFlag(gd, "c_cc", FT_ATOM | FF_READONLY, C_CC)', [F, P]),
    m("S13DF4-F3 c_cxx names the C compiler (KILL row 2)",
      'setPrologFlag(gd, "c_cxx", FT_ATOM, C_CXX)', 'setPrologFlag(gd, "c_cxx", FT_ATOM, C_CC)', [F, P]),
    m("S13DF4-F4 c_cflags without -pthread (KILL row 2)",
      'const C_CFLAGS = "-fPIC -pthread"', 'const C_CFLAGS = "-fPIC"', [F, P]),
    m("S13DF4-F5 build_type is not defined (KILL row 3)",
      '    setPrologFlag(gd, "build_type", FT_ATOM | FF_READONLY, BUILD_TYPE) ', '    nothing ', [F, P]),
    m("S13DF4-F6 cmake_build_type is writable (KILL row 3)",
      'setPrologFlag(gd, "cmake_build_type", FT_ATOM | FF_READONLY, BUILD_TYPE)',
      'setPrologFlag(gd, "cmake_build_type", FT_ATOM, BUILD_TYPE)', [F, P], "src/pl-version.jl"),
    m("S13DF4-M1 the constructor does not call initMalloc (KILL row 4)",
      "    initMalloc(gd)  ", "    nothing  ", [F, P], "src/pl-setup.jl"),
    m("S13DF4-M2 the test of the bytes in use is turned (KILL row 4)",
      "uordblks > 100000", "uordblks < 100000", [F, P], A),
    m("S13DF4-C1 the flags are not released (KILL: the counts)",
      "        f === nothing || freeSymbolPrologFlagTable(ld, t.names[i], f)\n", "        nothing\n", [F, K]),
    m("S13DF4-C2 the name is not given back (KILL: refs(name))",
      "    PL_unregister_atom(ld, name)\n    freePrologFlag(ld, f)\n", "    freePrologFlag(ld, f)\n", [F, K]),
    m("S13DF4-L1 a reader without an engine reads the global table (KILL: current_prolog_flag === f)",
      '_flag_ld(gd::PL_global_data{T}) where {T} =\n    _database_ld(gd)::Union{Nothing, PL_local_data{T}}\n',
      "_flag_ld(gd::PL_global_data{T}) where {T} = nothing\n"),
    m("S13DF4-S1 argv[0] is the path of the shell (KILL rows 5, 6)",
      "_cbytes(something(BaseName(shell), shell)), ", "_cbytes(shell), ", file=O),
    m("S13DF4-S2 the shell writes to the process's descriptors (KILL row 8)",
      "    return all(>=(0), fds) ? fds : (-1, -1, -1) ", "    return (-1, -1, -1) ", file=O),
    m("S13DF4-S3 output and error are exchanged (KILL row 8)",
      "dup_to(fa, Cint(fds[n]), n - 1)", "dup_to(fa, Cint(fds[n == 1 ? 1 : 5 - n]), n - 1)", file=O),
    m("S13DF4-S4 PROLOGCHILD is not set (KILL row 7)",
      'codeunits("PROLOGCHILD=yes")', 'codeunits("PROLOGCHILD=")', file=O),
    m("S13DF4-T1 the terminal's read calls no hook (KILL: calls == 1)",
      "        if !PL_dispatch(gd, ld, s, PL_DISPATCH_WAIT) ", "        if !PL_dispatch(s, PL_DISPATCH_WAIT) ", [F, W], O),
    m("S13DF4-T2 the exception stays pending (KILL: PL_exception == 0)",
      "            Sset_exception(ld, s, PL_exception(ld, 0))\n            copy_source_location!(ld.read_source, oldsrc)\n",
      "            copy_source_location!(ld.read_source, oldsrc)\n", [F, W], O),
]
