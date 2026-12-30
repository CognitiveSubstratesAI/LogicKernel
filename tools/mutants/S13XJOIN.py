# ORIGINAL: S13XJOIN — no swipl-devel counterpart.
# tools/mutants/S13XJOIN.py — the mutation list of xpce's place in the package: its rows in the kernel's tables, the lint's rule for a
# submodule's state, and the units of its test files. Run in CI by tools/mutate_ci.py; each `old` occurs EXACTLY once.

J, L, U = "test/test_xpce_join.jl", "test/test_lint_globals.jl", "test/test_xpce_units.jl"
TARGETS = [J, L, U]

MUTANTS = [
    dict(id="XJ1 no static extension pl2xpce (KILL: test_xpce_join.jl, the static extension)", file="src/pl-load.jl", targets=[J],
         old='    ("pl2xpce", XPCE.install_pl2xpce),\n', new=""),
    dict(id="XJ2 the rows of interface.c begin one late (KILL: test_xpce_join.jl, its rows)", file="src/pl-ext.jl", targets=[J],
         old="const _EXT_PL2XPCE_FIRST = _EXT_PCECALL_FIRST + length(xpce_pcecall_extension)",
         new="const _EXT_PL2XPCE_FIRST = _EXT_PCECALL_FIRST + length(xpce_pcecall_extension) + 1"),
    dict(id="XJ3 a non-const binding of an allowed submodule passes (KILL: test_lint_globals.jl, Statics.y)", file="tools/lint_globals.jl",
         targets=[L], old="        bad = if !isconst(m, n)\n", new="        bad = if !state_allowed && !isconst(m, n)\n"),
    dict(id="XJ4 the allowance does not reach a submodule of the submodule (KILL: test_lint_globals.jl, Inner.DEEP)",
         file="tools/lint_globals.jl", targets=[L],
         old="state_ok = state_allowed || haskey(allowed, qn)", new="state_ok = haskey(allowed, qn)"),
    dict(id="XJ7 one listed submodule opens every submodule (KILL: test_lint_globals.jl, Second.OTHER)",
         file="tools/lint_globals.jl", targets=[L],
         old="state_ok = state_allowed || haskey(allowed, qn)", new="state_ok = state_allowed || !isempty(allowed)"),
    dict(id="XJ8 a submodule is allowed by its own name wherever it lies (KILL: test_lint_globals.jl, Statics.SAME_NAME)",
         file="tools/lint_globals.jl", targets=[L],
         old="state_ok = state_allowed || haskey(allowed, qn)",
         new='state_ok = state_allowed || any(k -> endswith(k, "." * string(n)), keys(allowed))'),
    dict(id="XJ5 the units are in every run by term type (KILL: test_xpce_units.jl, which runs have them)", file="test/xpce_units.jl",
         targets=[U], old='    !isempty(get(ENV, "LOGICKERNEL_TERM_ONLY", "")) &&\n    !isempty(get(ENV, "LOGICKERNEL_UNITS_OUT", ""))',
         new='    !isempty(get(ENV, "LOGICKERNEL_TERM_ONLY", ""))'),
    dict(id="XJ9 the watch takes the usual limit for an xpce file (KILL: test_xpce_units.jl, the watch)", file="test/xpce_units.jl",
         targets=[U], old="        max(limit, LK_XPCE_LIMIT + 120.0)\n", new="        limit\n"),
    dict(id="XJ6 a process ended by a signal has status 0 (KILL: test_xpce_units.jl, the end of one that waits)", file="test/xpce_units.jl",
         targets=[U], old="p.termsignal != 0 ? 128 + p.termsignal : Int(p.exitcode)", new="Int(p.exitcode)"),
]
