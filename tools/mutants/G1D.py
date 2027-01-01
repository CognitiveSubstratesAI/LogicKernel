# ORIGINAL: G1-D's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/G1D.py - the mutation battery of the stack shifter's sizes (pl-gc.c nextStackSizeAbove, nextStackSize,
# new_stack_size, needStack, grow_stacks, growStacks, f_ensureStackSpace at 18168e62: src/pl-gc.jl, src/pl-alloc.jl
# `hasStackSpace`/`ensureGlobalSpace`, src/pl-gcdriver.jl `shiftTightStacks!`, src/pl-prims.jl `_size_stack`, src/pl-setup.jl
# `allocStacks!`). Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. Nothing
# was compiled or run when this list was written (edit-only step): no row names the test it is expected to fail; the verdicts
# are the battery's. Every `old` was counted to occur exactly once in its file (mutchk).
# TARGETS (audit D-0238): every mutated line sits on the path of EVERY stack growth (the local stack's through `growLocalSpace`,
# the global stack's through `ensureGlobalSpace`, the trim after an overflow through `trimStacks!`) and of
# `statistics/2`'s sizes, so each mutant names every test file that grows, trims or measures a stack: the G1-D rows, the
# stack-limit and overflow rows, the shift and trim counters, the collector's driver and wiring (which grows after a
# collection: `shiftTightStacks!`) and the FLI's queries. Cheap files first: the driver stops at the first that fails.
TARGETS = [
    "test/core_lang/test_g1d_swipl.jl",
    "test/core_lang/test_stack_limit.jl",
    "test/core_lang/test_local_stack.jl",
    "test/core_lang/test_words.jl",
    "test/core_lang/test_stack_overflow_swipl.jl",
    "test/core_lang/test_shift_counters_swipl.jl",
    "test/core_lang/test_trim_stacks_swipl.jl",
    "test/core_lang/test_overflow_context_swipl.jl",
    "test/core_lang/test_q10_swipl.jl",
    "test/core_lang/test_prolog_flag_swipl.jl",
    "test/core_lang/test_gc_stats_swipl.jl",
    "test/core_lang/test_gc_driver.jl",
    "test/core_lang/test_g1gc_safe_points.jl",
    "test/core_lang/test_gc_upstream_swipl.jl",
    "test/core_lang/test_gc_leak_reset_upstream_swipl.jl",
    "test/foreign/test_query.jl",
    "test/core_lang/test_gc_frames.jl",
    "test/core_lang/test_g1c_wiring_swipl.jl",
]
# G1-D4/D5 (audit D-0238): the callers' overflow arms are reached by every file that copies, throws, factorizes, reads an attvar
# dict, updates a dict or unifies a trie term, besides the stack files above: those files, cheapest first after the G1-D rows.
_COPY = ["test/core_lang/test_copy_term4_swipl.jl", "test/core_lang/test_exception.jl", "test/core_lang/test_ball_cells.jl",
         "test/core_lang/test_catch_swipl.jl", "test/core_lang/test_occurs_check.jl", "test/core_lang/test_arith_swipl.jl",
         "test/compile/test_body_code_swipl.jl"]
_DICT = ["test/core_lang/test_dict_preds_swipl.jl", "test/core_lang/test_dict_set_swipl.jl",
         "test/core_lang/test_read_dict_swipl.jl"]
_FACT = ["test/core_lang/test_numbervars_cells.jl", "test/core_lang/test_p1_swipl.jl", "test/core_text/test_write_swipl.jl",
         "test/core_text/test_canonical_readatom_swipl.jl"]
_TRIE = ["test/core_lang/test_trie_swipl.jl", "test/core_lang/test_trie_gen_swipl.jl", "test/core_lang/test_trie_preds_swipl.jl",
         "test/core_lang/test_trie_attvar_swipl.jl", "test/core_lang/test_trie_compiled_swipl.jl",
         "test/core_lang/test_tabling_variant_swipl.jl", "test/core_lang/test_tabling_answers_swipl.jl",
         "test/db/test_boot_image_swipl.jl"]
STACK_TARGETS = list(TARGETS)
G1D4_TARGETS = STACK_TARGETS + _COPY + _DICT + _FACT + _TRIE
WAM_GROW = ["test/core_lang/test_s13mut13.jl"]      # one call over a full stack
# rows named to the one file whose testset asserts what they break: with STACK_TARGETS the run without a fault was cut at 100 minutes
DRIVER = ["test/core_lang/test_gc_driver.jl"]       # "tight, shiftTightStacks!": the sizes and the trail shift count
G1D4_ROWS = ["test/core_lang/test_g1d_swipl.jl"]    # "G1-D4: ... '$factorize_term' ... grow past the modelled global size"
TARGETS = G1D4_TARGETS + WAM_GROW
# a fault that ends the process while a database boots (exit 134) needs the booting child first (run 52358535157)
BOOT = ["test/core_lang/test_boot_child.jl"]
TARGETS = BOOT + TARGETS
G = "src/pl-gc.jl"
A = "src/pl-alloc.jl"
D = "src/pl-gcdriver.jl"
P = "src/pl-prims.jl"
S = "src/pl-setup.jl"
DI = "src/pl-dict.jl"
F = "src/pl-fli.jl"
R = "src/pl-read.jl"
TR = "src/pl-trie.jl"
W = "src/pl-wam.jl"


def m(i, file, old, new, targets=STACK_TARGETS):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # the constants
    m("G1D-slack-no-header (the allocator's 16-byte header left out)", G,
      "const STACK_NALLOC_SLACK = (4096 - 16) ÷ 8\n", "const STACK_NALLOC_SLACK = 4096 ÷ 8\n"),
    m("G1D-min-free-half", G,
      "const STACK_MIN_FREE = 256\n", "const STACK_MIN_FREE = 128\n"),
    m("G1D-trail-ratio-3", G,
      "const GLOBAL_TRAIL_RATIO = 6\n", "const GLOBAL_TRAIL_RATIO = 3\n"),
    # _sizeStackP / _usedStackP / _stack_reserve
    m("G1D-sizeP-global-no-slack", G,
      "    which === :global && return ld.global_size + STACK_NALLOC_SLACK\n",
      "    which === :global && return ld.global_size\n"),
    m("G1D-sizeP-trail-no-slack", G,
      "    return ld.trail_size + STACK_NALLOC_SLACK\nend\n",
      "    return ld.trail_size\nend\n"),
    m("G1D-usedP-global-no-marker", G,
      "    which === :global && return ld.gTop + 1 + ld.gblob     # the blobs upstream lays below gTop\n",
      "    which === :global && return ld.gTop + ld.gblob     # the blobs upstream lays below gTop\n"),
    m("G1D-usedP-local-max", G,
      "    which === :local && return ld.lTop\n",
      "    which === :local && return ld.lMax\n"),
    m("G1D-reserve-local-no-margin", G,
      "    which === :local && return ld.gc.local_policy.min_free\n",
      "    which === :local && return 0\n"),
    m("G1D-reserve-global-no-min-free", G,
      "    which === :global && return ld.gc.global_policy.min_free\n",
      "    which === :global && return 0\n"),
    # nextStackSizeAbove
    m("G1D-above-1-shift", G,
      "    size = 2 << MSB64(Int64(n))                     # size = (size_t)2 << MSB(n);\n",
      "    size = 1 << MSB64(Int64(n))                     # size = (size_t)2 << MSB(n);\n"),
    m("G1D-above-smallstack-half", G,
      "        size = SMALLSTACK ÷ 8                       #   size = SMALLSTACK;\n",
      "        size = SMALLSTACK ÷ 16                      #   size = SMALLSTACK;\n"),
    # nextStackSize
    m("G1D-next-trim-no-reserve", G,
      "        size = nextStackSizeAbove(_usedStackP(ld, which) + _stack_reserve(ld, which))",
      "        size = nextStackSizeAbove(_usedStackP(ld, which))"),
    m("G1D-next-trim-no-clamp", G,
      "        if size > _sizeStackP(ld, which)\n",
      "        if false\n"),
    m("G1D-next-no-minfree", G,
      "        needed = _sizeStackP(ld, which) + minfree + _stack_reserve(ld, which)",
      "        needed = _sizeStackP(ld, which) + _stack_reserve(ld, which)"),
    m("G1D-next-no-reserve", G,
      "        needed = _sizeStackP(ld, which) + minfree + _stack_reserve(ld, which)",
      "        needed = _sizeStackP(ld, which) + minfree"),
    m("G1D-next-over-subtracted", G,
      "            needed += over                          #   needed += (char*)s->top - (char*)s->max;\n",
      "            needed -= over                          #   needed += (char*)s->top - (char*)s->max;\n"),
    # new_stack_size / needStack / _request_bytes
    m("G1D-new-size-trim-ignored", G,
      "    if request != 0\n        return (nextStackSize(ld, which, request), true)\n",
      "    if request > 0\n        return (nextStackSize(ld, which, request), true)\n"),
    m("G1D-new-size-unrequested-updates", G,
      "    return (_sizeStackP(ld, which), false)          # *newsize = sizeStackP(s); return false;\n",
      "    return (_sizeStackP(ld, which) + 512, false)    # *newsize = sizeStackP(s); return false;\n"),
    m("G1D-need-no-reserve", G,
      "=\n    _usedStackP(ld, which) + _stack_reserve(ld, which)\n",
      "=\n    _usedStackP(ld, which)\n"),
    m("G1D-request-bytes-words", G,
      "_request_bytes(r::Int)::Int = r == GROW_TRIM ? -1 : 8 * r\n",
      "_request_bytes(r::Int)::Int = r == GROW_TRIM ? -1 : r\n"),
    # grow_stacks!
    m("G1D-grow-limit-no-local", G,
      "    if tsize + gsize + lsize > ld.stacks_limit      # if ( tsize + gsize + lsize > LD->stacks.limit )\n",
      "    if tsize + gsize > ld.stacks_limit              # if ( tsize + gsize + lsize > LD->stacks.limit )\n"),
    m("G1D-grow-ulocal-no-request", G,
      "        ulocal = 8 * needStack(ld, :local) + _request_bytes(l)",
      "        ulocal = 8 * needStack(ld, :local)"),
    m("G1D-grow-uglobal-no-request", G,
      "        uglobal = 8 * needStack(ld, :global) + _request_bytes(g)",
      "        uglobal = 8 * needStack(ld, :global)"),
    m("G1D-grow-minav-eighth", G,
      "        minav = limit ÷ 4                           # size_t minav = limit/4;\n",
      "        minav = limit ÷ 8                           # size_t minav = limit/4;\n"),
    m("G1D-grow-emergency-none", G,
      "                limit = need + 8 * EMERGENCY_LIMIT  #   limit = need + 1024*1024;\n",
      "                limit = need                        #   limit = need + 1024*1024;\n"),
    m("G1D-grow-emergency-keeps-minav", G,
      "            minav = 0\n",
      "            minav = limit ÷ 4\n"),
    m("G1D-grow-no-trail-share", G,
      "            utrail += uglobal ÷ GLOBAL_TRAIL_RATIO  # utrail += uglobal/GLOBAL_TRAIL_RATIO;\n",
      "            utrail += 0                             # utrail += uglobal/GLOBAL_TRAIL_RATIO;\n"),
    m("G1D-grow-space-test-no-minav", G,
      "        if limit > need && limit - need > minav     # if ( limit > need && (space=limit-need) > minav )\n",
      "        if limit > need                             # if ( limit > need && (space=limit-need) > minav )\n"),
    m("G1D-grow-f-one", G,
      "            f = Float64(limit) / Float64(need)      # double f = (double)limit/(double)need;\n",
      "            f = 1.0                                 # double f = (double)limit/(double)need;\n"),
    m("G1D-grow-global-no-round", G,
      "            gsize = ((gsize_b + 4095) & ~4095) ÷ 8   # ROUND(gsize, 4096)\n",
      "            gsize = gsize_b ÷ 8                      # ROUND(gsize, 4096)\n"),
    m("G1D-grow-local-no-round", G,
      "            lsize = ((lsize_b + 4095) & ~4095) ÷ 8   # ROUND(lsize, 4096)\n",
      "            lsize = lsize_b ÷ 8                      # ROUND(lsize, 4096)\n"),
    m("G1D-grow-trail-size-kept", G,
      "        ld.trail_size = tsize                       # LD->stacks.trail.max\n",
      "        nothing                                     # LD->stacks.trail.max\n", DRIVER),
    m("G1D-grow-trail-shift-uncounted", G,
      """    if t                                            # tsize = stack_nrealloc(tb, tsize)
        ld.shift_status.trail_shifts += 1
""",
      """    if t                                            # tsize = stack_nrealloc(tb, tsize)
        nothing
""", DRIVER),
    m("G1D-grow-global-size-kept", G,
      "        ld.global_size = gsize                      # LD->stacks.global.max\n",
      "        nothing                                     # LD->stacks.global.max\n", BOOT + DRIVER),
    # growStacks: include_spare_stack, reenable_spare_stack
    m("G1D-growStacks-no-spare-request", G,
      "            request += _spare_gap(ld, which)        #   *request += s->def_spare - s->spare;\n",
      "            nothing                                 #   *request += s->def_spare - s->spare;\n"),
    m("G1D-growStacks-reenable-inverted", G,
      "    if room >= _def_spare(ld, which) || room < 0 || rc != BOOLEX_TRUE\n",
      "    if room < _def_spare(ld, which) && rc == BOOLEX_TRUE\n"),
    m("G1D-trim-global-always-trim", G,
      "        elseif _roomStackP(ld, which) < _def_spare(ld, which)\n",
      "        elseif false\n"),
    m("G1D-trim-global-spare-kept", G,
      "        ld.global_spare = 0                         # `_globalMax` counts the spare out\n",
      "        nothing                                     # `_globalMax` counts the spare out\n"),
    # _globalMax / _trailMax
    m("G1D-globalMax-one-word", G,
      "    ld.global_size + STACK_NALLOC_SLACK - 2 - ld.global_spare - ld.gblob\n",
      "    ld.global_size + STACK_NALLOC_SLACK - 1 - ld.global_spare - ld.gblob\n"),
    m("G1D-trailMax-two-words", G,
      "ld.trail_size + STACK_NALLOC_SLACK - 1 - ld.trail_spare\n",
      "ld.trail_size + STACK_NALLOC_SLACK - 2 - ld.trail_spare\n"),
    # hasStackSpace / ensureGlobalSpace (f_ensureStackSpace)
    m("G1D-hasStackSpace-vector-only", A,
      "    _hasGlobalSpace(ld, g + BIND_GLOBAL_SPACE) &&\n",
      "    true &&\n"),
    m("G1D-ensure-forced-gc-skipped", A,
      "    fits && !ld.gc_force && return BOOLEX_TRUE\n",
      """    fits && return BOOLEX_TRUE

"""),
    m("G1D-ensure-no-spare-in-exception", A,
      "        enableSpareStack_global!(ld, true)          # enableSpareStack((Stack)&LD->stacks.global, true)\n",
      "        nothing                                     # enableSpareStack((Stack)&LD->stacks.global, true)\n"),
    m("G1D-ensure-no-growth", A,
      "    rc = growStacks(ld, 0, gmin, tmin)\n",
      "    rc = BOOLEX_TRUE\n"),
    m("G1D5-ensure-zero-request (gmin 0: no growth past an overshoot)", A,
      "        max(gcells, 1)\n",
      "        gcells\n", G1D4_TARGETS),
    m("G1D-ensure-never-raises", A,
      "    return _hasGlobalSpace(ld, gcells) ? TRAIL_OVERFLOW : GLOBAL_OVERFLOW\n",
      "    return BOOLEX_TRUE\n"),
    # G1-D4: the global stack's callers (allocGlobalNoShift, _dict_overflow, has_emergency_space, makeMoreStackSpace's global arm,
    # copy_exception, build_attvar, PL_factorize_term, unify_trie_term, trie_gen_raw, the wam catch-all)
    m("G1D4-noshift-strict", A,
      "    ld.gTop + n <= _globalMax(ld) || return 0       # if ( gTop+n > gMax ) return NULL;\n",
      "    ld.gTop + n < _globalMax(ld) || return 0       # if ( gTop+n > gMax ) return NULL;\n", G1D4_TARGETS),
    m("G1D4-dict-overflow-forced-only", DI,
      "    return ld.gc_force || !fits                     # gTop+n > gMax\n",
      "    return ld.gc_force     # gTop+n > gMax\n", G1D4_TARGETS),
    m("G1D4-emergency-against-limit", F,
      "    lacking = ld.gTop + n - _globalMax(ld)          # ssize_t",
      "    lacking = ld.gTop + n - ld.stacks_limit          # ssize_t", G1D4_TARGETS),
    m("G1D4-makemore-no-global-growth", G,
      "        g = overflow == GLOBAL_OVERFLOW ? 1 : 0\n",
      "        g = 0\n", G1D4_TARGETS),
    m("G1D4-copy-exception-no-retry", F,
      "        makeMoreStackSpace(ld, GLOBAL_OVERFLOW, ALLOW_SHIFT) || break   #",
      "        break   #", G1D4_TARGETS),
    m("G1D4-attvar-room-inverted", R,
      "        ensureGlobalSpace(ld, 1 + 2 + pairs * 6, ALLOW_GC, :build_attvar) &&",
      "        !ensureGlobalSpace(ld, 1 + 2 + pairs * 6, ALLOW_GC, :build_attvar) &&", G1D4_TARGETS),
    m("G1D4-factorize-no-retry", P,
      "        makeMoreStackSpace(ld, rc, ALLOW_GC | ALLOW_SHIFT) || return false\n",
      "        return false\n", G1D4_ROWS),
    m("G1D4-unify-trie-term-no-retry", TR,
      "        makeMoreStackSpace(ld, rcu, ALLOW_GC) || return (false, parent)   #",
      "        return (false, parent)   #", G1D4_TARGETS),
    m("G1D4-trie-gen-no-retry", TR,
      "                    makeMoreStackSpace(ld, rc, ALLOW_GC | ALLOW_SHIFT) && continue\n",
      "                    false && continue\n", G1D4_TARGETS),
    m("G1D4-wam-raise-instead-of-grow", W,
      "        if !hasStackSpace(ld, 0) && !ensureGlobalSpace(ld, 0)  # (1)",
      "        if !hasStackSpace(ld, 0) && !raiseStackOverflow(ld, GLOBAL_OVERFLOW)  # (1)", WAM_GROW),
    # shiftTightStacks! (after a collection)
    m("G1D-tight-no-request", D,
      """        return growStacks(ld, l, g, t)
    else
        clear_unused_stack""",
      """        return growStacks(ld, 0, g, t)
    else
        clear_unused_stack""", DRIVER),
    # statistics/2's sizes
    m("G1D-size-stack-global-vector", P,
      "        _globalMax(ld) + ld.gblob       # gMax - gBase (the blobs' room is part of the size)\n",
      "        length(ld.gstack)               # gMax - gBase\n"),
    m("G1D-size-stack-trail-vector", P,
      "        _trailMax(ld)                   # tMax - tBase\n",
      "        length(ld.trail)                # tMax - tBase\n"),
    # the initial modelled size
    m("G1D-initial-global-double", S,
      "    ld.global_size = GLOBAL_INITIAL                         # iglobal",
      "    ld.global_size = 2 * GLOBAL_INITIAL                     # iglobal"),
]

# The file that caught each row (GitHub run 53037696737, 31 December 2026; its starting run was cut at the job's limit, with every file of
# the list to run): a row runs that file alone. The rows of _NOT_REACHED were cut before a verdict; they run the files named there.
_CAUGHT_BY = {
    'test/core_lang/test_boot_child.jl': (
        'G1D-grow-global-size-kept',
    ),
    'test/core_lang/test_g1d_swipl.jl': (
        'G1D-slack-no-header', 'G1D-usedP-local-max', 'G1D-above-1-shift', 'G1D-next-no-minfree', 'G1D-new-size-trim-ignored',
        'G1D-growStacks-reenable-inverted', 'G1D-globalMax-one-word', 'G1D-trailMax-two-words', 'G1D4-noshift-strict',
        'G1D4-dict-overflow-forced-only', 'G1D4-emergency-against-limit', 'G1D4-makemore-no-global-growth', 'G1D4-copy-exception-no-retry',
        'G1D4-unify-trie-term-no-retry', 'G1D4-trie-gen-no-retry', 'G1D-size-stack-global-vector', 'G1D-size-stack-trail-vector',
    ),
    'test/core_lang/test_gc_driver.jl': (
        'G1D-new-size-unrequested-updates',
    ),
    'test/core_lang/test_local_stack.jl': (
        'G1D-min-free-half', 'G1D-reserve-local-no-margin', 'G1D-reserve-global-no-min-free', 'G1D-next-no-reserve', 'G1D-grow-f-one',
        'G1D-grow-local-no-round', 'G1D-growStacks-no-spare-request',
    ),
    'test/core_lang/test_stack_limit.jl': (
        'G1D-trail-ratio-3', 'G1D-need-no-reserve', 'G1D-request-bytes-words', 'G1D-grow-limit-no-local', 'G1D-grow-ulocal-no-request',
        'G1D-grow-uglobal-no-request', 'G1D-grow-emergency-none', 'G1D-grow-emergency-keeps-minav', 'G1D-trim-global-always-trim',
        'G1D-hasStackSpace-vector-only', 'G1D-initial-global-double',
    ),
}
# The rows that lived (GitHub run 53147595508, 1 January 2027, tree 6f3e65977) run the white-box rows on the sizes alone.
_WB = 'test/core_lang/test_s13g1dt_wb.jl'
_NOT_REACHED = [
    ([
        _WB,
    ], (
        'G1D-sizeP-global-no-slack', 'G1D-sizeP-trail-no-slack', 'G1D-usedP-global-no-marker', 'G1D-above-smallstack-half',
        'G1D-next-trim-no-reserve', 'G1D-next-trim-no-clamp', 'G1D-next-over-subtracted', 'G1D-grow-minav-eighth', 'G1D-grow-no-trail-share',
        'G1D-grow-space-test-no-minav', 'G1D-grow-global-no-round', 'G1D-trim-global-spare-kept', 'G1D-ensure-no-spare-in-exception',
        'G1D5-ensure-zero-request', 'G1D-ensure-never-raises',
    )),
    ([
        'test/core_lang/test_boot_child.jl',         # the boot grows the stacks: a fault that ends the process while a database boots
        _WB,
    ], (
        'G1D-ensure-no-growth',
    )),
    ([
        'test/core_lang/test_gc_driver.jl',          # "gc_force at the audited safe points of a small program" caught it in that run
    ], (
        'G1D-ensure-forced-gc-skipped',
    )),
    ([
        'test/core_lang/test_g1gc_safe_points.jl',   # "every SAFE site is reached by its row" caught it in that run
    ], (
        'G1D4-attvar-room-inverted',
    )),
]
_FILES = {i: [t] for t, v in _CAUGHT_BY.items() for i in v} | {i: t for t, v in _NOT_REACHED for i in v}
MUTANTS = [dict(r, targets=_FILES.get(str(r["id"]).split()[0], r.get("targets") or TARGETS)) for r in MUTANTS]
assert set(_FILES) <= {str(r["id"]).split()[0] for r in MUTANTS}
_EQUIVALENT = {
    # src/pl-gc.jl growStacks `g == 0 && _roomStackP(ld, :global) < 0` asks for the same one position: `!_hasGlobalSpace(ld, 0)` is
    # that same room test (src/pl-alloc.jl `_hasGlobalSpace`), so `max(gcells, 1)` and `gcells` reach `grow_stacks!` alike
    'G1D5-ensure-zero-request': "src/pl-gc.jl growStacks asks for 1 itself when the global stack's room is below 0",
}
MUTANTS = [dict(r, equivalent=_EQUIVALENT[str(r["id"]).split()[0]]) if str(r["id"]).split()[0] in _EQUIVALENT else r for r in MUTANTS]
TARGETS = list(dict.fromkeys(t for r in MUTANTS for t in r["targets"]))
