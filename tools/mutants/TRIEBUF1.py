# ORIGINAL: TRIEBUF1's mutant list; the mutated code is the kernel's `move_buffer!`, `grow_codes!` and `add_code!` (pl-trie.c move_buffer :4049, grow_codes :4518, addCode :4489).
# tools/mutants/TRIEBUF1.py — the mutation battery of TRIEBUF1: the allocation size rule of the compile state's code buffer (`grow_codes!`, `cmax`), the checked
# append every emitter goes through (`add_code!`), the reset of `cmax` in `start_trie_code`/`clean_trie_compile_state`, and the buffer move `move_buffer!`.
# Written with no Julia run (edit-only step): the kills below are read off the rows, the CI battery is the verdict.
# Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as TRIE1.py): `id`, `file`,
# `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# Each id names its KILL, the row that must fail: TB = test/core_lang/test_trie_buffer_helpers.jl (its three testsets: grow_codes, addCode through the emitters,
#   move_buffer), TC/TW/TG/TA/... = the files that compile a trie (TARGETS, audit D-0238: every file that runs the mutated code; a growth rule that returns a short
#   or a wrong `cmax` leaves the compiled code itself intact, so only TB can see it; the other files are in the list so a mutant that does break the code is read by them too).
# EQUIVALENT (declared with the code reason, file:line in the `equivalent` text): TRIEBUF1-G6 (the capacity hint only; the vector grows by itself).
# Every `old` was counted EXACTLY once in its file by a python3 -I script at the tip of wip/triebuf1 when this file was written; `new` != `old`; no duplicate id.
# RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
TB = "test/core_lang/test_trie_buffer_helpers.jl"
TC = "test/core_lang/test_trie_compiled_swipl.jl"
TW = "test/core_lang/test_trie_swipl.jl"
TG = "test/core_lang/test_trie_gen_swipl.jl"
TA = "test/core_lang/test_trie_attvar_swipl.jl"
TANS = "test/core_lang/test_tabling_answers_swipl.jl"
TB9 = "test/core_lang/test_tabling_tb9rows_swipl.jl"
TXWB = "test/core_lang/test_tabling_transaction_wb_swipl.jl"
TWFS = "test/core_lang/test_tabling_wfs_swipl.jl"
TPI = "test/core_lang/test_trie_property_idg_swipl.jl"
TARGETS = [TB, TC, TW, TG, TA, TANS, TB9, TXWB, TWFS, TPI]   # the union of every mutant's targets (mutate_ci.py plan reads TARGETS)
F = "src/pl-trie.jl"
ALLC = TARGETS                                               # every file that compiles a trie reaches add_code! / grow_codes!
ONLYB = [TB]                                                 # `move_buffer!` has no caller outside its own rows


def m(id, old, new, targets=ALLC, eq=None):
    d = dict(id=id, file=F, old=old, new=new, targets=targets)
    if eq:
        d["equivalent"] = eq
    return d


MUTANTS = [
    # ---- grow_codes! (pl-trie.c :4518-4528)
    m("TRIEBUF1-G1 grow_codes!: the floor is 256 bytes (KILL TB grow: the first allocation is 512)",
      "    if sz < 512\n        sz = 512\n    end\n", "    if sz < 512\n        sz = 256\n    end\n"),
    m("TRIEBUF1-G2 grow_codes!: the size grows by 512, not doubled (KILL TB grow: 5000 bytes from 0 give 8192; add: 65th code gives 1024, the 129th 2048)",
      "        sz *= 2\n", "        sz += 512\n"),
    m("TRIEBUF1-G3 grow_codes!: the loop stops at an exactly full buffer later (`>=`; KILL TB grow: ctop + minfree == sz keeps 512)",
      "    while ctop + minfree > sz\n", "    while ctop + minfree >= sz\n"),
    m("TRIEBUF1-G4 grow_codes!: the bytes in use are not counted (KILL TB grow: 3 codes + 500 bytes need 1024)",
      "    ctop = length(st.codes) * sizeof(code)\n", "    ctop = 0\n"),
    m("TRIEBUF1-G5 grow_codes!: the new size is not kept in `cmax` (KILL TB grow: `st.cmax == 512` after the first call)",
      "    st.cmax = sz\n    return nothing\n", "    return nothing\n"),
    m("TRIEBUF1-G6 grow_codes!: no capacity hint for the vector (EQUIVALENT: `push!` grows the vector by itself; `cmax`, the contract, is read by TB)",
      "    sizehint!(st.codes, sz ÷ sizeof(code))", "    sizehint!(st.codes, 0)",
      eq="src/pl-trie.jl (grow_codes!, the `sizehint!` line): the hint sets only the vector's capacity, not its length or its elements, and `add_code!` pushes whether or not the room was made; no row, in TB or in a compiling file, can read a Vector's capacity (upstream's `PL_realloc` has no observable twin either)"),
    # ---- add_code! (pl-trie.c addCode :4489-4497)
    m("TRIEBUF1-A1 add_code!: the check forgets the bytes of the code being added (KILL TB add: the first code leaves cmax 0, the 65th gives 512 not 1024)",
      "    if length(st.codes) * sizeof(code) + sizeof(code) > st.cmax\n", "    if length(st.codes) * sizeof(code) > st.cmax\n"),
    m("TRIEBUF1-A2 add_code!: the code itself is not stored (KILL TB add: `st.codes == code.(1:129)`; every compiling file reads the code)",
      "    push!(st.codes, obj)\n", "    push!(st.codes, code(0))\n"),
    m("TRIEBUF1-A3 add_code!: asks for no free bytes (KILL TB add: the 65th code does not double to 1024)",
      "        grow_codes!(st, sizeof(code))\n", "        grow_codes!(st, 0)\n"),
    m("TRIEBUF1-A4 add_vmi!: the instruction is not added (KILL TB add: 129 codes expected; every compiling file)",
      "add_vmi!(st::trie_compile_state, c::code)::Nothing = add_code!(st, c)", "add_vmi!(st::trie_compile_state, c::code)::Nothing = nothing"),
    m("TRIEBUF1-A5 add_vmi_d!: the operand is the instruction again (KILL TB add: `st2.codes == code.(1:70)`)",
      "    add_code!(st, c)\n    add_code!(st, d)\n    return nothing\n", "    add_code!(st, c)\n    add_code!(st, c)\n    return nothing\n"),
    # ---- the two ends of the compile state
    m("TRIEBUF1-S1 start_trie_code: `cmax` is kept (KILL TB add: after start_trie_code the next code allocates 512 again)",
      "    st.cmax = 0  ", "    st.cmax = 1  "),
    m("TRIEBUF1-S2 clean_trie_compile_state: `cmax` is kept (KILL TB add: `st3.cmax == 0` after the clean)",
      "    st.else_loc = 0\n    st.cmax = 0\n", "    st.else_loc = 0\n    st.cmax = 7\n"),
    # ---- move_buffer! (pl-trie.c :4049-4062)
    m("TRIEBUF1-M1 move_buffer!: `to` is not emptied first (KILL TB move: `to == [3, 1, 4, 1, 5]`)",
      "    empty!(to)                                                  # initBuffer(to)\n", "", ONLYB),
    m("TRIEBUF1-M2 move_buffer!: the contents are not copied (KILL TB move: `to == [3, 1, 4, 1, 5]`)",
      "    append!(to, from)  ", "    append!(to, Int[])  ", ONLYB),
    m("TRIEBUF1-M3 move_buffer!: a buffer moved onto itself is emptied first (KILL TB move: `same == [7, 8]`)",
      "    to === from && return nothing\n", "", ONLYB),
    m("TRIEBUF1-M4 move_buffer!: the elements go in reverse (KILL TB move: the order of [3, 1, 4, 1, 5], the choices 1:5)",
      "    append!(to, from)  ", "    append!(to, reverse(from))  ", ONLYB),
]
