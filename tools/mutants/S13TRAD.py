# ORIGINAL: S13TRAD's mutant list — the readers of GD->options.traditional and PL_action(PL_ACTION_TRADITIONAL); no swipl-devel counterpart.
T = "test/core_lang/test_s13trad_swipl.jl"
T_FLI = "test/core_lang/test_fli_api1_cells.jl"
TARGETS = [T, T_FLI]


def m(id, file, old, new, targets=None):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T])


MUTANTS = [
    m("S13TRAD-M1 module syntax flags ignore the flag (KILL 'module syntax flags')", "src/pl-modul.jl",
      "    if !traditional                                 # !GD->options.traditional",
      "    if true                                         # !GD->options.traditional"),
    m("S13TRAD-M2 lookupModule passes false (KILL 'module syntax flags')", "src/pl-modul.jl",
      "code_data, name, gd.options.traditional, gd.atoms", "code_data, name, false, gd.atoms"),
    m("S13TRAD-O1 '.' and ':=' are defined in traditional mode (KILL 'initOperators!')", "src/pl-op.jl",
      "    if !gd.options.traditional\n", "    if true\n"),
    m("S13TRAD-R1 a quoted atom is never an operator name in traditional mode (KILL 'is_name_token')", "src/pl-read.jl",
      'return if rd.gd.options.traditional ||\n            !unquoted_atom(\n', "return if false || !unquoted_atom(\n"),
    m("S13TRAD-F1 double_quotes stays string (KILL 'initPrologFlags!')", "src/os/pl-prologflag.jl",
      'gd.options.traditional ? "codes" : "string"', 'false ? "codes" : "string"'),
    m("S13TRAD-F2 back_quotes stays codes (KILL 'initPrologFlags!')", "src/os/pl-prologflag.jl",
      'gd.options.traditional ? "symbol_char" : "codes"', 'false ? "symbol_char" : "codes"'),
    m("S13TRAD-F3 the traditional flag stays false (KILL 'initPrologFlags!')", "src/os/pl-prologflag.jl",
      "FT_BOOL | FF_READONLY, gd.options.traditional, 0", "FT_BOOL | FF_READONLY, false, 0"),
    m("S13TRAD-A1 PL_action(TRADITIONAL) does nothing (KILL 'PL_action')", "src/pl-fli.jl",
      "        setTraditional!(gd)                                 # setTraditional()",
      "        nothing                                             # setTraditional()", [T, T_FLI]),
]
