# ORIGINAL: the mutant list of S13REASON (the tcmalloc predicates, atom_text_to_nfc, ssl_applink.h) - no swipl-devel counterpart. NOTHING
# was run when this list was written. Each id names the testset that kills it.
#   tools/mutate.sh run tools/mutants/S13REASON.py
W = "test/core_lang/test_s13reason_wb.jl"
S = "test/library/test_s13reason_applink.jl"
N = "test/core_lang/test_lane_d_swipl.jl"
C = "test/library/test_s13sslt_wb.jl"
F = "test/foreign/test_s13fclass_wb.jl"
V = "test/core_lang/test_privitf.jl"
TARGETS = [W, S, N, C, F, V]
A = "src/pl-alloc.jl"
R = "src/pl-read.jl"
P = "packages/ssl/ssl4pl.jl"


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13REASON-1 initTCMalloc: a small heap counts too (KILL initTCMalloc)", A,
      "in_use > 100000) || return 0", "in_use >= 100000) || return 0", [W]),
    m("S13REASON-2 initTCMalloc: the flag is not set (KILL initTCMalloc)", A,
      "        setPrologFlag(gd, \"malloc\", FT_ATOM, \"tcmalloc\")\n", "", [W]),
    m("S13REASON-3 initTCMalloc: set_malloc/1 without its function (KILL initTCMalloc)", A,
      "    if set != C_NULL\n        _register", "    if true\n        _register", [W]),
    m("S13REASON-4 malloc_property: a property that is not the asked one (KILL a named property)", A,
      "        codeunits(tcmalloc_properties[i]) == s && return i\n", "        return i\n", [W]),
    m("S13REASON-5 malloc_property: the last answer leaves a choice point (KILL enumeration)", A,
      "return pname <= length(tcmalloc_properties) ? PL_retry_address(pname) : FTRUE", "return PL_retry_address(pname)", [W]),
    m("S13REASON-6 malloc_property: the same property again (KILL enumeration)", A,
      "            PL_close_foreign_frame(ld, fid)\n            pname += 1\n", "            PL_close_foreign_frame(ld, fid)\n", [W]),
    m("S13REASON-7 set_malloc: a refused property succeeds (KILL set_malloc/1)", A,
      "(Cstring, Csize_t), name, val) != 0", "(Cstring, Csize_t), name, val) >= 0", [W]),
    m("S13REASON-8 malloc_property/1 is registered as deterministic (KILL S13FCLASS)", A,
      "\"malloc_property\", 1, pl_malloc_property1_va, PL_FA_NONDETERMINISTIC | PL_FA_VARARGS", "\"malloc_property\", 1, pl_malloc_property1_va, PL_FA_VARARGS", [F]),
    m("S13REASON-9 atom_text_to_nfc: a text that is no UTF-8 reaches the hook (KILL atom_text_to_nfc)", R,
      "|| isascii(text) || !isvalid(text)) && return text", "|| isascii(text)) && return text", [W]),
    m("S13REASON-10 atom_text_to_nfc: nothing is normalised (KILL atom_text_to_nfc)", R,
      "    return hook(text)::String\n", "    return text\n", [W, N]),
    m("S13REASON-11 applink: the entry before (KILL applink)", P,
      "unsafe_load(applink_table, n + 1)", "unsafe_load(applink_table, n)", [S]),
    m("S13REASON-12 app_fopen: the table's function is not used (KILL app_fopen and app_fclose)", P,
      "    f_fopen != C_NULL &&\n        return ccall(f_fopen", "    false &&\n        return ccall(f_fopen", [S]),
    m("S13REASON-13 app_fclose: the table's function is not used (KILL app_fopen and app_fclose)", P,
      "    f_fclose != C_NULL && return ccall(f_fclose", "    false && return ccall(f_fclose", [S]),
    m("S13REASON-14 app_fopen: no file is opened (KILL the certificates of a file)", P,
      "    return ccall(:fopen, Ptr{Cvoid}, (Ptr{UInt8}, Cstring), name, mode)", "    return C_NULL", [S, C]),
    m("S13REASON-15 addAtomicList: the next element is written over this one (KILL pl-privitf.c unifyList)", "src/pl-string.jl",
      "    ctx.gstore += 3\n", "", [V]),
]
