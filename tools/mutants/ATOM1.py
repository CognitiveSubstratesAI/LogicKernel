# ORIGINAL: NUL-ATOM-1's mutant list (owner ATOM1; atoms holding the character 0: the `C0 80` encoding in the Symbol, swipl-devel 18168e62).
# tools/mutants/ATOM1.py — the mutation battery of NUL-ATOM-1, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's
# (as LOCALE.py): `id`, `file`, `old` (must occur EXACTLY once in its file), `new`, optional `targets`. Not yet run (an edit-only step, no Julia):
# every `old` was counted once in its file by a script, and the `old` strings are in the repo's style BEFORE `tools/warm.sh fmt`: RE-FIT any that
# fmt rewraps. The rows that aim at each mutant: test/core_text/test_atom_nul_swipl.jl (55 rows, answers from swipl 10.1.20: the .out), the
# conformance testset of test/core_lang/term_interface_testlib.jl (via test_term_interface.jl and test_default_term.jl, all term types), and the
# lifted exclusions of test_roundtrip_swipl.jl, test_canonical_readatom_swipl.jl, test_write_family_swipl.jl.
# TARGETS (audit D-0238): every test file that exercises an atom holding the character 0 or the atom text of a mutated function: the files below
# (the earlier rewritten rows are in test_bips.jl, test_atom_words.jl, test_read_swipl.jl, test_seek_swipl.jl, test_format_swipl.jl,
# test_p2b_swipl.jl, test_char_type_swipl.jl, test_locale_swipl.jl, test_setlocale_swipl.jl, test_write_swipl.jl); test_read.jl, test_atom_table.jl
# and test_atom_words.jl read the atom text and the atom order; the manifest and the type-discipline test only name the functions.
# compareAtoms mutants are in the form of the audit (D-1200 (2)): the first differing byte, decode only on `C0`.
# CANDIDATE EQUIVALENT (not listed as a mutant, `old` would bound-error on a name no encoding makes): `i < n` of `_sym_decode_text` (the encoding always follows `C0` with `80`, so the byte after a
# `C0` exists: a name built by `_sym_encode_text` cannot end in `C0`); needs the audit's ruling.
TS = [
    "test/core_text/test_atom_nul_swipl.jl",
    "test/core_lang/test_term_interface.jl",
    "test/core_lang/test_default_term.jl",
    "test/core_lang/test_bips.jl",
    "test/core_text/test_read.jl",
    "test/core_lang/test_read_swipl.jl",
    "test/core_text/test_write_swipl.jl",
    "test/core_lang/test_atom_words.jl",
    "test/core_lang/test_atom_table.jl",
    "test/files/test_seek_swipl.jl",
    "test/core_text/test_char_type_swipl.jl",
    "test/core_text/test_locale_swipl.jl",
    "test/core_lang/test_setlocale_swipl.jl",
    "test/core_lang/test_format_swipl.jl",
    "test/core_lang/test_p2b_swipl.jl",
    "test/core_text/test_roundtrip_swipl.jl",
    "test/core_text/test_canonical_readatom_swipl.jl",
    "test/core_text/test_write_family_swipl.jl",
]
TS_STYLE = [
    "test/core_text/test_atom_nul_swipl.jl",
    "test/core_lang/test_style_check_swipl.jl",
]
TARGETS = TS + ["test/core_lang/test_style_check_swipl.jl"]
TI = "src/term_interface.jl"
DT = "src/default_term.jl"
RD = "src/pl-read.jl"
PR = "src/pl-prims.jl"
CP = "src/pl-comp.jl"
MUTANTS = [
    # ---- the encoding (term_interface.jl)
    dict(id="AT1-E1 _sym_encode_text: the character 0 is not counted, so no escape is made (KILL the rows that build an atom holding the character 0: Symbol(\"a\\0b\") throws)",
         file=TI, targets=TS,
         old='        b === 0x00 && (n0 += 1)',
         new='        false && (n0 += 1)'),
    dict(id="AT1-E2 _sym_encode_text: the escape's second byte is 0x81 (KILL every NUL row: the decode no longer finds `C0 80`)",
         file=TI, targets=TS,
         old='            out[j + 2] = 0x80',
         new='            out[j + 2] = 0x81'),
    dict(id="AT1-E3 _sym_encode_text: the escape's first byte is 0xc1 (KILL every NUL row)",
         file=TI, targets=TS,
         old='            out[j + 1] = 0xc0',
         new='            out[j + 1] = 0xc1'),
    # ---- the decode (term_interface.jl)
    dict(id="AT1-D1 _sym_decode_text: no `C0 80` is found, the text keeps the escape (KILL atom_codes/atom_length rows of a NUL atom)",
         file=TI, targets=TS,
         old='        if cu[i] === 0xc0 && i < n && cu[i + 1] === 0x80\n            n0 += 1',
         new='        if false\n            n0 += 1'),
    dict(id="AT1-D2 _sym_decode_text: the pair becomes the byte 0xc0, not 0 (KILL the rows that read a NUL atom's codes)",
         file=TI, targets=TS,
         old='            out[j] = 0x00\n            i += 2',
         new='            out[j] = 0xc0\n            i += 2'),
    dict(id="AT1-D3 _sym_decode_text: the second pass of the decode steps by 1 over the pair (KILL the same rows: the 0x80 stays)",
         file=TI, targets=TS,
         old='            out[j] = 0x00\n            i += 2',
         new='            out[j] = 0x00\n            i += 1'),
    # ---- the readers of the Symbol (default_term.jl)
    dict(id="AT1-F1 sym_first_byte: the escape `C0 80` answers 0xc0, not 0 (KILL the conformance row of a text starting with the character 0, atoms by first byte)",
         file=DT, targets=TS,
         old='        return (b === 0xc0 && unsafe_load(p, 2) === 0x80) ? 0x00 : b',
         new='        return b'),
    dict(id="AT1-F2 sym_text: the name is returned as it is, the escape stays (KILL the conformance rows and every text reader of a NUL atom)",
         file=DT, targets=TS,
         old='    return _sym_decode_text(String(t.name))     # NUL-ATOM-1',
         new='    return String(t.name)     # NUL-ATOM-1'),
    dict(id="AT1-F3 show of an atom prints the Symbol's name, the escape and not the text (aimed at a `show` row of the conformance testset; a survivor owes a row that shows a NUL atom)",
         file=DT, targets=TS,
         old=": print(io, sym_text(t))",
         new=": print(io, t.name)"),
    # ---- the reader's funnel (pl-read.jl)
    dict(id="AT1-R1 _atom_from_text: no encode, the text goes into Symbol as it is (KILL the rows that read or build an atom holding the character 0: Symbol throws)",
         file=RD, targets=TS,
         old="    return mk_sym(T, _sym_of_text(str))",
         new="    return mk_sym(T, Symbol(str))"),
    # ---- the standard order (pl-prims.jl): the audit's form (D-1200 (2))
    dict(id="AT1-C1 compareAtoms: the C0 test is dropped, the byte order stands (KILL the compare rows of test_atom_nul_swipl.jl: NUL against `a`, `a\\001\\`, U+0080; test_bips zero_codes)",
         file=PR, targets=TS,
         old='                (x === 0xc0 || y === 0xc0) && return _compare_nul_atoms(x, y)\n',
         new=''),
    dict(id="AT1-C2 compareAtoms: only the first name's differing byte is tested for C0 (KILL the rows with the NUL atom on the right)",
         file=PR, targets=TS,
         old='                (x === 0xc0 || y === 0xc0) && return _compare_nul_atoms(x, y)',
         new='                (x === 0xc0) && return _compare_nul_atoms(x, y)'),
    dict(id="AT1-C3 compareAtoms: the byte order is reversed on a plain differing byte (KILL every atom order row)",
         file=PR, targets=TS,
         old='                return x < y ? CMP_LESS : CMP_GREATER   # a name\'s terminator',
         new='                return x < y ? CMP_GREATER : CMP_LESS   # a name\'s terminator'),
    dict(id="AT1-C4 _compare_nul_atoms: the first name's `C0` is a plain byte, not the character 0 (KILL NUL against `a`: 0xc0 is above 0x61; test_bips zero_codes)",
         file=PR, targets=TS,
         old='    xv = x === 0xc0 ? 0 : (x === 0x00 ? -1 : Int(x))',
         new='    xv = x === 0x00 ? -1 : Int(x)'),
    dict(id="AT1-C5 _compare_nul_atoms: the second name's `C0` is a plain byte, not the character 0 (KILL `a` against NUL)",
         file=PR, targets=TS,
         old='    yv = y === 0xc0 ? 0 : (y === 0x00 ? -1 : Int(y))',
         new='    yv = y === 0x00 ? -1 : Int(y)'),
    dict(id="AT1-C6 _compare_nul_atoms: the end of the first name is the character 0, not below it (KILL `a` against `a\\0\\`: the longer text is the greater)",
         file=PR, targets=TS,
         old='    xv = x === 0xc0 ? 0 : (x === 0x00 ? -1 : Int(x))',
         new='    xv = x === 0xc0 ? 0 : (x === 0x00 ? 0 : Int(x))'),
    dict(id="AT1-C7 _compare_nul_atoms: the end of the second name is the character 0, not below it (KILL `a\\0\\` against `a`)",
         file=PR, targets=TS,
         old='    yv = y === 0xc0 ? 0 : (y === 0x00 ? -1 : Int(y))',
         new='    yv = y === 0xc0 ? 0 : (y === 0x00 ? 0 : Int(y))'),
    # ---- the variable name of the compiler (pl-comp.jl)
    # atom_is_named_var (src/pl-read.jl:4480) of the name `_` + the character 0: decoded, byte 2 is 0 -> -1 (anonymous); encoded, byte 2 is C0 -> 1
    # (a named variable, a singleton warning). NOT equivalent: rows t53 (no branch-singleton warning) and t54 (the multiton warning) of
    # test_atom_nul_swipl.jl, swipl 10.1.20's answers; swipl's reader refuses such a name, so the rows go through `$variable_names` and
    # `$record_clause/3` (D-1201 (2)). A survivor at the gate is a blocker.
    dict(id="AT1-V1 the singleton check reads the encoded name, not the atom's text (KILL t53, t54: a variable named `_\\0\\`, compiled through $variable_names)",
         file=CP, targets=TS_STYLE,
         old='            named = atom_is_named_var(codeunits(_sym_decode_text(String(name))))',
         new='            named = atom_is_named_var(codeunits(String(name)))'),
]
