# ORIGINAL: S13NUL1's mutant list: no swipl-devel counterpart.
# Mutation battery of the escape of the character 0 in an atom's interface Symbol (NUL-ATOM-1; src/term_interface.jl,
# src/default_term.jl, src/pl-termhash.jl, src/pl-qlf.jl, src/pl-read.jl). Format: tools/mutate_drive.py's. Run once,
# in CI. NOT RUN: every KILL is an EXPECTATION read off test/core_text/test_atom_nul_swipl.jl (rows t0..t21 and its
# representation testset) and test/core_lang/test_qlfb.jl, none observed.
# TARGETS (audit D-0238): the new file and the files with rows that hold the character 0.
T = "test/core_text/test_atom_nul_swipl.jl"
TARGETS = [
    T,
    "test/core_lang/test_qlfb.jl",
    "test/core_lang/test_read_swipl.jl",
    "test/core_lang/test_format_swipl.jl",
    "test/core_text/test_write_swipl.jl",
    "test/core_text/test_roundtrip_swipl.jl",
]
TI = "src/term_interface.jl"
MUTANTS = [
    dict(id="S13NUL1-E1 the encoder writes C0 81 for the character 0 (KILL: the representation testset, `t0`)",
         file=TI, targets=TARGETS,
         old="            out[j + 2] = 0x80\n",
         new="            out[j + 2] = 0x81\n"),
    dict(id="S13NUL1-D1 the decoder gives a space for C0 80 (KILL `t0`)",
         file=TI, targets=TARGETS,
         old="            out[j] = 0x00\n            i += 2\n",
         new="            out[j] = 0x20\n            i += 2\n"),
    dict(id="S13NUL1-D2 sym_text returns the escaped name (KILL `t0`, the representation testset)",
         file="src/default_term.jl", targets=TARGETS,
         old="    return _sym_decode_text(String(t.name))     # NUL-ATOM-1",
         new="    return String(t.name)     # NUL-ATOM-1"),
    dict(id="S13NUL1-D3 sym_first_byte answers C0 for an atom that starts with the character 0 (KILL: the representation testset)",
         file="src/default_term.jl", targets=TARGETS,
         old="        return (b === 0xc0 && unsafe_load(p, 2) === 0x80) ? 0x00 : b\n",
         new="        return b\n"),
    dict(id="S13NUL1-H1 term_hash hashes the escaped name in place (KILL `t18`, `t19`)",
         file="src/pl-termhash.jl", targets=TARGETS,
         old="            ccall(:memchr, Ptr{UInt8}, (Ptr{UInt8}, Cint, Csize_t), q, 0xc0, n) == C_NULL &&\n",
         new="            n >= 0 &&\n"),
    dict(id="S13NUL1-Q1 getAtom records the symbol without the escape (KILL: test_qlfb.jl, the text with the character 0)",
         file="src/pl-qlf.jl", targets=TARGETS,
         old="mk_sym(T, _sym_of_text(String(Char[Char(b) for b in bytes])))",
         new="mk_sym(T, Symbol(String(Char[Char(b) for b in bytes])))"),
    dict(id="S13NUL1-R1 the text-to-atom funnel skips the escape (KILL `t0`, `t1`)",
         file="src/pl-read.jl", targets=TARGETS,
         old="    return mk_sym(T, _sym_of_text(str))\n",
         new="    return mk_sym(T, Symbol(str))\n"),
]
