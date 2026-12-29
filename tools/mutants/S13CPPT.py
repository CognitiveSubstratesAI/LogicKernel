# ORIGINAL: S13CPPT's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CPPT.py — the mutation battery of packages/cpp: SWI-cpp2*.jl through upstream's test_cpp.pl, and test_cpp.jl.
# Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13cppt_cpp_upstream.jl"]
R = ["test/library/test_s13cppt_release_wb.jl"]
TARGETS = [*T, *R]
S = "packages/cpp/SWI-cpp2.jl"
A = "packages/cpp/SWI-cpp2-atommap.jl"
O = "packages/cpp/SWI-cpp2-flags.jl"
P = "packages/cpp/test_cpp.jl"

MUTANTS = [
    dict(id="CPPT-S1 PlEx accepts a false return code", file=S, targets=T,
         old="rc == false && PlEx_fail(ld, qid)", new="rc == false && PlWrap_fail(ld, qid)"),
    # R alone: test_cpp.pl reaches the same fault as a second free, which ends the process (no verdict)
    dict(id="CPPT-S2 a context is freed although it was released", file=S, targets=R,
         old="    ctxt.ptr = C_NULL\n    return Int(UInt(ptr))", new="    return Int(UInt(ptr))"),
    dict(id="CPPT-S3 blobs compare by the address alone", file=S, targets=T,
         old="rc = PlBlob_compare_fields(ld, a_data, b_data)", new="rc = 0"),
    dict(id="CPPT-S4 two blobs of the same name are never before one another", file=S, targets=T,
         old="rc = if pa < pb", new="rc = if pb < pa"),
    dict(id="CPPT-A1 another value under a key is accepted", file=A, targets=T,
         old="elseif !_atommap_equal(ld, m, lookup, value)", new="elseif false"),
    dict(id="CPPT-A2 erase leaves the entry", file=A, targets=T,
         old="    delete!(m.entries_, key)\n", new=""),
    dict(id="CPPT-O1 a named bit stays in the rest", file=O, targets=T,
         old="flags &= ~f.second", new="flags &= flags"),
    dict(id="CPPT-P1 a pruned enumeration keeps its reference on the map", file=P, targets=T,
         old="s === nothing || MapStrStr_decr_ref(ld, s.ref)", new="nothing"),
    dict(id="CPPT-P2 the frame is not rewound between two entries", file=P, targets=T,
         old="            PlFrame_rewind(ld, fr)\n        end\n        return FFALSE\n", new="        end\n        return FFALSE\n"),
    dict(id="CPPT-P3 the prefix of a given key is not looked at", file=P, targets=T,
         old="str_starts_with(key_str, prefix_str) || return FFALSE", new="nothing"),
    dict(id="CPPT-P4 unify_zero_0 is bound in user", file=P, targets=T,
         old='e.predicate_name == "unify_zero_0" ? MODULE_system(gd) : MODULE_user(gd)', new="MODULE_user(gd)"),
    dict(id="CPPT-L1 yes and no change places", file="packages/cpp/likes.jl", targets=T,
         old='likes != 0 ? "yes" : "no"', new='likes == 0 ? "yes" : "no"'),
]
