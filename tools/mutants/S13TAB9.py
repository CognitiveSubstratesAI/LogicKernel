# Mutants of S13TAB9: pl-wam.c dbg_discardChoicesAfter and pl-tabling.c from C line 8853 to its end read against src (NOT RUN when written).
# KILL: each row's comment names the testset that should fail.
C = "test/core_lang/"
WB = C + "test_s13tab9_wb.jl"
TARGETS = [
    WB,
    C + "test_attvar_wakeup.jl",
    C + "test_cleanup_swipl.jl",
    C + "test_g1gc_safe_points.jl",
    C + "test_tabling_idg_swipl.jl",
    C + "test_shared_tables_swipl.jl",
]
WAM = "src/pl-wam.jl"
TAB = "src/pl-tabling.jl"

MUTANTS = [
    # testset "a pending ball outlives a handler whose own ball is a stored value", rows o1 to o5 (b1 to b4 pass under it: the handler's
    # own ball is an atom there, which does not write the bin's side value)
    dict(id="S13TAB9-1 dbg_discardChoicesAfter: the value of the ball is read after the discard",
         file=WAM, targets=TARGETS,
         old="            ld.slot_values[ld.exception_bin + 1] = ball      #",
         new="            ld.slot_values[ld.exception_bin + 1] = _indirect_value(ld, w)      #"),
    # testset "the falsecount is unsigned and may go below zero", rows c2 and c3
    dict(id="S13TAB9-2 idg_node: the falsecount is signed",
         file="src/pl-incl.jl", targets=TARGETS,
         old="    @atomic falsecount::UInt32 ",
         new="    @atomic falsecount::Int "),
    # testset "the fast path of S_TABLED without stack space and without a frame", start_id after the first call
    dict(id="S13TAB9-3 tbl_complete_answer_clause: the space is not asked for",
         file=TAB, targets=TARGETS,
         old="    if hasStackSpace(ld, arity + 1, arity)\n",
         new="    if true\n"),
    # the same testset, the answer `error`
    dict(id="S13TAB9-4 complete_answer_clause_term: the frame is not tested",
         file=TAB, targets=TARGETS,
         old="    fid == 0 && return error\n    variant = PL_new_term_ref(ld)\n",
         new="    variant = PL_new_term_ref(ld)\n"),
]
