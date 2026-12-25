# ORIGINAL: S13CIFIX10's mutant list: no swipl-devel counterpart.
# tools/mutants/S13CIFIX10.py: the source repairs of the step S13CIFIX10: a text read by `PL_get_atom_chars` ends at its first 0 byte
# (`_atom_cstring`, src/pl-fli.jl; `$on_signal/4`, `$cmd_option_val/2`).
# Run ONCE, in CI. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. NOT RUN.
# TARGETS (audit D-0238): every test file that reaches the mutated code.
FLI = [
    "test/core_lang/test_fli7_wb.jl",
    "test/core_lang/test_q10_swipl.jl",
    "test/core_lang/test_lb7_swipl.jl",
    "test/core_lang/test_small1_swipl.jl",
]
TARGETS = FLI

MUTANTS = [
    dict(id="S13CIFIX10-1 _atom_cstring: the text goes on after its 0 byte (KILL a caller that reads the text of PL_get_atom_chars)",
         file="src/pl-fli.jl", targets=FLI,
         old="    return String(Char[Char(s[i]) for i in 1:(z === nothing ? length(s) : z - 1)])\n",
         new="    return String(Char[Char(s[i]) for i in 1:length(s)])\n"),
]
