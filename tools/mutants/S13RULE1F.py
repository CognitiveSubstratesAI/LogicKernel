# ORIGINAL: S13RULE1F's mutant list: no swipl-devel counterpart.
# Mutation battery of the code that comments had left "for a later step", and of the rule against such comments (test/thread_reasons.jl).
# Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off the test rows, none observed.
TT = "test/test_type_discipline.jl"
TR = "test/thread_reasons.jl"
TW = "test/core_lang/test_s13rule1f_wb.jl"
GV = [TW, "test/core_lang/test_gvar_swipl.jl"]
EV = [TW, "test/core_lang/test_event_swipl.jl"]
PR = [TW, "test/core_lang/test_top1_pro.jl"]
TARGETS = [TT, TW, "test/core_lang/test_gvar_swipl.jl", "test/core_lang/test_event_swipl.jl", "test/core_lang/test_top1_pro.jl"]
MUTANTS = [
    dict(id="S13RULE1F-G1 the old value is copied with the new one (KILL gv01, gv02, gv03, gv05)", file="src/pl-gvar.jl", targets=GV,
         old="            nshared = 1\n", new="            nshared = 0\n"),
    dict(id="S13RULE1F-G2 the shared reference holds the new value (KILL gv09: the whole new value is shared, its first argument becomes `z`)",
         file="src/pl-gvar.jl", targets=GV,
         old="            ld.slots[shared + 1] = old ", new="            ld.slots[shared + 1] = new "),
    dict(id="S13RULE1F-E1 the event is raised while the data is cleaned up (KILL `nb_getval(s13r1f, 0)`)", file="src/pl-event.jl", targets=EV,
         old="    if hasEventHook(gd, ld, ev) && gd.halt_cleaning != CLN_DATA\n", new="    if hasEventHook(gd, ld, ev)\n"),
    dict(id="S13RULE1F-S1 emptied stacks leave the global variables (KILL `isempty(ld.gvar_nb_vars)`)", file="src/pl-setup.jl", targets=GV,
         old="    destroyGlobalVars!(ld)                                     # destroyGlobalVars():", new="    # destroyGlobalVars():"),
    dict(id="S13RULE1F-P1 the collector stays blocked (KILL `== (0, 0, 0)`)", file="src/pl-pro.jl", targets=PR,
         old="        ld.gc.status.blocked = 0 ", new="        # "),
    dict(id="S13RULE1F-P2 the shifter stays blocked (KILL `== (0, 0, 0)`)", file="src/pl-pro.jl", targets=PR,
         old="        ld.shift_status.blocked = 0 ", new="        # "),
    dict(id="S13RULE1F-P3 messages stay nested (KILL `== (0, 0, 0)`)", file="src/pl-pro.jl", targets=PR,
         old="        ld.in_print_message = 0 ", new="        # "),
    dict(id="S13RULE1F-R1 a new comment leaves code for a later step (KILL `isempty(beyond)`)", file="src/pl-gvar.jl", targets=[TT],
         old="# DIVERGES: the word 0 is upstream's NULL.\n", new="# DIVERGES: the word 0 is upstream's NULL; the sharing is a later step.\n"),
    dict(id="S13RULE1F-R2 the rule reads the phrases of the other list (KILL the fixture: `found(...) == all7`)", file=TR, targets=[TT],
         old="for m in eachmatch(phrase, text)", new="for m in eachmatch(THREAD_REASON, text)"),
    dict(id="S13RULE1F-R3 a step that code waits for is no phrase (KILL the fixture: `wait for AV2`, `left for F8`)", file=TR, targets=[TT],
         old="(?:waits?|left) for (?:step )?[A-Z][A-Z0-9]*\\d\\w*|", new=""),
    dict(id="S13RULE1F-R4 any wait is a phrase (KILL the fixture: line 7 `until the owner`)", file=TR, targets=[TT],
         old="until [A-Z][A-Z0-9]*\\d\\w*|", new="until [A-Za-z]\\w*|"),
]
