# ORIGINAL: GAPA's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/GAPA.py - the mutation battery of globalBlob, malloc_property/1 and set_malloc/1 (pl-alloc.c: src/pl-alloc.jl). Format:
# tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant no
# test can tell from the original. KILL names the testsets of test/test_gapa.jl EXPECTED to fail: nothing was compiled or run.
# TARGETS (audit D-0238): globalBlob has no caller in the kernel and the two predicates are not registered, so the mutated code runs in
# test/test_gapa.jl alone; GAPA-R1 (the registration table) is loaded at every boot, so it also names test_q10_swipl.jl (trim_heap, thread_idle).
T = ["test/test_gapa.jl"]
TARGETS = T + ["test/core_lang/test_q10_swipl.jl"]
F = "src/pl-alloc.jl"


def m(i, old, new, targets=T, equivalent=None):
    d = dict(id=i, file=F, targets=targets, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    m("GAPA-G1 lw rounds down for a multiple of 8 (KILL: globalBlob rows (8,2,8),(16,3,8))",
      "lw = (len + sizeof(word)) ÷ sizeof(word)", "lw = (len + sizeof(word) - 1) ÷ sizeof(word)"),
    m("GAPA-G2 pad one too many (KILL: globalBlob padHdr)",
      "pad = lw * sizeof(word) - len ", "pad = lw * sizeof(word) - len + 1 "),
    m("GAPA-G3 room test asks lw cells (KILL: globalBlob no room is NULL)",
      "ensureGlobalSpace(ld, 2 + lw) || return 0", "ensureGlobalSpace(ld, lw) || return 0"),
    m("GAPA-G4 room test not a condition (KILL: globalBlob no room is NULL)",
      "ensureGlobalSpace(ld, 2 + lw) || return 0", "ensureGlobalSpace(ld, 2 + lw)"),
    m("GAPA-G5 one cell less laid (KILL: globalBlob gTop)",
      "p = allocGlobalCells!(ld, 2 + lw)", "p = allocGlobalCells!(ld, 1 + lw)"),
    m("GAPA-G6 closing header 0 (KILL: globalBlob p+lw+1)",
      "ld.gstack[p + lw + 1] = m ", "ld.gstack[p + lw + 1] = word(0) "),
    m("GAPA-G7 opening header 0 (KILL: globalBlob p)",
      "ld.gstack[p] = m ", "ld.gstack[p] = word(0) "),
    m("GAPA-G8 pad word holds the header (KILL: globalBlob p+lw is 0)",
      "ld.gstack[p + lw] = word(0) ", "ld.gstack[p + lw] = m "),
    m("GAPA-G9 pad word not stored",
      "ld.gstack[p + lw] = word(0) ", "nothing ",
      equivalent="allocGlobalCells! (src/pl-alloc.jl) stores word(0) (setVar) in every cell it lays, so the pad word is 0 before the store"),
    m("GAPA-G10 tag always the float's (KILL: globalBlob TAG_STRING rows)",
      "m = mkBlobHdr(lw, pad, tag) ", "m = mkBlobHdr(lw, pad, TAG_FLOAT) "),
    m("GAPA-S6 a table name misspelt (KILL: malloc_property table row, heap_size lookups)",
      '"generic.heap_size",\n    "tcmalloc.max', '"generic.heap_sizes",\n    "tcmalloc.max'),
    m("GAPA-R1 malloc_property/1 in the registered table (KILL: malloc_property table row)",
      '    PL_extension("trim_heap", 0, pl_trim_heap0_va, PL_FA_VARARGS)\n)',
      '    PL_extension("trim_heap", 0, pl_trim_heap0_va, PL_FA_VARARGS),\n    PL_extension("malloc_property", 1, pl_malloc_property1_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS)\n)',
      targets=TARGETS),
    m("GAPA-P1 enumeration starts at the 2nd name (KILL: malloc_property enumerates)",
      "k = 1                                   # pname", "k = 2                                   # pname"),
    m("GAPA-P2 arity >= 1 is a lookup (KILL: malloc_property arity-2 row)",
      "if na !== nothing && na[2] == 1             # PL_get", "if na !== nothing && na[2] >= 1             # PL_get"),
    m("GAPA-P3 name compared for inequality (KILL: malloc_property given name)",
      "if s == pname                   # streq", "if s != pname                   # streq"),
    m("GAPA-P4 no retry for the last name before the table's end (KILL: malloc_property 3rd answer is a retry)",
      "k <= n && return PL_retry_address(k) ", "k < n && return PL_retry_address(k) "),
    m("GAPA-P5 retry state skips a name (KILL: malloc_property 2nd answer)",
      "k += 1                          # pname++", "k += 2                          # pname++"),
    m("GAPA-P8 lookup succeeds whatever the value (KILL: malloc_property value 5)",
      "return PL_unify_int64(ld, a, val) ? FTRUE : FFALSE ", "return FTRUE "),
    m("GAPA-P11 the cut of a retry fails (KILL: malloc_property cut)",
      "        return FTRUE\n    end\n\n    n = length(tcmalloc_properties)",
      "        return FFALSE\n    end\n\n    n = length(tcmalloc_properties)"),
    m("GAPA-N1 set_malloc takes arity >= 1 (KILL: set_malloc type_error for arity 2)",
      "if na !== nothing && na[2] == 1                 # PL_get", "if na !== nothing && na[2] >= 1                 # PL_get"),
    m("GAPA-N2 name compared for inequality (KILL: set_malloc log)",
      "if s == pname                       # streq", "if s != pname                       # streq"),
    m("GAPA-N3 setter's refusal not asked (KILL: set_malloc permission_error rows)",
      "setnum(pname, val) && return FTRUE", "return FTRUE"),
    m("GAPA-N4 refusal is a type_error (KILL: set_malloc permission_error)",
      'PL_permission_error(ld, "set", "malloc_property", prop)', 'PL_type_error(ld, "malloc_property", prop)'),
    m("GAPA-N5 unknown name is a type_error (KILL: set_malloc domain_error)",
      'PL_domain_error(ld, "malloc_property", prop) ? FTRUE : FFALSE', 'PL_type_error(ld, "malloc_property", prop) ? FTRUE : FFALSE'),
    m("GAPA-N6 size error does not stop the call (KILL: set_malloc size checked first)",
      "val === nothing && return FFALSE\n        if s !== nothing", "if s !== nothing"),
]
