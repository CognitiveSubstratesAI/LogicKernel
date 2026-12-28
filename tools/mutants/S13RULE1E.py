# ORIGINAL: S13RULE1E's mutant list: no swipl-devel counterpart.
# Mutation battery of the rule on comments that give one thread as a reason (test/thread_reasons.jl, run by test/test_type_discipline.jl),
# and of the readers of a supervisor beside a thread that replaces it (src/pl-supervisor.jl, src/pl-wrap.jl).
# Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an EXPECTATION read off the test rows, none observed.
# NOT LISTED: the two barriers of src/pl-tabling.jl (`shared_variant_table_create`, `set_shared_start_node`): killed only when two threads meet.
TT = "test/test_type_discipline.jl"
TR = "test/thread_reasons.jl"
SG = ["test/core_lang/test_supgap1.jl", "test/core_lang/test_wrap_swipl.jl", "test/core_lang/test_thr_t14_class_a_swipl.jl"]
TARGETS = [TT] + SG
MUTANTS = [
    dict(id="S13RULE1E-R1 a new comment gives one engine as its reason (KILL `isempty(beyond)`)", file="src/pl-tabling.jl", targets=[TT],
         old="# DIVERGES: answers the array, not the address of the pointer (upstream `node_array **`):",
         new="# DIVERGES: no lock, one engine; answers the array, not the address of the pointer (upstream `node_array **`):"),
    dict(id="S13RULE1E-R2 a listed comment is gone (KILL `isempty(beyond)`: listed, but found 0 times)", file="src/pl-tabling.jl", targets=[TT],
         old="so no other thread sees the table without them.", new="so nobody sees the table without them."),
    dict(id="S13RULE1E-R3 a phrase that is on no list passes (KILL the fixture: `beyond(all4[2:4])`)", file=TR, targets=[TT],
         old="            push!(out, \"$f:$(searchsortedlast(starts, m.offset)): $(m.match)\")\n", new=""),
    dict(id="S13RULE1E-R4 a row whose comment is gone passes (KILL the fixture: `one engine that is gone`)", file=TR, targets=[TT],
         old="            if length(found) != 1\n", new="            if length(found) > 1\n"),
    dict(id="S13RULE1E-R5 an excerpt covers a phrase it holds in part (KILL the fixture: `cut`)", file=TR, targets=[TT],
         old="first(s) <= m.offset && last_byte <= last(s)", new="first(s) <= m.offset <= last(s)"),
    dict(id="S13RULE1E-R6 the comment sign stays between two lines (KILL the fixture: `$f:3: no other thread`)", file=TR, targets=[TT],
         old='r"^\\s*#*\\s*"', new='r"^\\s*"'),
    dict(id="S13RULE1E-R7 a row of a file that is gone passes (KILL the fixture: `src/gone.jl`)", file=TR, targets=[TT],
         old="        file in files || push!(", new="        true || push!("),
    dict(id="S13RULE1E-W1 the closures of removed wrappers are not searched (KILL `supervisor_crefs(gd, d, codes) === table` after sg_xunwrap)",
         file="src/pl-wrap.jl", targets=SG,
         old="            found = _wrapped_supervisor_table(gd, object.codes, codes)\n", new="            found = nothing\n"),
    dict(id="S13RULE1E-W2 installed_supervisor answers a code with the table of another (KILL `:timed_out`)", file="src/pl-supervisor.jl", targets=SG,
         old="    crefs.codes === codes && return codes, crefs\n    cd =", new="    return codes, crefs\n    cd ="),
]
