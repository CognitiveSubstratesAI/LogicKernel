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
# EQUIVALENT: `resolve` of newDeadBlob has no effect until BLOB-READ-2 (no `lookupLiveBlob`): the mutants of `rd.blobs === :resolve` and of
#   the `type_name` argument are recorded with that reason. NOT LISTED: the `maxpri = 999` of read_blob_arg (swipl reads `<t>(a :- b)` without an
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
    m("BLOB1-E7 read_blob_end: the resolve mode is never asked for (EQUIVALENT: newDeadBlob ignores `resolve` until BLOB-READ-2)",
      "rd.blobs === :resolve)\n",
      "false)\n",
      equivalent="src/pl-atom.jl newDeadBlob never reads its `resolve` argument (no lookupLiveBlob until BLOB-READ-2), so a dead blob is made for any value"),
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
      "    rd._unget = true                                # unget_token()\n    return read_blob_arg(f, req, rd)\n",
      "    return read_blob_arg(f, req, rd)\n"),
    m("BLOB1-S6 read_blob_start: the `(` is not consumed (KILL bd01, bd29)",
      "    f.blob_argv0 = rd.term_stack.top\n\n    get_token(false, rd) === nothing && return 0    # gets '('\n",
      "    f.blob_argv0 = rd.term_stack.top\n\n"),
    # ── pl-read.c read_blob_arg and read_blob_resume ──
    m("BLOB1-A1 read_blob_arg: an argument stops at `)` only (KILL bd16, bd30, bd44: the comma between arguments is a priority 1000 operator)",
      "    req.stop = \",)\"\n    req.maxpri = 999\n    req.positions = 0\n    return CTR_SUB\nend\n\n# PORT: pl-read.c read_blob_start",
      "    req.stop = \")\"\n    req.maxpri = 999\n    req.positions = 0\n    return CTR_SUB\nend\n\n# PORT: pl-read.c read_blob_start"),
    m("BLOB1-R1 read_blob_resume: `,` ends the blob (KILL bd16, bd30, bd44)",
      "    tk.character == Int(')') && return read_blob_end(f, tk, rd)\n    return read_blob_arg(f, req, rd)\nend\n",
      "    tk.character == Int(',') && return read_blob_end(f, tk, rd)\n    return read_blob_arg(f, req, rd)\nend\n"),
    m("BLOB1-R2 read_blob_resume: every token ends the blob (KILL bd16, bd30, bd44: `<t>(a, b)` ends after the first argument)",
      "    tk.character == Int(')') && return read_blob_end(f, tk, rd)\n    return read_blob_arg(f, req, rd)\nend\n",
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
      "(at.type === unavailable_blob && len >= 2 && at.name[1] == UInt8('<')) || return nothing\n",
      "(at.type === unavailable_blob && len >= 2 && at.name[1] == UInt8('>')) || return nothing\n", file=A),
    m("BLOB1-B2 deadBlobType: any blob type counts (KILL the white-box test: a text atom that looks like a blob has no dead type)",
      "(at.type === unavailable_blob && len >= 2 && at.name[1] == UInt8('<')) || return nothing\n",
      "(len >= 2 && at.name[1] == UInt8('<')) || return nothing\n", file=A),
    m("BLOB1-B3 deadBlobType: the search for `>` starts after the type name's first byte (KILL the white-box test `<>(x)`: the empty type)",
      "    e = findnext(==(UInt8('>')), at.name, 2)                     # memchr(text+1, '>', len-1)\n",
      "    e = findnext(==(UInt8('>')), at.name, 3)                     # memchr(text+1, '>', len-1)\n", file=A),
    m("BLOB1-B4 deadBlobType: the type name includes the `>` (KILL bd08, bd10, bd22)",
      "    return String(at.name[2:(e - 1)])\n",
      "    return String(at.name[2:e])\n", file=A),
    m("BLOB1-B5 deadBlobType: a text needs two bytes (EQUIVALENT: with one byte the only byte past the `<` is the padding NUL, so the search finds no `>`)",
      "(at.type === unavailable_blob && len >= 2 && at.name[1] == UInt8('<')) || return nothing\n",
      "(at.type === unavailable_blob && len >= 1 && at.name[1] == UInt8('<')) || return nothing\n", file=A,
      equivalent="src/pl-atom.jl lookupBlob stores the name with one NUL padding byte (blob_registration padding, sizeof(UInt8)): for len == 1 the search `findnext('>', name, 2)` sees only that NUL and returns nothing"),
    m("BLOB1-B6 deadBlobType: no bound on the position of `>` (EQUIVALENT: the bytes past `len` are NUL padding, never `>`)",
      "    (e === nothing || e > len) && return nothing\n",
      "    e === nothing && return nothing\n", file=A,
      equivalent="src/pl-atom.jl lookupBlob: the name past `length` is the registration's NUL padding (zeros), so a `>` found by findnext is always at an index <= len"),
    # ── pl-write.c write_unavailable (writeAtom's branch) ──
    m("BLOB1-W1 writeAtom: a dead blob writes as a generic blob (KILL bd01, bd26-bd28, bd35, bd36)",
      "        if at.type === unavailable_blob\n",
      "        if false\n", file=W),
    m("BLOB1-W2 writeAtom: the dead blob's write reports an error (KILL bd01, bd26)",
      "                Sputcode(Int(c), options.out) < 0 && return 0\n            end\n            return 1\n",
      "                Sputcode(Int(c), options.out) < 0 && return 0\n            end\n            return 0\n", file=W),
    m("BLOB1-W3 writeAtom: the dead blob's text loses its last character (KILL bd01, bd26)",
      "            for c in String(at.name[1:(at.length)])\n",
      "            for c in String(at.name[1:(at.length - 1)])\n", file=W),
    # ── pl-atom.c blob/2 ──
    m("BLOB1-F1 blob/2: a dead blob answers `unavailable` (KILL bd08, bd10, bd22, bd23, bd24)",
      "    if name == \"unavailable\"                                # PL_get_atom(A1, &a) && (a=deadBlobType(a))\n",
      "    if false                                                # PL_get_atom(A1, &a) && (a=deadBlobType(a))\n", file=F),
    m("BLOB1-F2 blob/2: a dead blob answers the name of its text's type with the `unavailable` type (KILL bd08, bd10)",
      "            dead === nothing || return PL_unify_atom(ld, A2, mk_sym(T, Symbol(dead))) ? FTRUE : FFALSE\n",
      "            dead === nothing || return PL_unify_atom(ld, A2, mk_sym(T, Symbol(name))) ? FTRUE : FFALSE\n", file=F),
]
