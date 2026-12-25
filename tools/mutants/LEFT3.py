# ORIGINAL: LEFT3's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFT3.py — the mutation battery of LEFT3 (pl-prologflag.c: setFileNameCaseHandlingName and
# setFileNameCaseHandling), run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format:
# tools/mutate_drive.py's (as LEFT2.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# Killed by test/core_lang/test_left3_file_name_case.jl (testsets l01..l05, named in each id's KILL).
# The `old` strings are written against the source as the coding agent left it, BEFORE `tools/warm.sh fmt` ran: RE-FIT any
# that fmt rewraps (mutate_drive.py refuses a string that does not occur exactly once).
# TARGETS (audit D-0238): the two functions are called by set_flag_value only (`set_prolog_flag` reaches it), so the step's own
# file and the two files that set flags through `set_flag_value` (test_set_flag_swipl.jl, test_prolog_flag_swipl.jl) are the
# files that exercise the mutated code; the step's file is the only one that reaches the file_name_case_handling branch.
# NOT LISTED: none; every line of the two functions has a row.
TARGETS = [
    "test/core_lang/test_left3_file_name_case.jl",
    "test/core_lang/test_set_flag_swipl.jl",
    "test/core_lang/test_prolog_flag_swipl.jl",
]
C = "src/os/pl-prologflag.jl"
MUTANTS = [
    dict(id="LEFT3-M1 case_sensitive does not set the case bit (KILL l01, l03, l05)", file=C,
         old="        setPrologFlagMask!(ld, PLFLAG_FILE_CASE)\n        setPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)\n",
         new="        setPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)\n"),
    dict(id="LEFT3-M2 case_sensitive does not set the preserving bit (KILL l01, l03, l05)", file=C,
         old="        setPrologFlagMask!(ld, PLFLAG_FILE_CASE)\n        setPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)\n",
         new="        setPrologFlagMask!(ld, PLFLAG_FILE_CASE)\n"),
    dict(id="LEFT3-M3 case_preserving does not set the preserving bit (KILL l01 from a start with it clear)", file=C,
         old="        setPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)\n        clearPrologFlagMask!(ld, PLFLAG_FILE_CASE)\n",
         new="        clearPrologFlagMask!(ld, PLFLAG_FILE_CASE)\n"),
    dict(id="LEFT3-M4 case_preserving does not clear the case bit (KILL l01 from a start with it set)", file=C,
         old="        setPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)\n        clearPrologFlagMask!(ld, PLFLAG_FILE_CASE)\n",
         new="        setPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)\n"),
    dict(id="LEFT3-M5 case_insensitive does not clear the case bit (KILL l01, l03, l05)", file=C,
         old="    elseif name == \"case_insensitive\"\n        clearPrologFlagMask!(ld, PLFLAG_FILE_CASE)\n",
         new="    elseif name == \"case_insensitive\"\n"),
    dict(id="LEFT3-M6 case_insensitive does not clear the preserving bit (KILL l01, l03, l05)", file=C,
         old="        clearPrologFlagMask!(ld, PLFLAG_FILE_CASE_PRESERVING)\n    else\n",
         new="    else\n"),
    dict(id="LEFT3-M7 another name answers true (KILL l02, l04)", file=C,
         old="        return false\n    end\n    return true\nend\n\n# PORT: pl-prologflag.c setFileNameCaseHandling\n",
         new="        return true\n    end\n    return true\nend\n\n# PORT: pl-prologflag.c setFileNameCaseHandling\n"),
    dict(id="LEFT3-M8 a known name answers false (KILL l01, l03)", file=C,
         old="    end\n    return true\nend\n\n# PORT: pl-prologflag.c setFileNameCaseHandling\n",
         new="    end\n    return false\nend\n\n# PORT: pl-prologflag.c setFileNameCaseHandling\n"),
    dict(id="LEFT3-M9 case_sensitive is matched by prefix (KILL l02: \"case_sensitive \")", file=C,
         old="    if name == \"case_sensitive\"\n",
         new="    if startswith(name, \"case_s\")\n"),
    dict(id="LEFT3-M10 the atom's name is not the one tried: always case_sensitive (KILL l03)", file=C,
         old="setFileNameCaseHandlingName(ld, _atom_name(a))",
         new="setFileNameCaseHandlingName(ld, \"case_sensitive\")"),
    dict(id="LEFT3-M11 the answer of the name setter is read the wrong way round (KILL l03, l04)", file=C,
         old="    if !setFileNameCaseHandlingName(ld, _atom_name(a))\n",
         new="    if setFileNameCaseHandlingName(ld, _atom_name(a))\n"),
    dict(id="LEFT3-M12 the domain error names another domain (KILL l04, l05)", file=C,
         old="ld, ERR_DOMAIN, mk_sym(T, :file_name_case_handling), _flag_atom_ref(ld, a)",
         new="ld, ERR_DOMAIN, mk_sym(T, :file_name_case), _flag_atom_ref(ld, a)"),
    dict(id="LEFT3-M13 the domain error answers true after raising (KILL l04, l05)", file=C,
         old="        return PL_error(\n            ld, ERR_DOMAIN, mk_sym(T, :file_name_case_handling), _flag_atom_ref(ld, a)\n        )\n",
         new="        PL_error(\n            ld, ERR_DOMAIN, mk_sym(T, :file_name_case_handling), _flag_atom_ref(ld, a)\n        )\n        return true\n"),
    dict(id="LEFT3-M14 set_flag_value ignores the setter's answer: a refused atom is stored (KILL l05)", file=C,
         old="            setFileNameCaseHandling(ld, a) || return false\n",
         new="            setFileNameCaseHandling(ld, a)\n"),
    dict(id="LEFT3-M15 set_flag_value does not call the setter for the key (KILL l05)", file=C,
         old="            setFileNameCaseHandling(ld, a) || return false\n",
         new="            nothing\n"),
]
