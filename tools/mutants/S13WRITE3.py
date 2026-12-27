# ORIGINAL: S13WRITE3's mutant list — writeTerm's signals and levels, write_size/4's own stream, write_term's options (pl-write.c); no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the testset expected to kill it.
T = "test/core_lang/test_s13write3_swipl.jl"
C = "test/core_text/test_write_class_a_swipl.jl"
L = "test/core_lang/test_lb5_swipl.jl"
F = "test/core_text/test_write_family_swipl.jl"
P = "src/pl-write.jl"
TARGETS = [T, C, L, F]


def m(id, old, new, targets=None):
    return dict(id=id, file=P, old=old, new=new, targets=targets or [T])


MUTANTS = [
    m("S13WRITE3-B1 writeTerm handles no signal (KILL rows s1-s12)",
      "    if PL_handle_signals(ld) < 0\n        rc = 0\n    elseif (options.depth += 1)",
      "    if false\n        rc = 0\n    elseif (options.depth += 1)"),
    m("S13WRITE3-B2 writeTerm goes on after a handler's exception (KILL rows s6-s10, s12)",
      "    if PL_handle_signals(ld) < 0\n        rc = 0\n    elseif (options.depth += 1)",
      "    if PL_handle_signals(ld) == -2\n        rc = 0\n    elseif (options.depth += 1)"),
    m("S13WRITE3-B3 a complete dict level keeps its order (KILL 'writeTerm drops the order of a dict level')",
      "        PL_close_foreign_frame(ld, fp.fid)\n        discard_wframe(fp)\n",
      "        PL_close_foreign_frame(ld, fp.fid)\n", [C]),
    m("S13WRITE3-B4 the levels of a write that ends keep their order (KILL 'a write that fails drops the order')",
      "        discard_wframe(frames[base + sp])\n", "", [C]),
    m("S13WRITE3-C1 write_size/4 leaves the exception of its own limit (KILL rows s17, s22: exception, not `no`)",
      "    if lss.width > lss.max_width || height > lss.max_height\n        PL_clear_exception(ld)\n    end\n", "", [T, L]),
    m("S13WRITE3-C2 write_size/4 clears every exception (KILL row s21: `no`, not `oops`)",
      "    if lss.width > lss.max_width || height > lss.max_height\n        PL_clear_exception(ld)\n    end\n",
      "    PL_clear_exception(ld)\n", [T, L]),
    m("S13WRITE3-C3 write_size/4's stream is not wide characters (KILL row s19: the encoding's name)",
      "    s.encoding = ENC_WCHAR\n    Ssetbuffer", "    s.encoding = ENC_UTF8\n    Ssetbuffer", [T, L]),
    m("S13WRITE3-C4 the stream has no write function (KILL every row of write_size/4)",
      "Int, size::Int)::Int =\n    Swrite_lss(lss, mem, from, size)\n", "Int, size::Int)::Int = size\n", [T, L]),
    m("S13WRITE3-C5 a limit is met at the end only (KILL row s17: the count of portray calls)",
      "    if lss.width > lss.max_width || height > lss.max_height\n        return -1\n    end\n", "", [T, C, L]),
    m("S13WRITE3-E1 attributes([]) is refused (KILL row q29)",
      "    if attr === nothing || _is_nil(gd, attr::T)", "    if attr === nothing", [T, F]),
    m("S13WRITE3-E2 blobs([]) is refused (KILL row q30)",
      "    if blobs !== nothing && !_is_nil(gd, blobs::T)", "    if blobs !== nothing", [T, F]),
    m("S13WRITE3-E3 portrayed wins over a later portray (KILL rows q31, q33)",
      "!(vals[9] !== nothing && _portray_is_last(ld, opts))", "true", [T, F]),
    m("S13WRITE3-E4 portray wins over a later portrayed (KILL rows q32, q34)",
      "!(vals[9] !== nothing && _portray_is_last(ld, opts))", "vals[9] === nothing", [T, F]),
    m("S13WRITE3-E5 Name = Value is not read for the order (KILL row q33)",
      "            a === nothing && continue\n            name = a\n        end\n        k = sym_key(name)",
      "            a === nothing && continue\n        end\n        k = sym_key(name)", [T, F]),
    m("S13WRITE3-E6 writeTopTerm does not release its stream (KILL 'writeTopTerm locks its stream')",
      "    Sunlock(options.out)\n\n    return rc\n", "    return rc\n", [T, F]),
]
