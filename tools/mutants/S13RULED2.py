# ORIGINAL: S13RULED2's mutant list, named divergences a Prolog program can see and their rows - a test tool with no twin in swipl-devel.
# NOT RUN (edit-only step).
T = "test/core_lang/test_s13ruled2_wb.jl"
TME = "test/core_lang/test_module_enum_swipl.jl"
TMO = "test/core_lang/test_module_swipl.jl"
TEX = "test/core_lang/test_export_import_swipl.jl"
TRC = "test/db/test_record_swipl.jl"
TR1 = "test/core_lang/test_rec1_swipl.jl"
TFP = "test/core_lang/test_format_predicate_swipl.jl"
TX = "test/thread/test_s13stress_swipl.jl"
TQ = "test/core_lang/test_thr_t7_class_a_swipl.jl"
TOC = "test/files/test_open_close_swipl.jl"
TPF = "test/core_lang/test_prolog_flag_swipl.jl"
TAR = "test/core_lang/test_arith_curfn_swipl.jl"
TIR = "test/files/test_iri_open_swipl.jl"
TTM = "test/files/test_tmp_files_swipl.jl"
TNU = "test/library/test_s13nulterm_swipl.jl"
TFO = "test/core_lang/test_format_swipl.jl"
TARGETS = [T, TME, TMO, TEX, TRC, TR1, TFP, TX, TQ, TOC, TPF, TAR, TIR, TTM, TNU, TFO]


def m(i, file, old, new, targets):
    return dict(id="S13RULED2-" + i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("1 the walk of the modules answers the last one for every name (KILL g_modules)", "src/pl-modul.jl",
      "                c = table.modules[Int(v)]\n", "                c = table.modules[end]\n", [T, TME]),
    m("2 the exports are walked from the last one (KILL g_exports)", "src/pl-modul.jl",
      "    for key in m.public_order\n", "    for key in reverse(collect(m.public_order))\n", [T, TMO, TEX]),
    m("3 current_key/1 answers the last key for every key (KILL g_keys)", "src/pl-rec.jl",
      "            more || break\n            rl = gd.record_lists_order[Int(sv)]\n", "            more || break\n            rl = gd.record_lists_order[end]\n", [T, TRC, TR1]),
    m("4 recorded/3 answers the last key for every key (KILL g_records)", "src/pl-rec.jl",
      "                    rl = gd.record_lists_order[Int(sv)]\n",
      "                    rl = gd.record_lists_order[end]\n", [T, TRC, TR1]),
    m("5 current_format_predicate/2 walks its table from the last entry (KILL g_format)", "src/os/pl-fmt.jl",
      "        proc = tbl[Int(tv)][2]\n", "        proc = tbl[end + 1 - Int(tv)][2]\n", [T, TFP]),
    m("6 the next mutex is the last one (KILL g_mutexes)", "src/pl-mutex.jl",
      "    for s in (x + 1):length(refs)\n", "    for s in length(refs):-1:(x + 1)\n", [T, TX]),
    m("7 the streams are walked from the last one (KILL g_streams)", "src/os/pl-file.jl",
      "    streams = IOSTREAM[s for s in _query_gd(ld).stream_table if s !== nothing]\n",
      "    streams = reverse(IOSTREAM[s for s in _query_gd(ld).stream_table if s !== nothing])\n", [T, TOC, TX]),
    m("8 the prolog flags are walked from the last one (KILL g_pflags)", "src/os/pl-prologflag.jl",
      "                i = e.next\n", "                i = length(tab.entries) + 1 - e.next\n", [T, TPF]),
    dict(m("9 the first evaluable functor is left out of the enumeration (KILL g_function)", "src/pl-arith.jl",
      "        if PL_is_variable(ld, head)\n            i = 0\n", "        if PL_is_variable(ld, head)\n            i = 1\n", [T, TAR]),
         equivalent="`i` of this branch (first call, variable argument) is read only by `i = max(i, 1)` below it in "
             "pl_current_arithmetic_function1_va (src/pl-arith.jl): 0 and 1 both give 1, index 0 being no functor. No other "
             "branch passes here, so no answer, error or redo context differs."),
    m("10 a failed IRI hook is given an errno (KILL g_iri)", "src/os/pl-file.jl",
      "        errno = 0\n        if file_name_is_iri(path) != 0\n", "        errno = 13\n        if file_name_is_iri(path) != 0\n", [T, TIR]),
    m("11 an invalid tmp_dir answers another errno (KILL g_tmp)", "src/os/pl-os.jl",
      "    verify_tmp_dir(ld, tmpdir) || return ENOENT\n", "    verify_tmp_dir(ld, tmpdir) || return ENAMETOOLONG\n", [T, TTM, TNU]),
    m("12 the big integer is printed with a digit more (KILL g_digits)", "src/os/pl-fmt.jl",
      "    return _fmt_print_mpf!(out, mpf, how, arg)\nend\n\n\"The `~Ng` of a rational",
      "    return _fmt_print_mpf!(out, mpf, how, arg + 1)\nend\n\n\"The `~Ng` of a rational", [T, TFO]),
    m("13 the mpf of a rational does not grow with the digits (KILL g_digits)", "src/os/pl-fmt.jl",
      "    fbits = ndigits(iv; base=2) + 4 * arg ", "    fbits = ndigits(iv; base=2) ", [T, TFO]),
]
