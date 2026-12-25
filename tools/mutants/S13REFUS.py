# S13REFUS2's mutant list: I_NOP in the run loop (pl-vmi.c I_NOP: src/pl-wam.jl) and the ISO Latin-1 names of reserved symbols
# (pl-ressymbol.c new_reserved_symbol: src/pl-ressymbol.jl, src/pl-inline.jl, src/pl-write.jl; the way back in src/pl-fli.jl is
# S13FBLOB-1). Format: tools/mutate_drive.py's. Written without a Julia run: each `old` was counted with python (str.count).
WB = "test/core_lang/test_s13refus_wb.jl"
FB = "test/foreign/test_s13fblob_swipl.jl"
TM = "test/core_lang/test_tabling_min_swipl.jl"
VP = "test/core_lang/test_vmiplan2_swipl.jl"
TQ = "test/foreign/test_query.jl"
RR = "test/core_lang/test_ressymbol_rows.jl"
AW = "test/core_lang/test_atom_words.jl"
TARGETS = [WB, FB, TM, VP, TQ, RR, AW]
W = "src/pl-wam.jl"
R = "src/pl-ressymbol.jl"
I = "src/pl-inline.jl"
P = "src/pl-write.jl"
MUTANTS = [
    dict(id="S13REFUS-1 VMI_RUN does not list I_NOP (KILL: n01 meets the refusal; the membership rows of the other three files)",
         file=W, targets=[WB, VP, TM, TQ],
         old="    :I_NOP,                                         # S13REFUS2\n",
         new=""),
    dict(id="S13REFUS-2 I_NOP fails instead of going on (KILL: n01, no answers)",
         file=W, targets=[WB],
         old="    @label I_NOP\n    @goto next_instruction\n",
         new="    @label I_NOP\n    @goto shallow_backtrack\n"),
    dict(id="S13REFUS-3 I_NOP steps over the next word too (KILL: n01, the word after it is an instruction)",
         file=W, targets=[WB],
         old="    @label I_NOP\n    @goto next_instruction\n",
         new="    @label I_NOP\n    PC += 1\n    @goto next_instruction\n"),
    dict(id="S13REFUS-4 a reserved symbol's bytes are its UTF-8 text (KILL: r01 the bytes and the two atoms; r02; r03 two escapes)",
         file=R, targets=[WB, FB],
         old="    bytes, wide = _atom_text_bytes(s)\n    wide && throw(",
         new="    bytes, wide = Vector{UInt8}(codeunits(s)), false\n    wide && throw("),
    dict(id="S13REFUS-5 a name with a character above 255 gets its four-byte form (KILL: r02, nothing is raised)",
         file=R, targets=[WB],
         old="    wide && throw(AtomNotRepresentableError(",
         new="    false && throw(AtomNotRepresentableError("),
    dict(id="S13REFUS-6 _atom_word! takes the UTF-8 bytes of a reserved symbol (KILL: r01, r04; the 0xe9 row of test_s13fblob_swipl.jl)",
         file=I, targets=[WB, FB],
         old="        bytes = _reserved_symbol_bytes(v)\n",
         new="        bytes = Vector{UInt8}(codeunits(sym_text(v)))\n"),
    dict(id="S13REFUS-7 writeReservedSymbol writes the UTF-8 bytes (KILL: r03 two escapes for one character; r02)",
         file=P, targets=[WB, RR],
         old="    bytes = _reserved_symbol_bytes(atom)\n",
         new="    bytes = Vector{UInt8}(codeunits(sym_text(atom)))\n"),
]
