# PICK-S12: refitted to the stack (atom-word signatures, `lookup_live` closure, `deadBlobType` answering an atom word; B6 has no mutant: the text is a view of 1:len).
# ORIGINAL: BLOB-READ-1's mutant list — no swipl-devel counterpart.
# tools/mutants/BLOB1.py — the mutation battery of the dead-blob read (BLOB-READ-1): src/pl-read.jl `read_blob_start`, `read_blob_arg`,
# `read_blob_resume`, `read_blob_end`, their dispatch in `start_pframe` and `resume_pframe`, get_token's `blob_start`; src/pl-atom.jl
# `unavailable_blob`, `newDeadBlob`, `deadBlobType`; src/pl-write.jl writeAtom's `unavailable` branch; src/pl-fli.jl `pl_blob2_va`'s dead-blob
# branch — run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as READOPTS.py): `id`, `file`, `old` (must occur
# EXACTLY once), `new`, optional `equivalent` and `targets`. Killed by test/core_text/test_blob_dead_swipl.jl (rows bd01-bd44 and its white-box
# testset: the ids name them) and test/core_text/test_read_stream_swipl.jl (rt320, rt321). Verdicts: the battery has not run.
# The `old` strings are in the formatted style BEFORE `tools/warm.sh fmt` (no daemon here): RE-FIT any that fmt rewraps. Each `old` was counted to
# occur exactly once in its file with a python3 -I checker (a text count, no Julia).
# TARGETS (audit D-0238): the dead blob is read by the shared reader and is an atom of the table, so every reader test file that reads a blob form or the
# blob option is named, the atom-API and blob files (blob/2, current_blob/2, the ranks of the non-text types) and the syntax file.
# BLOB-READ-2 adds the mutants of the live-blob resolve: pl-write.jl `lookupLiveBlob` (L1, L2), `scanLiveBlobs` (X1-X3), `_live_blob_writes_as`
#   (Y1-Y3), `newDeadBlob(..., resolve, lookup_live)` (N6, N7) and pl-atom.jl `blob_address` (Z1-Z6); E7 (`rd.blobs === :resolve`) is a real mutant now,
#   killed by bd45-bd48 and the white-box testset of the address path and the scan (rows bd01-bd58).
# EQUIVALENT: Z6 (the `len - s + 1 < 4` bound of blob_address). NOT LISTED: the `maxpri = 999` of read_blob_arg (swipl reads `<t>(a :- b)` without an
#   error, row bd43, so a priority bound is not observable on a row); the `Sputcode` failure return of the writer branch (no row makes the output
#   stream fail); `req.positions = 0`.
TARGETS = [
    "test/core_text/test_blob_dead_swipl.jl",
    "test/core_text/test_read_stream_swipl.jl",
    "test/core_text/test_read_term_swipl.jl",
    "test/core_lang/test_blob.jl",
    "test/core_lang/test_atom_api_swipl.jl",
    "test/core_text/test_syntax.jl",
    "test/core_text/test_canonical_readatom_swipl.jl",
    "test/core_text/test_read_helpers.jl",
]
R = "src/pl-read.jl"
A = "src/pl-atom.jl"
W = "src/pl-write.jl"
F = "src/pl-fli.jl"


def m(id, old, new, file=R, equivalent=None):
    d = dict(id=id, file=file, old=old, new=new, targets=TARGETS)
    if equivalent is not None:
        d["equivalent"] = equivalent
    return d


MUTANTS = [
    # ── pl-read.c read_blob_end ──
    m("BLOB1-E1 read_blob_end keeps the arguments on the term stack (KILL bd02, bd31: the arguments of the enclosing compound shift)",
      "    rd.term_stack.top = f.blob_argv0                # discard the arguments\n",
      "    # (mutant) the arguments are not discarded\n"),
    m("BLOB1-E2 read_blob_end: the text ends one byte early (KILL bd01, bd26: the closing bracket is missing)",
      "    text = b[(f.blob_start):(rd.here - 1)]\n",
      "    text = b[(f.blob_start):(rd.here - 2)]\n"),
    m("BLOB1-E3 read_blob_end: the text starts after the `<` (KILL bd01, bd26)",
      "    text = b[(f.blob_start):(rd.here - 1)]\n",
      "    text = b[(f.blob_start + 1):(rd.here - 1)]\n"),
    m("BLOB1-E4 read_blob_end: the length is one short (KILL bd01, bd26: the atom's text lacks its last byte)",
      "    len = rd.here - f.blob_start\n",
      "    len = rd.here - f.blob_start - 1\n"),
    m("BLOB1-E5 read_blob_end: the subterm position starts at the closing bracket (KILL bd37, bd38)",
      "return _unify_position!(ld, f.pin, :-, (f.blob_pos_start, token.end_), ()) ? 1 : 0\n",
      "return _unify_position!(ld, f.pin, :-, (token.start, token.end_), ()) ? 1 : 0\n"),
    m("BLOB1-E6 read_blob_end: no subterm position is unified (KILL bd37, bd38, bd39)",
      "    if f.pin != 0\n        return _unify_position!(ld, f.pin, :-, (f.blob_pos_start, token.end_), ()) ? 1 : 0\n    end\n    return 1\n",
      "    if false\n        return _unify_position!(ld, f.pin, :-, (f.blob_pos_start, token.end_), ()) ? 1 : 0\n    end\n    return 1\n"),
    m("BLOB1-E7 read_blob_end: the resolve mode is never asked for (KILL bd45-bd48, the white-box `newDeadBlob(gd, ld, ..., true)`: a live blob is not answered)",
      "rd.blobs === :resolve,\n",
      "false,\n"),
    # ── pl-read.c read_blob_start ──
    m("BLOB1-S1 read_blob_start: the text starts at the buffer's start (KILL bd02, bd35: a blob inside a compound)",
      "    f.blob_start = rd.blob_start\n",
      "    f.blob_start = 1\n"),
    m("BLOB1-S2 read_blob_start: the term-stack base is 0 (KILL bd02, bd31: the head of the enclosing compound is dropped)",
      "    f.blob_argv0 = rd.term_stack.top\n",
      "    f.blob_argv0 = 0\n"),
    m("BLOB1-S3 read_blob_start: the position starts at the token's end (KILL bd37, bd38)",
      "    f.blob_pos_start = token.start\n",
      "    f.blob_pos_start = token.end_\n"),
    m("BLOB1-S4 read_blob_start: `<type>()` is read as an argument (KILL bd29, bd39: a syntax error on the empty argument list)",
      "    if tk.type == TK_PUNCTUATION && tk.character == Int(')')\n        return read_blob_end(f, tk, rd)\n",
      "    if false\n        return read_blob_end(f, tk, rd)\n"),
    m("BLOB1-S5 read_blob_start: the first argument token is consumed, not ungot (KILL bd01, bd16)",
      "    rd._unget = true                                # unget_token()\n    return read_blob_arg(f, req)\n",
      "    return read_blob_arg(f, req)\n"),
    m("BLOB1-S6 read_blob_start: the `(` is not consumed (KILL bd01, bd29)",
      "    f.blob_argv0 = rd.term_stack.top\n\n    get_token(false, rd) === nothing && return 0    # gets '('\n",
      "    f.blob_argv0 = rd.term_stack.top\n\n"),
    # ── pl-read.c read_blob_arg and read_blob_resume ──
    m("BLOB1-A1 read_blob_arg: an argument stops at `)` only (KILL bd16, bd30, bd44: the comma between arguments is a priority 1000 operator)",
      "    req.stop = \",)\"\n    req.maxpri = 999\n    req.positions = 0\n    return CTR_SUB\nend\n\n# PORT: pl-read.c isOp",
      "    req.stop = \")\"\n    req.maxpri = 999\n    req.positions = 0\n    return CTR_SUB\nend\n\n# PORT: pl-read.c isOp"),
    m("BLOB1-R1 read_blob_resume: `,` ends the blob (KILL bd16, bd30, bd44)",
      "    tk.character == Int(')') && return read_blob_end(f, tk, rd)\n    return read_blob_arg(f, req)\nend\n",
      "    tk.character == Int(',') && return read_blob_end(f, tk, rd)\n    return read_blob_arg(f, req)\nend\n"),
    m("BLOB1-R2 read_blob_resume: every token ends the blob (KILL bd16, bd30, bd44: `<t>(a, b)` ends after the first argument)",
      "    tk.character == Int(')') && return read_blob_end(f, tk, rd)\n    return read_blob_arg(f, req)\nend\n",
      "    return read_blob_end(f, tk, rd)\nend\n"),
    m("BLOB1-R3 resume_pframe: a blob frame resumes as complete (KILL bd16, bd44)",
      "    elseif k == PF_BLOB\n        return read_blob_resume(f, req, rd)\n",
      "    elseif k == PF_BLOB\n        return 1\n"),
    m("BLOB1-D1 start_pframe: a blob is refused again (KILL bd01, rt320, rt321)",
      "    elseif k == PF_BLOB\n        return read_blob_start(f, token, req, rd)\n",
      "    elseif k == PF_BLOB\n        throw(NotPortedError{Nothing}(nothing, \"read: a blob <type>(…)\", \"the blob step\"))\n"),
    m("BLOB1-T1 get_token: the blob's start is not recorded (KILL bd01, bd02: an out-of-range buffer index)",
      "                rd.blob_start = start               # the text of a dead blob starts at the `<`\n",
      "                rd.blob_start = 0                   # the text of a dead blob starts at the `<`\n"),
    # ── pl-atom.c unavailable_blob, newDeadBlob, deadBlobType ──
    m("BLOB1-N1 unavailable_blob is unique (KILL bd13, bd25, the white-box `a != b`: two reads of one text are one atom)",
      "const unavailable_blob = PL_blob_t(UInt32(0), \"unavailable\")\n",
      "const unavailable_blob = PL_blob_t(PL_BLOB_UNIQUE, \"unavailable\")\n", file=A),
    m("BLOB1-N2 unavailable_blob is a text blob (KILL bd05, bd41, the white-box flags test: atom/1 succeeds on a dead blob)",
      "const unavailable_blob = PL_blob_t(UInt32(0), \"unavailable\")\n",
      "const unavailable_blob = PL_blob_t(PL_BLOB_TEXT, \"unavailable\")\n", file=A),
    m("BLOB1-N3 unavailable_blob is named `dead` (KILL bd09, the white-box name test: current_blob/2 answers the type's name)",
      "const unavailable_blob = PL_blob_t(UInt32(0), \"unavailable\")\n",
      "const unavailable_blob = PL_blob_t(UInt32(0), \"dead\")\n", file=A),
    m("BLOB1-N4 newDeadBlob makes a text atom (KILL bd05, bd08, bd13)",
      "    return first(lookupBlob(atoms, text, len, unavailable_blob))\n",
      "    return first(lookupBlob(atoms, text, len, text_atom))\n", file=A),
    m("BLOB1-N5 newDeadBlob keeps one byte less of the text (KILL bd01, the white-box length test)",
      "    return first(lookupBlob(atoms, text, len, unavailable_blob))\n",
      "    return first(lookupBlob(atoms, text, len - 1, unavailable_blob))\n", file=A),
    m("BLOB1-B1 deadBlobType: the text must start with `>` (KILL bd08, bd10, bd22, the white-box type test)",
      "len < 2 || text[1] != UInt8('<')",
      "len < 2 || text[1] != UInt8('>')", file=A),
    m("BLOB1-B2 deadBlobType: any blob type counts (KILL the white-box test: a text atom that looks like a blob has no dead type)",
      "p.type !== unavailable_blob || len < 2 ||",
      "len < 2 ||", file=A),
    m("BLOB1-B3 deadBlobType: the search for `>` starts after the type name's first byte (KILL the white-box test `<>(x)`: the empty type)",
      "findnext(==(UInt8('>')), text, 2)",
      "findnext(==(UInt8('>')), text, 3)", file=A),
    m("BLOB1-B4 deadBlobType: the type name includes the `>` (KILL bd08, bd10, bd22)",
      "_atom_from_utf8(atoms, view(text, 2:(e - 1)))",
      "_atom_from_utf8(atoms, view(text, 2:e))", file=A),
    m("BLOB1-B5 deadBlobType: a text needs two bytes (EQUIVALENT: with one byte the search starts past the view's end and finds no `>`)",
      "p.type !== unavailable_blob || len < 2 ||",
      "p.type !== unavailable_blob || len < 1 ||", file=A,
      equivalent="src/pl-atom.jl deadBlobType: `text` is the view 1:len, so for len == 1 `findnext('>', text, 2)` starts past its end and returns nothing, the answer of the tighter bound"),
    # ── pl-write.c write_unavailable (writeAtom's branch) ──
    m("BLOB1-W1 writeAtom: a dead blob writes as a generic blob (KILL bd01, bd26-bd28, bd35, bd36)",
      "        if atomValue(options.gd.atoms, blob_handle(a)).type === unavailable_blob\n",
      "        if false\n", file=W),
    m("BLOB1-W2 writeAtom: the dead blob's write reports an error (KILL bd01, bd26)",
      "options.gd.atoms, options.out, blob_handle(a), options.flags\n            )\n                1\n            else\n                0",
      "options.gd.atoms, options.out, blob_handle(a), options.flags\n            )\n                0\n            else\n                0", file=W),
    m("BLOB1-W3 write_unavailable: the text loses its last byte (KILL bd01, bd26)",
      "    text = view(p.name, 1:(p.length))\n    i = 1\n",
      "    text = view(p.name, 1:(p.length - 1))\n    i = 1\n", file=A),
    # ── pl-atom.c blob/2 ──
    m("BLOB1-F1 blob/2: a dead blob answers `unavailable` (KILL bd08, bd10, bd22, bd23, bd24)",
      "    if name == \"unavailable\"                                # PL_get_atom(A1, &a) && (a=deadBlobType(a))\n",
      "    if false                                                # PL_get_atom(A1, &a) && (a=deadBlobType(a))\n", file=F),
    m("BLOB1-F2 blob/2: a dead blob answers the name of its text's type with the `unavailable` type (KILL bd08, bd10)",
      "Symbol(_atom_word_string(ld.atoms, dead))",
      "Symbol(name)", file=F),
    # ── pl-atom.c blob_address ──
    m("BLOB1-Z1 blob_address: a hexadecimal digit shifts by three bits (KILL the white-box `0x63c0850`: the address differs)",
      "            addr = addr << 4 | UInt64(c - UInt8('0'))\n",
      "            addr = addr << 3 | UInt64(c - UInt8('0'))\n", file=A),
    m("BLOB1-Z2 blob_address: the digits run to `g` (KILL the white-box `<t>(0xg)`)",
      "        elseif c >= UInt8('a') && c <= UInt8('f')\n",
      "        elseif c >= UInt8('a') && c <= UInt8('g')\n", file=A),
    m("BLOB1-Z3 blob_address: a null address is an address (KILL the white-box `<t>(0x0)`)",
      "(text[d] != UInt8(',') && text[d] != UInt8(')')) || addr == 0",
      "(text[d] != UInt8(',') && text[d] != UInt8(')'))", file=A),
    m("BLOB1-Z4 blob_address: the number may be followed by `)` only after a comma (KILL the white-box `<clause>(0x63c0850)`)",
      "(text[d] != UInt8(',') && text[d] != UInt8(')'))",
      "(text[d] != UInt8(','))", file=A),
    m("BLOB1-Z5 blob_address: the letter digits shift by three bits (KILL the white-box `0x63c0850`: it holds `c`)",
      "            addr = addr << 4 | UInt64(c - UInt8('a') + 10)\n",
      "            addr = addr << 3 | UInt64(c - UInt8('a') + 10)\n", file=A),
    m("BLOB1-Z6 blob_address: the length bound is one looser (EQUIVALENT: `(0x` with no digit fails the next test, `d == s + 3`)",
      "    if e - s < 4 ||",
      "    if e - s < 3 ||", file=A,
      equivalent="src/pl-atom.jl blob_address: for len == s + 2 the digit loop does not run, d == s + 3 and the condition `d == s + 3 || ...` returns nothing, the answer of the tighter bound"),
    # ── pl-atom.c lookupLiveBlob, scanLiveBlobs, the write of a candidate; newDeadBlob(resolve) ──
    m("BLOB1-L1 lookupLiveBlob: the address is never tried (KILL the white-box address-path row: a blob of no atom of its type)",
      "    if addr !== nothing\n",
      "    if false\n", file=W),
    m("BLOB1-L2 lookupLiveBlob: a blob found by its address falls through to the type scan (KILL the white-box address-path row)",
      "(found != 0 || ambiguous) && return found\n",
      "ambiguous && return found\n", file=W),
    m("BLOB1-X1 scanLiveBlobs: a second match answers the first (KILL bd53, the white-box ambiguity row)",
      "found != 0 && return (UInt64(0), true)",
      "found != 0 && return (found, false)", file=W),
    m("BLOB1-X2 scanLiveBlobs: the candidate selectors are swapped (KILL bd47, the white-box scan rows)",
      "(by_addr ? at.atom == addr : btype.name == type_name)",
      "(by_addr ? btype.name == type_name : at.atom == addr)", file=W),
    m("BLOB1-X3 scanLiveBlobs: the type scan takes every atom, whatever its type (KILL bd57: a dead blob of another type is no candidate)",
      ": btype.name == type_name)",
      ": true)", file=W),
    m("BLOB1-Y1 _live_blob_writes_as: the written bytes are not compared (KILL the white-box `!_live_blob_writes_as(.., s1, t2, ..)`, bd47)",
      "view(b, 1:len) == view(text, 1:len)",
      "true", file=W),
    m("BLOB1-Y2 _live_blob_writes_as: the written length is not compared (KILL the white-box prefix row `t1[1:end-1]`)",
      "outlen[] == len && ",
      "", file=W),
    m("BLOB1-Y3 _live_blob_writes_as: the blob is written unquoted (KILL bd58: a text atom writes quoted, so it does not match)",
      "    options.flags = PL_WRT_QUOTED\n    eq = writeAtom(sym, options) != 0\n",
      "    options.flags = 0\n    eq = writeAtom(sym, options) != 0\n", file=W),
    m("BLOB1-N6 newDeadBlob(gd, ld, ...): resolve is ignored (KILL bd45, bd46, bd48)",
      "    if resolve && lookup_live !== nothing\n",
      "    if false && lookup_live !== nothing\n", file=A),
    m("BLOB1-N7 newDeadBlob(gd, ld, ...): the live blob found is not answered (KILL bd45, bd46, bd48)",
      "live != 0 && return live",
      "false && return live", file=A),
]
