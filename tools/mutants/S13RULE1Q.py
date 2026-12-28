# ORIGINAL: S13RULE1Q's mutant list: no swipl-devel counterpart.
# Mutation battery of the notes whose reason was no reason (test/core_lang/test_s13rule1q_wb.jl).
# Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off the test rows, none observed.
TW = "test/core_lang/test_s13rule1q_wb.jl"
P4 = "test/core_lang/test_s13pklock4_wb.jl"
ZC = "test/core_lang/test_zip_close_s13zipc.jl"
TARGETS = [TW, P4, ZC]
IN = "src/pl-init.jl"
SF = "src/pl-srcfile.jl"
MUTANTS = [
    dict(id="S13RULE1Q-I1 --sigalert is read and forgotten (KILL `== usr1`)", file=IN, targets=[TW],
         old="    o.sigalert >= 0 && _set_sig_alert!(", new="    false && _set_sig_alert!("),
    dict(id="S13RULE1Q-I2 --sigalert=0 is no signal given (KILL `== 0`)", file=IN, targets=[TW],
         old="    o.sigalert >= 0 && _set_sig_alert!(", new="    o.sigalert > 0 && _set_sig_alert!("),
    dict(id="S13RULE1Q-I3 text after the number is passed over (KILL 5x, 0x1f)", file=IN, targets=[TW],
         old="(nread > 0 && nread == ncodeunits(optval) && sig >= 0", new="(nread > 0 && sig >= 0"),
    dict(id="S13RULE1Q-I4 no digits is 0 (KILL the empty word)", file=IN, targets=[TW],
         old="(nread > 0 && nread == ncodeunits(optval) && sig >= 0", new="(nread == ncodeunits(optval) && sig >= 0"),
    dict(id="S13RULE1Q-S1 a file that is not in the table is destroyed (KILL `destroySourceFile!`)", file=SF, targets=[TW],
         old="        @assert f !== nothing ", new="        @assert true "),
    dict(id="S13RULE1Q-S2 a clause for another procedure is taken (KILL `assertProcedureSource`)", file=SF, targets=[TW],
         old="        @assert proc === sf.current_procedure ", new="        @assert true "),
    dict(id="S13RULE1Q-S3 references left at the end of a reload pass (KILL `endReconsult`)", file=SF, targets=[TW],
         old="        @assert reload.pred_access_count == popNPredicateAccess!(ld, 0) ", new="        @assert true "),
    dict(id="S13RULE1Q-Z1 any thread gives a zipper back (KILL `@test_throws AssertionError`)", file="src/pl-zip.jl", targets=[P4, ZC],
         old="    @assert z.owner == tid || tid == -1 ", new="    @assert true "),
]
