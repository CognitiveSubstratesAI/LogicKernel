# ORIGINAL: LEFTROWS3's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFTROWS3.py — the mutation battery of LEFTROWS3 (the LEFT rows written on wip/lane-leftrows3): src/pl-read.jl `PL_toupper`,
# `PL_tolower`, `PL_totitle`, `pl_code_class2_va` (`$code_class/2`, registered in `PL_predicates_from_read`); src/pl-modul.jl `initModules!`
# (called by `setupProlog`, src/pl-setup.jl); src/os/pl-prologflag.jl `initClauseIndexing!` (the flag NAMES only). Run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as tools/mutants/DICT.py, LEFTROWS6.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`,
# optional `equivalent`.
# NOT RUN YET (written edit-only, 2026-12-08, NOTHING compiled or run): the KILLs are read off the rows of test/core_text/test_code_class_swipl.jl
# (CC: the 32 code points x 8 classes `_CC_TABLE`, the error pins `_CC_ERR_PINS`, the case pins `_CC_CASE`, the titlecase rows) and of the
# module files named in each id. Every `old` was counted EXACTLY once in its file at the wip/lane-leftrows3 tip by a python3 -I script (a text
# count, no Julia). RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
# NO TEST (recorded as open rows in evidence/LEFTROWS3/state.md, NO mutant written, no expected value invented):
#   * `iargsName` (src/pl-index.jl): no test file calls it (grepped 2026-12-08 over src/*.jl src/os/*.jl test/*.jl test/*/*.jl: only src and the manifest).
#   * `ci_is_flag`, `ci_get_flag`, the VALUES `initClauseIndexing!` stores and the `ci_*` flag types: no test reads a clause-indexing flag's value
#     (`ci_min_speedup`, `ci_max_var_fraction`, `ci_min_speedup_ratio`, `ci_max_lookahead`, `ci_min_clauses` occur in no test file). test_r2_status.jl
#     only holds `ci_is_flag` in a source snippet of the refusal helper (text, not a call).
#   * `cleanupForeign` (src/pl-load.jl): `= nothing`, nothing to mutate and no caller (cleanupProlog is not ported).
# EXPECTED SURVIVORS (a gap of the rows, not a kill):
#   * LR3-F1..F5 (a `ci_*` flag NAME changed in `initClauseIndexing!`): killed only by the key differential of test_prolog_flag_swipl.jl against
#     `swipl` (swipl_keys/kernel_keys), which runs where `swipl` is on PATH (CI: yes); where it is not, they survive.
# TARGETS (audit D-0238): every mutant lists every test file that exercises its mutated code (grepped 2026-12-08): `$code_class` and PL_to* only
# CC (no other file or source calls them: `code_class` occurs in src/pl-read.jl, the manifest and CC only; `PL_tolower`'s other hits in src/ are
# comments of pl-prims.jl/pl-os.jl/pl-glob.jl and `_pl_tolower`); `initModules!` runs in `setupProlog`, which every database (booted copy
# included) is made from, so every test file reaches it: the list is the files that READ the table's order and identity (module_path, module_swipl,
# module_enum, context_module), the file that compares fresh `setupProlog` databases (gd_template) and the three-type file; the files that only use
# a booted database as a base are not listed (a full run of the suite per mutant is not what TARGETS are for).
# test/test_type_discipline.jl (the three term types) is in every list as the neighbours'.
CC = "test/core_text/test_code_class_swipl.jl"
TT = "test/test_type_discipline.jl"
MP = "test/core_lang/test_module_path.jl"
MS = "test/core_lang/test_module_swipl.jl"
ME = "test/core_lang/test_module_enum_swipl.jl"
MC = "test/core_lang/test_context_module_swipl.jl"
GT = "test/db/test_gd_template.jl"
PF = "test/core_lang/test_prolog_flag_swipl.jl"
CCT = [CC, TT]
MODT = [MP, MS, ME, MC, GT, TT]
TARGETS = [CC, MP, MS, ME, MC, GT, PF, TT]    # the baseline's targets (mutate_ci.py plan reads TARGETS): every file a mutant lists
PR = "src/pl-read.jl"
PM = "src/pl-modul.jl"
PL = "src/os/pl-prologflag.jl"
MUTANTS = [
    # ── pl-read.c PL_toupper, PL_tolower, PL_totitle ──
    dict(id="LR3-U1 PL_toupper returns its argument (KILL CC `PL_toupper(97) == 65` and the 18 case rows)", file=PR, targets=CCT,
         old="PL_toupper(chr::Int)::Int = pl_toupper(chr)\n",
         new="PL_toupper(chr::Int)::Int = chr\n"),
    dict(id="LR3-U2 PL_toupper lower-cases (KILL CC `PL_toupper(97) == 65`)", file=PR, targets=CCT,
         old="PL_toupper(chr::Int)::Int = pl_toupper(chr)\n",
         new="PL_toupper(chr::Int)::Int = pl_tolower(chr)\n"),
    dict(id="LR3-U3 PL_tolower returns its argument (KILL CC `PL_tolower(65) == 97` and the case rows)", file=PR, targets=CCT,
         old="PL_tolower(chr::Int)::Int = pl_tolower(chr)\n",
         new="PL_tolower(chr::Int)::Int = chr\n"),
    dict(id="LR3-U4 PL_tolower upper-cases (KILL CC `PL_tolower(97) == 97`: 97 upper-cases to 65)", file=PR, targets=CCT,
         old="PL_tolower(chr::Int)::Int = pl_tolower(chr)\n",
         new="PL_tolower(chr::Int)::Int = pl_toupper(chr)\n"),
    dict(id="LR3-U5 PL_totitle returns the upper case: the digraph 0x1c4/0x1c6 give 0x1c4/0x1c4 (KILL CC `PL_totitle(0x1c4) == 0x1c5`, `(0x1c6) == 0x1c5`)", file=PR, targets=CCT,
         old="PL_totitle(chr::Int)::Int = pl_totitle(chr)\n",
         new="PL_totitle(chr::Int)::Int = pl_toupper(chr)\n"),
    dict(id="LR3-U6 PL_totitle returns its argument (KILL CC `PL_totitle(97) == 65`, `(233) == 201`)", file=PR, targets=CCT,
         old="PL_totitle(chr::Int)::Int = pl_totitle(chr)\n",
         new="PL_totitle(chr::Int)::Int = chr\n"),
    # ── pl-read.c code_class as pl_code_class2_va: the class of each branch ──
    dict(id="LR3-C1 $code_class: `layout` tests the symbol class (KILL CC the table's `10`/`32`/`8232` rows: [layout] comes back [])", file=PR, targets=CCT,
         old="        rc = PlBlankW(code)\n",
         new="        rc = PlSymbolW(code)\n"),
    dict(id="LR3-C2 $code_class: `symbol` tests the solo class (KILL CC the `36`/`43`/`45`/`46`/`92` rows)", file=PR, targets=CCT,
         old="        rc = PlSymbolW(code)\n    elseif c == \"solo\"\n",
         new="        rc = PlSoloW(code)\n    elseif c == \"solo\"\n"),
    dict(id="LR3-C3 $code_class: `solo` tests the punct class (KILL CC the `33`/`37`/`59` rows)", file=PR, targets=CCT,
         old="        rc = PlSoloW(code)\n    elseif c == \"punct\"\n",
         new="        rc = PlPunctW(code)\n    elseif c == \"punct\"\n"),
    dict(id="LR3-C4 $code_class: `punct` tests the solo class (KILL CC the `40`/`44`/`124` rows)", file=PR, targets=CCT,
         old="        rc = PlPunctW(code)\n    elseif c == \"upper\"\n",
         new="        rc = PlSoloW(code)\n    elseif c == \"upper\"\n"),
    dict(id="LR3-C5 $code_class: `upper` tests the id_start class (KILL CC the `97`/`233` rows gain [upper])", file=PR, targets=CCT,
         old="        rc = PlUpperW(code)\n",
         new="        rc = PlIdStartW(code)\n"),
    dict(id="LR3-C6 $code_class: `id_start` tests the id_continue class (KILL CC the `49`/`1632` rows gain [id_start])", file=PR, targets=CCT,
         old="        rc = PlIdStartW(code)\n    elseif c == \"id_continue\"\n",
         new="        rc = PlIdContW(code)\n    elseif c == \"id_continue\"\n"),
    dict(id="LR3-C7 $code_class: `id_continue` tests the id_start class (KILL CC the `49`/`1632` rows lose [id_continue])", file=PR, targets=CCT,
         old="        rc = PlIdContW(code)\n    elseif c == \"invalid\"\n",
         new="        rc = PlIdStartW(code)\n    elseif c == \"invalid\"\n"),
    dict(id="LR3-C8 $code_class: `invalid` tests the layout class (KILL CC the `0`/`127`/`160`/`12288` rows)", file=PR, targets=CCT,
         old="        rc = PlInvalidW(code)\n",
         new="        rc = PlBlankW(code)\n"),
    dict(id="LR3-C9 $code_class answers the inverse of the class (KILL CC every table row)", file=PR, targets=CCT,
         old="    return rc ? FTRUE : FFALSE\nend\n\n# PORT: pl-read.c $qq_open as pl_qq_open2_va",
         new="    return rc ? FFALSE : FTRUE\nend\n\n# PORT: pl-read.c $qq_open as pl_qq_open2_va"),
    dict(id="LR3-C10 $code_class: an unknown category is no error but false (KILL CC `ce_cat`: domain_error(category,foo), `ce_cat_nil`)", file=PR, targets=CCT,
         old="        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :category), A2) ? FTRUE : FFALSE\n",
         new="        return FFALSE\n"),
    dict(id="LR3-C11 $code_class: the domain error names another domain (KILL CC `ce_cat` pins domain_error(category,foo))", file=PR, targets=CCT,
         old="        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :category), A2) ? FTRUE : FFALSE\n",
         new="        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :class), A2) ? FTRUE : FFALSE\n"),
    dict(id="LR3-C12 $code_class: the domain error culprit is the code, not the category (KILL CC `ce_cat` pins domain_error(category,foo), `ce_cat_nil` domain_error(category,[]))", file=PR, targets=CCT,
         old="        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :category), A2) ? FTRUE : FFALSE\n",
         new="        return PL_error(ld, ERR_DOMAIN, mk_sym(T, :category), A1) ? FTRUE : FFALSE\n"),
    dict(id="LR3-C13 $code_class goes on when only one of the two arguments is wrong: an unbound code or category reaches the class test (KILL CC `ce_code_var`, `ce_cat_var`, `ce_atom`: the instantiation and type errors)", file=PR, targets=CCT,
         old="    code === nothing && return FFALSE\n    class = PL_get_atom_ex(ld, A2)\n    class === nothing && return FFALSE\n",
         new="    class = PL_get_atom_ex(ld, A2)\n    (code === nothing && class === nothing) && return FFALSE\n"),
    dict(id="LR3-C14 $code_class accepts `end_of_file` as a code (`eof` true) (KILL CC `ce_eof` pins type_error(character,end_of_file))", file=PR, targets=CCT,
         old="    code = PL_get_char_ex(ld, A1, false)\n    code === nothing && return FFALSE\n    class",
         new="    code = PL_get_char_ex(ld, A1, true)\n    code === nothing && return FFALSE\n    class"),
    dict(id="LR3-C15 $code_class is not registered (KILL CC every row: the goal raises an existence error)", file=PR, targets=CCT,
         old="    PL_extension(\"\\$code_class\", 2, pl_code_class2_va, PL_FA_VARARGS),\n",
         new=""),
    dict(id="LR3-C16 $code_class is registered with arity 1 (KILL CC every row)", file=PR, targets=CCT,
         old="    PL_extension(\"\\$code_class\", 2, pl_code_class2_va, PL_FA_VARARGS),\n",
         new="    PL_extension(\"\\$code_class\", 1, pl_code_class2_va, PL_FA_VARARGS),\n"),
    # ── pl-modul.c initModules as initModules! ──
    dict(id="LR3-I1 initModules! creates a `$dummy` module between `system` and `user`: `user` gets index 3, not 2 (loadable form of the swapped creation order: `user` before `system` raises in _lookupModule! and did not load; KILL test_module_path `(sys.index, user.index) == (1, 2)`; test_module_swipl creation order)", file=PM, targets=MODT,
         old="    system = _lookupModule!(modules, cd, mk_sym(T, :system))    # GD->modules.system = _lookupModule(ATOM_system)\n    user = _lookupModule!(modules, cd, mk_sym(T, :user))        # GD->modules.user   = _lookupModule(ATOM_user)\n",
         new="    system = _lookupModule!(modules, cd, mk_sym(T, :system))    # GD->modules.system = _lookupModule(ATOM_system)\n    _lookupModule!(modules, cd, mk_sym(T, Symbol(\"\\$dummy\")))\n    user = _lookupModule!(modules, cd, mk_sym(T, :user))        # GD->modules.user   = _lookupModule(ATOM_user)\n"),
    dict(id="LR3-I2 initModules! returns the pair swapped: `gd.module_system` is `user` (KILL test_module_path `sys === MODULE_system(gd)`; test_module_swipl)", file=PM, targets=MODT,
         old="    return (system, user)\nend\n",
         new="    return (user, system)\nend\n"),
    dict(id="LR3-I3 initModules! returns `system` as the `user` module too: GD->modules.user is the system module (loadable form of 'no `user` module': a table without `user` raises at the next module and did not load; KILL test_module_path `user === LK.MODULE_user(gd)`, `lk_name(user.atom) === :user`)", file=PM, targets=MODT,
         old="    return (system, user)\nend\n",
         new="    return (system, system)\nend\n"),
    dict(id="LR3-I4 initModules! returns a module named `usr` (made after the real `user`) as GD->modules.user (loadable form of 'user under another name': a table without `user` raises at the next module and did not load; KILL test_module_path `lk_name(user.atom) === :user`, `isCurrentModule(:user) === user`, `length(gd.modules) == 3`)", file=PM, targets=MODT,
         old="    return (system, user)\nend\n",
         new="    return (system, _lookupModule!(modules, cd, mk_sym(T, :usr)))\nend\n"),
    # ── pl-index.c initClauseIndexing as initClauseIndexing!: the flags' NAMES (EXPECTED SURVIVORS where swipl is not on PATH) ──
    dict(id="LR3-F1 initClauseIndexing! defines `ci_min_speedup` under another name (KILL test_prolog_flag_swipl key differential where swipl runs; no row reads the value: NO TEST)", file=PL, targets=[PF, TT],
         old="    setPrologFlag(gd, \"ci_min_speedup\", FT_FLOAT,",
         new="    setPrologFlag(gd, \"ci_min_speedup_\", FT_FLOAT,"),
    dict(id="LR3-F2 initClauseIndexing! defines `ci_max_var_fraction` under another name (as LR3-F1)", file=PL, targets=[PF, TT],
         old="    setPrologFlag(gd, \"ci_max_var_fraction\", FT_FLOAT,",
         new="    setPrologFlag(gd, \"ci_max_var_fractio\", FT_FLOAT,"),
    dict(id="LR3-F3 initClauseIndexing! defines `ci_min_speedup_ratio` under another name (as LR3-F1)", file=PL, targets=[PF, TT],
         old="    setPrologFlag(gd, \"ci_min_speedup_ratio\", FT_FLOAT,",
         new="    setPrologFlag(gd, \"ci_min_speedup_rati\", FT_FLOAT,"),
    dict(id="LR3-F4 initClauseIndexing! defines `ci_max_lookahead` under another name (as LR3-F1)", file=PL, targets=[PF, TT],
         old="    setPrologFlag(gd, \"ci_max_lookahead\", FT_INTEGER,",
         new="    setPrologFlag(gd, \"ci_max_lookahea\", FT_INTEGER,"),
    dict(id="LR3-F5 initClauseIndexing! defines `ci_min_clauses` under another name (as LR3-F1)", file=PL, targets=[PF, TT],
         old="    setPrologFlag(gd, \"ci_min_clauses\", FT_INTEGER,",
         new="    setPrologFlag(gd, \"ci_min_clause\", FT_INTEGER,"),
    dict(id="LR3-F6 initClauseIndexing! is not called by the flag initialisation (KILL test_prolog_flag_swipl key differential where swipl runs: the five ci_* keys are missing)", file=PL, targets=[PF, TT],
         old="    initClauseIndexing!(gd)                             # pl-setup.c:123\n",
         new="    nothing                                             # pl-setup.c:123\n"),
]
