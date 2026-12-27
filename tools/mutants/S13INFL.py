# ORIGINAL: S13INFL's mutant list: no swipl-devel counterpart.
# The two O_INFERENCE_LIMIT arms of next_choice (src/pl-wam.jl deep_backtrack; pl-vmi.c:6874-6882, :6941-6949) and two readers of module
# `user`'s var_prefix (src/pl-read.jl is_name_token, src/os/pl-tai.jl %Z). Format: tools/mutate_drive.py's. Run once, in CI.
# NOT RUN: every KILL is an EXPECTATION read off swipl's pinned rows (test_depth_limit_swipl.jl il30-il39, test_tai_format_swipl.pl t20, t21).
TL = [
    "test/core_lang/test_depth_limit_swipl.jl",
    "test/core_lang/test_depth_limit_undo_swipl.jl",
    "test/core_lang/test_catch_swipl.jl",
    "test/core_lang/test_cleanup_swipl.jl",
]
TF = ["test/core_text/test_tai_format_swipl.jl"]
TR = TF + ["test/core_text/test_read_term_swipl.jl"]
TARGETS = TL + TR
W = "src/pl-wam.jl"
CMP = """            if reinterpret(UInt64, ld.statistics.inferences) >=
                reinterpret(UInt64, ld.inference_limit_limit)
"""
OFF = "            if false\n"
GT = CMP.replace(">=", ">")
JUMP = "        if (@atomic :monotonic ld.alerted) != 0                          # if ( unlikely(LD->alerted) )\n"
CLAUSE = """                ld.exception_term != 0 && @goto b_throw # THROW_EXCEPTION
            end
"""
CALL = """                @SAVE_REGISTERS(QID)
                raiseInferenceLimitException(gd, ld)
                @LOAD_REGISTERS(QID)
                if ld.exception_term != 0
"""
MUTANTS = [
    dict(id="S13INFL-J1 a resumed jump does not check the limit (KILL il38, il33)", file=W, targets=TL,
         old=JUMP + CMP, new=JUMP + OFF),
    dict(id="S13INFL-J2 a resumed jump passes the limit by one (KILL il38: L=1 answers 9)", file=W, targets=TL,
         old=JUMP + CMP, new=JUMP + GT),
    dict(id="S13INFL-J3 the ball of a resumed jump is not thrown (KILL il30)", file=W, targets=TL,
         old=JUMP + CMP + CALL, new=JUMP + CMP + CALL.replace("ld.exception_term != 0", "false")),
    dict(id="S13INFL-C1 the next clause does not check the limit (KILL il35, il36)", file=W, targets=TL,
         old=CLAUSE + CMP, new=CLAUSE + OFF),
    dict(id="S13INFL-C2 the next clause passes the limit by one (KILL il35, il36)", file=W, targets=TL,
         old=CLAUSE + CMP, new=CLAUSE + GT),
    dict(id="S13INFL-C3 the ball at the next clause is not thrown (KILL il35)", file=W, targets=TL,
         old=CLAUSE + CMP + CALL, new=CLAUSE + CMP + CALL.replace("ld.exception_term != 0", "false")),
    dict(id="S13INFL-R1 a quoted operator name ignores user's var_prefix (KILL t21, user-?)", file="src/pl-read.jl", targets=TR,
         old="            _token_atom(token), MODULE_user(rd.gd).var_prefix,\n", new="            _token_atom(token), 0,\n"),
    dict(id="S13INFL-R2 a quoted operator name reads the read module's var_prefix (KILL t21, tf_m1-?)", file="src/pl-read.jl", targets=TR,
         old="            _token_atom(token), MODULE_user(rd.gd).var_prefix,\n", new="            _token_atom(token), rd.var_prefix,\n"),
    dict(id="S13INFL-Z1 %Z ignores user's var_prefix (KILL t20, ?-X)", file="src/os/pl-tai.jl", targets=TF,
         old="Int(first(tzn)), fd, 0, MODULE_user(_query_gd(ld)).var_prefix", new="Int(first(tzn)), fd, 0"),
]
