# ORIGINAL: MISC1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/MISC1.py - the mutation battery of PORT-MISC1: pl-debug.c's topics and switching (src/pl-debug.jl),
# pl-funct.c's cleanupFunctors and maybe_free_functor_tables (src/pl-funct.jl), pl-pro.c's PL_check_data and data checkers
# (src/pl-pro.jl). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. KILL names
# the testsets of test/core_lang/test_misc1_swipl.jl EXPECTED to fail (by the first words of the testset): nothing was compiled
# or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file (tools: mutchk.py).
# TARGETS (audit D-0238): pl-pro.jl's new functions are reached by test_misc1_swipl.jl only; pl-debug.jl also by test_next3.jl (the
# wrappers) and test_debugpreds_swipl.jl (the registered predicates); the functor-table mutants also name test_functor_table.jl, which
# builds the same table through initFunctors! (the table the mutated function empties).
M = "test/core_lang/test_misc1_swipl.jl"
FT = "test/core_lang/test_functor_table.jl"
T = [M]
TF = [M, FT]
TARGETS = [M, FT]
D = "src/pl-debug.jl"
P = "src/pl-pro.jl"
F = "src/pl-funct.jl"


# pl-debug.jl is also reached from Prolog and by the two wrappers' rows
DEBUG_MORE = ["test/core_lang/test_next3.jl", "test/core_lang/test_debugpreds_swipl.jl"]


def m(i, file, old, new, targets=T):
    if file == D:
        targets = targets + DEBUG_MORE
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # ── the constants and the look-up by name ──
    m("MISC1-max-topic-len (KILL table, from_string)", D,
      "const MAX_TOPIC_LEN = 32\n", "const MAX_TOPIC_LEN = 33\n"),
    m("MISC1-level9 (KILL table, topic names, ^ and *)", D,
      "const DBG_LEVEL9 = 9\n", "const DBG_LEVEL9 = 8\n"),
    m("MISC1-casefold (KILL walk, names)", D,
      "(UInt8('A') <= c <= UInt8('Z')) ? c + UInt8(32) : c",
      "(UInt8('A') <= c <= UInt8('Z')) ? c + UInt8(31) : c"),
    m("MISC1-strncasecmp-always-equal (KILL walk)", D,
      "        ca != cb && return false\n", "        ca != cb && return true\n"),
    m("MISC1-cmplen-no-nul (KILL walk)", D,
      "    cmplen = length(tb) + 1\n", "    cmplen = length(tb)\n"),
    m("MISC1-prefix-cut (KILL walk)", D,
      "        cmplen -= 2\n", "        cmplen -= 1\n"),
    m("MISC1-star-alone (KILL walk, names)", D,
      "    if cmplen > 1 && tb[cmplen - 1] == UInt8('*')", "    if cmplen > 2 && tb[cmplen - 1] == UInt8('*')"),
    m("MISC1-high-code (KILL table, names)", D,
      "        code > high && (high = code)\n", "        code < high && (high = code)\n"),
    # ── strtol ──
    m("MISC1-strtol-no-blank (KILL numbers)", D,
      "(b[i] == UInt8(' ') || UInt8('\\t') <= b[i] <= UInt8('\\r'))",
      "(UInt8('\\t') <= b[i] <= UInt8('\\r'))"),
    m("MISC1-strtol-no-minus (KILL numbers)", D,
      "        neg = b[i] == UInt8('-')\n", "        neg = false\n"),
    m("MISC1-strtol-no-plus (KILL numbers)", D,
      "(b[i] == UInt8('+') || b[i] == UInt8('-'))", "(b[i] == UInt8('-'))"),
    m("MISC1-strtol-sign-only (KILL numbers)", D,
      "    i == start && return (0, 0)\n", "    nothing\n"),
    m("MISC1-level-no-int32-cast (KILL numbers)", D,
      "        gd.debug_level = Int(level % Int32)", "        gd.debug_level = Int(level)"),
    m("MISC1-trailing-junk-is-number (KILL numbers)", D,
      "    if nread > 0 && nread == ncodeunits(topic)", "    if nread > 0"),
    # ── prolog_debug_topic ──
    m("MISC1-no-caret (KILL names ^)", D,
      "        if startswith(topic, '^')\n", "        if false\n"),
    m("MISC1-caret-keeps-flag (KILL names ^)", D,
      "            flag = !flag\n", "            flag = flag\n"),
    m("MISC1-level-code-is-bit (KILL names *, DBG_*)", D,
      "            if code <= DBG_LEVEL9\n", "            if code < DBG_LEVEL9\n"),
    m("MISC1-bit-always-set (KILL names, nodebug)", D,
      "                delete!(gd.debug_topics, code)                  # clear_bit",
      "                push!(gd.debug_topics, code)                    # clear_bit"),
    # ── PL_prolog_debug, PL_prolog_nodebug, cleanupDebug ──
    m("MISC1-prolog-debug-off (KILL C API)", D,
      "    return prolog_debug_topic(gd, topic, true)\n", "    return prolog_debug_topic(gd, topic, false)\n"),
    m("MISC1-prolog-nodebug-on (KILL C API)", D,
      "    return prolog_debug_topic(gd, topic, false)\n", "    return prolog_debug_topic(gd, topic, true)\n"),
    m("MISC1-cleanup-keeps-bits (KILL C API cleanupDebug)", D,
      "    empty!(gd.debug_topics)                                     # free_bitvector\n",
      "    nothing\n"),
    # ── prolog_debug_topic_name ──
    m("MISC1-name-no-cache (KILL topic_name)", D,
      "    code == gd.debug_last_code && return gd.debug_last_name\n", "    nothing\n"),
    m("MISC1-name-cache-code-unset (KILL topic_name)", D,
      "    gd.debug_last_code = code\n", "    nothing\n"),
    m("MISC1-name-cache-name-unset (KILL topic_name)", D,
      "            return gd.debug_last_name = name\n", "            return name\n"),
    m("MISC1-name-code-unsigned (KILL topic_name)", D,
      "Unknown debug code: $(code % Int32)", "Unknown debug code: $(code)"),
    # ── prolog_debug_from_string ──
    m("MISC1-from-string-not-quiet (KILL from_string)", D,
      "    quiet = flag < 0\n", "    quiet = flag < -1\n"),
    m("MISC1-from-string-negate (KILL from_string)", D,
      "    quiet && (flag = ~flag)\n", "    quiet && (flag = -flag)\n"),
    m("MISC1-from-string-long-limit (KILL from_string)", D,
      "        if ncodeunits(buf) < MAX_TOPIC_LEN\n", "        if ncodeunits(buf) <= MAX_TOPIC_LEN\n"),
    m("MISC1-from-string-invalid-always (KILL from_string)", D,
      "        elseif !quiet\n", "        elseif true\n"),
    m("MISC1-from-string-no-early-false (KILL from_string)", D,
      "            if !prolog_debug_topic(gd, buf, flag != 0)\n                quiet && return false\n",
      "            if !prolog_debug_topic(gd, buf, flag != 0)\n                nothing\n"),
    m("MISC1-from-string-keeps-comma (KILL from_string)", D,
      "        spec = SubString(spec, nextind(spec, e))\n", "        spec = SubString(spec, e)\n"),
    m("MISC1-from-string-buf-with-comma (KILL from_string)", D,
      "        buf = SubString(spec, 1, prevind(spec, e))\n", "        buf = SubString(spec, 1, e)\n"),
    # ── prolog_debug/1 ──
    m("MISC1-worker-int-is-text (KILL worker type_error 3)", D,
      "    text = PL_get_chars(ld, t, CVT_ATOM | CVT_STRING | CVT_EXCEPTION)\n",
      "    txt = PL_get_text(ld, t, CVT_ATOM | CVT_STRING | CVT_INTEGER | CVT_EXCEPTION)\n    text = txt === nothing || !PL_mb_text(txt, REP_UTF8) ? nothing : txt.text\n"),
    m("MISC1-worker-inverted (KILL worker)", D,
      "    prolog_debug_topic(_query_gd(ld), topic, flag) && return FTRUE\n",
      "    !prolog_debug_topic(_query_gd(ld), topic, flag) && return FTRUE\n"),
    m("MISC1-worker-domain-name (KILL worker foo)", D,
      "mk_sym(T, :debug_topic)", "mk_sym(T, :debug_topics)"),
    m("MISC1-worker-type-error (KILL worker foo)", D,
      "PL_error(ld, ERR_DOMAIN, mk_sym(T, :debug_topic), t)", "PL_error(ld, ERR_TYPE, mk_sym(T, :debug_topic), t)"),
    # ── pl-pro.c ──
    m("MISC1-check-data-true (KILL PL_check_data)", P,
      "function PL_check_data(ld::PL_local_data{T}, data::term_t)::Bool where {T}\n    return false\n",
      "function PL_check_data(ld::PL_local_data{T}, data::term_t)::Bool where {T}\n    return true\n"),
    m("MISC1-check-data-key (KILL checkers)", P,
      "function check_data(ld::PL_local_data{T}, p::term_t, context::chk_data)::word where {T}\n    return word(0)\n",
      "function check_data(ld::PL_local_data{T}, p::term_t, context::chk_data)::word where {T}\n    return word(1)\n"),
    m("MISC1-chk-data-errors (KILL checkers)", P,
      "chk_data() = chk_data(0, 0, 0)\n", "chk_data() = chk_data(0, 1, 0)\n"),
    m("MISC1-printk-writes (KILL checkers)", P,
      "function printk(\n    ld::PL_local_data{T}, context::chk_data, fm::AbstractString\n)::Nothing where {T}\n    return nothing\n",
      "function printk(\n    ld::PL_local_data{T}, context::chk_data, fm::AbstractString\n)::Nothing where {T}\n    _qlf_Sdprintf!(ld, fm)\n    return nothing\n"),
    m("MISC1-unmark-overwrites (KILL checkers)", P,
      "function unmark_data(ld::PL_local_data{T}, p::term_t)::Nothing where {T}\n    return nothing\n",
      "function unmark_data(ld::PL_local_data{T}, p::term_t)::Nothing where {T}\n    PL_put_integer(ld, p, 0)\n    return nothing\n"),
    # ── pl-funct.c ──
    m("MISC1-cleanup-array-kept (KILL cleanupFunctors)", F,
      "            functors.array[i] = nothing\n", "            functors.array[i] = functors.array[i]\n", TF),
    m("MISC1-cleanup-table-kept (KILL cleanupFunctors)", F,
      "        functors.table = functor_table(0, Union{Nothing, functorDef}[])\n", "        functors.table = functors.table\n", TF),
    m("MISC1-cleanup-unbuilt-only (KILL cleanupFunctors)", F,
      "    if functors.table.buckets != 0                      # table = functorDefTable\n    ",
      "    if functors.table.buckets == 0                      # table = functorDefTable\n    ", TF),
    m("MISC1-free-tables-touches (KILL cleanupFunctors, maybe_free)", F,
      "function maybe_free_functor_tables(functors::functors_t)::Nothing\n    return nothing\n",
      "function maybe_free_functor_tables(functors::functors_t)::Nothing\n    functors.highest = 0\n    return nothing\n", TF),
]
# the baseline runs every file a mutant names (the target rule of tools/mutate_ci.py)
TARGETS = list(dict.fromkeys(TARGETS + [_f for _m in MUTANTS for _f in _m.get("targets", [])]))
