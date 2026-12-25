# ORIGINAL: SUPGAP1's mutant list - no swipl-devel counterpart.
# tools/mutants/SUPGAP1.py - the mutation battery of SUPGAP1 (pl-supervisor.c setSupervisor, sizeof_supervisor, copySuperVisorCode;
# pl-bag.c cleanup_bags). Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's
# (as WRAP1.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent`, `targets`. Written edit-only (no Julia ran);
# the kill each id names is the assertion DESIGNED to fail in T = test/core_lang/test_supgap1.jl (its white-box testsets, named in the id).
# `old` was counted EXACTLY once in its file, `new` differs, by a python3 -I script at the tip of wip/supgap1; RE-FIT any `old` that
# `tools/warm.sh fmt` rewraps.
# TARGETS (audit D-0238): every test file that runs the mutated code. `cleanup_bags` has no caller, so T alone runs it; `setSupervisor!` is called by
# `$c_wrap_predicate` and `sizeof_supervisor` by `sizeof_predicate` since WIRE1 (rows W and Y below). `copySuperVisorCode!` is called by `chainPredicateSupervisor` for a det/1, SSU or transparent meta predicate and
# for a wrapper (`$c_wrap_predicate`): T, test_det_ssu_swipl.jl (S_DET, [S_SSU_DET, S_DET]), test_meta_predicate_swipl.jl (S_MQUAL, S_LMQUAL),
# test_wrap_swipl.jl (the wrapper supervisor is chained). The mutants that would make a det predicate run garbage code list T alone (a
# TIMEOUT is blocking, WRAP1.py LOOPS note).
# WIRE1 (rows W1-W3, Y1-Y2): `$c_wrap_predicate` (src/pl-wrap.jl:331-333) installs its wrapper through `setSupervisor!`, and `sizeof_predicate`
# (src/pl-proc.jl:3104) counts the supervisor through `sizeof_supervisor`. TARGETS for those rows: T, test_wrap_swipl.jl and the two tabling files
# that wrap predicates and read the wrapped supervisor (test_tabling_min_swipl.jl, test_tabling_tb5wrap_swipl.jl); `size` is read by
# test_pr1_swipl.jl (pr99, the size growth row) and test_sys_swipl.jl (the erased-space relation).
# EQUIVALENT, with the code reason:
#   * SUPGAP1-W2, W3: the new wrapper block holds the atom of a closure created a few lines earlier (`unify_closure`, src/pl-wrap.jl:89 pushes a new
#     closure), so no installed supervisor equals it, and `old`/`oldrefs` are read only by `equalSupervisors` (false at its first test) and by
#     `freeSupervisor` (a no-op, src/pl-supervisor.jl:57): the virgin block put in `def.codes` first, and its side table, leave every answer as it is.
#   * SUPGAP1-S5, S6: `freeSupervisor` is a no-op (src/pl-supervisor.jl:57, DIVERGES: the memory is Julia's), so its arguments are never read.
#   * SUPGAP1-C3: `append!` copies the elements of its second argument, so appending a copy appends the same words.
T = "test/core_lang/test_supgap1.jl"
D = "test/core_lang/test_det_ssu_swipl.jl"
M = "test/core_lang/test_meta_predicate_swipl.jl"
W = "test/core_lang/test_wrap_swipl.jl"
TB = "test/core_lang/test_tabling_min_swipl.jl"
TW = "test/core_lang/test_tabling_tb5wrap_swipl.jl"
PR = "test/core_lang/test_pr1_swipl.jl"
SY = "test/core_lang/test_sys_swipl.jl"
W5 = [T, W, TB, TW]
S5 = [T, PR, SY]
TARGETS = [T, D, M, W, TB, TW, PR, SY]
P = "src/pl-supervisor.jl"
B = "src/pl-bag.jl"
WR = "src/pl-wrap.jl"
PC = "src/pl-proc.jl"


def m(id, file, old, new, targets, **kw):
    return dict(id=id, file=file, old=old, new=new, targets=targets, **kw)


APP = "    append!(buf, add)                                   # addMultipleBuffer(buf, add, len, code)\n"
SS_EQ = "        if equalSupervisors(def.code_data, old, oldrefs, codes, crefs)\n            freeSupervisor(def, codes, false)\n        else\n            reconsiderIndexes!(def)\n            def.codes = codes\n            def.codes_crefs = crefs\n            freeSupervisor(def, old, true)\n        end\n"
SZ = "    _shared_supervisor(cd, base) && return 0            # returns 0 for shared static supervisors\n    return length(base) * sizeof(code)                  # size_t size = base[-1]; return size*sizeof(code)\n"

MUTANTS = [
    m("SUPGAP1-C1 copySuperVisorCode! drops the last word of the supervisor it appends (the I_EXIT of a shared block; aimed by T's testsets copySuperVisorCode! and supervisors installed by setDefaultSupervisor: det.codes == [S_DET, S_STATIC, I_EXIT])", P,
      APP, "    append!(buf, add[1:(end - 1)])                      # addMultipleBuffer(buf, add, len, code)\n", [T, D, M, W]),
    m("SUPGAP1-C2 copySuperVisorCode! puts the supervisor in FRONT of the buffer (aimed by T: the S_DET prefix comes first; test_det_ssu_swipl.jl's supervisor-code testset)", P,
      APP, "    prepend!(buf, add)                                  # addMultipleBuffer(buf, add, len, code)\n", [T, D, M, W]),
    m("SUPGAP1-C3 copySuperVisorCode! appends a copy of the supervisor", P,
      APP, "    append!(buf, copy(add))                             # addMultipleBuffer(buf, add, len, code)\n", [T, D, M, W],
      equivalent="`append!` copies the elements of its second argument into the buffer, so a copy of `add` appends the same code words"),
    m("SUPGAP1-C4 copySuperVisorCode! returns the buffer (aimed by T: copySuperVisorCode!(...) === nothing)", P,
      "    append!(buf, add)                                   # addMultipleBuffer(buf, add, len, code)\n    return nothing\n",
      "    append!(buf, add)                                   # addMultipleBuffer(buf, add, len, code)\n    return buf\n", [T]),
    m("SUPGAP1-C5 chainPredicateSupervisor does not copy the supervisor it chains onto (aimed by T: det.codes holds the whole static block; T alone: the det predicate would run a truncated block)", P,
      "            copySuperVisorCode!(codes, post[1])     # copySuperVisorCode(&buf, post)\n",
      "            nothing                                 # copySuperVisorCode(&buf, post)\n", [T]),
    m("SUPGAP1-S1 setSupervisor! reads equalSupervisors the wrong way round (aimed by T's testset setSupervisor!: an equal supervisor keeps the old code)", P,
      SS_EQ, SS_EQ.replace("if equalSupervisors(", "if !equalSupervisors("), [T]),
    m("SUPGAP1-S2 setSupervisor! does not re-decide the indexes (aimed by T: jiti_tried is 0 after an install)", P,
      SS_EQ, SS_EQ.replace("            reconsiderIndexes!(def)\n", ""), [T]),
    m("SUPGAP1-S3 setSupervisor! never installs the new code (aimed by T: one.codes_crefs === other, three.codes === codes)", P,
      SS_EQ, SS_EQ.replace("            def.codes = codes\n", "            def.codes = old\n"), [T]),
    m("SUPGAP1-S4 setSupervisor! keeps the old side table (aimed by T: one.codes_crefs === other)", P,
      SS_EQ, SS_EQ.replace("            def.codes_crefs = crefs\n", "            def.codes_crefs = oldrefs\n"), [T]),
    m("SUPGAP1-S5 setSupervisor! frees the new code of an equal pair as the old one", P,
      SS_EQ, SS_EQ.replace("            freeSupervisor(def, codes, false)\n", "            freeSupervisor(def, old, false)\n"), [T],
      equivalent="src/pl-supervisor.jl:57 - freeSupervisor is a no-op, its arguments are never read"),
    m("SUPGAP1-S6 setSupervisor! frees the old code without lingering", P,
      SS_EQ, SS_EQ.replace("            freeSupervisor(def, old, true)\n", "            freeSupervisor(def, old, false)\n"), [T],
      equivalent="src/pl-supervisor.jl:57 - freeSupervisor is a no-op, its arguments are never read"),
    m("SUPGAP1-Z1 sizeof_supervisor counts a shared block (aimed by T's testset sizeof_supervisor: the nine shared blocks are 0)", P,
      SZ, SZ.replace("_shared_supervisor(cd, base) && return 0 ", "false && return 0                  "), [T]),
    m("SUPGAP1-Z2 sizeof_supervisor counts 4 bytes a code word (aimed by T: [S_TRUSTME, 1] is 16)", P,
      SZ, SZ.replace("length(base) * sizeof(code) ", "length(base) * 4              "), [T]),
    m("SUPGAP1-Z3 sizeof_supervisor counts one word too many (aimed by T: 16, 32 and 3*sizeof(code))", P,
      SZ, SZ.replace("length(base) * sizeof(code)", "(length(base) + 1) * sizeof(code)"), [T]),
    m("SUPGAP1-Z4 sizeof_supervisor reports 8 for a shared block (aimed by T: == 0)", P,
      SZ, SZ.replace("&& return 0 ", "&& return 8 "), [T]),
    m("SUPGAP1-B1 cleanup_bags keeps the bags (aimed by T's testset cleanup_bags: isempty(ld.bags))", B,
      "    empty!(ld.bags)                                 # ld->bags = NULL; clearSegStack(&state->bag_stack)\n",
      "    nothing                                         # ld->bags = NULL; clearSegStack(&state->bag_stack)\n", [T]),
    m("SUPGAP1-B2 cleanup_bags drops only the innermost bag (aimed by T: two bags, then isempty)", B,
      "    empty!(ld.bags)                                 # ld->bags = NULL; clearSegStack(&state->bag_stack)\n",
      "    isempty(ld.bags) || pop!(ld.bags)               # ld->bags = NULL; clearSegStack(&state->bag_stack)\n", [T]),
    m("SUPGAP1-B3 cleanup_bags returns the vector (aimed by T: === nothing)", B,
      "    empty!(ld.bags)                                 # ld->bags = NULL; clearSegStack(&state->bag_stack)\n\n    return nothing\n",
      "    empty!(ld.bags)                                 # ld->bags = NULL; clearSegStack(&state->bag_stack)\n\n    return ld.bags\n", [T]),
    m("SUPGAP1-W1 '$c_wrap_predicate' assigns the wrapper's code and side table directly instead of calling setSupervisor! (aimed by T's testset WIRE1 wrap: jiti_tried is 0 after the wrap)", WR,
      "                def.codes = def.code_data.virgin                # def->codes = SUPERVISOR(virgin)\n                def.codes_crefs = ClauseRef{T}[]                # the closure holds the old side table: virgin has none\n                setSupervisor!(gd, def, codes, crefs)               # setSupervisor(def, codes): virgin never equals `codes`\n",
      "                def.codes = codes                               # def->codes = SUPERVISOR(virgin)\n                def.codes_crefs = crefs                         # the closure holds the old side table: virgin has none\n", W5),
    m("SUPGAP1-W2 '$c_wrap_predicate' does not put the virgin block in def.codes before setSupervisor!", WR,
      "                def.codes = def.code_data.virgin                # def->codes = SUPERVISOR(virgin)\n",
      "                nothing                                         # def->codes = SUPERVISOR(virgin)\n", W5,
      equivalent="src/pl-wrap.jl:331 - the new block names a closure created at src/pl-wrap.jl:89 (unify_closure), so no installed supervisor equals it; `old` is read only by equalSupervisors and the no-op freeSupervisor (src/pl-supervisor.jl:57)"),
    m("SUPGAP1-W3 '$c_wrap_predicate' leaves the old side table in def.codes_crefs before setSupervisor!", WR,
      "                def.codes_crefs = ClauseRef{T}[]                # the closure holds the old side table: virgin has none\n",
      "                nothing                                         # the closure holds the old side table: virgin has none\n", W5,
      equivalent="src/pl-wrap.jl:332 - `oldrefs` is read only after equalSupervisors finds equal code, and the code differs (the closure atom, src/pl-wrap.jl:89)"),
    m("SUPGAP1-Y1 sizeof_predicate counts 8 bytes a code word of every supervisor, a shared block too (aimed by T's testset WIRE1 sizeof_predicate: three and dyn count their clauses only)", PC,
      "    size += sizeof_supervisor(def.code_data, def.codes)     # sizeof_supervisor(def->codes): 0 for a shared block\n",
      "    size += 8 * length(def.codes)                           # sizeof_supervisor(def->codes): 0 for a shared block\n", S5),
    m("SUPGAP1-Y2 sizeof_predicate leaves the supervisor out (aimed by T: one is 16 + clauses, lst 32 + clauses, the wrapped predicate 32 + clauses)", PC,
      "    size += sizeof_supervisor(def.code_data, def.codes)     # sizeof_supervisor(def->codes): 0 for a shared block\n",
      "    nothing                                                 # sizeof_supervisor(def->codes): 0 for a shared block\n", S5),
]
