# ORIGINAL: READ-OPTIONS-1/2's mutant list — no swipl-devel counterpart.
# tools/mutants/READOPTS.py — the mutation battery of the unicode_atoms read option (READ-OPTIONS-1/2): src/os/pl-prologflag.jl
# `ensure_unicode_normalize_hook`, `atom_to_unicode_atoms_ex`; src/pl-read.jl `atom_text_has_non_ascii`, `atom_text_not_in_nfc`,
# get_token's policy at `functor:`, and the option's arm in `read_term_from_stream` and `read_clause` — run ONCE, in CI
# (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as RD1c.py): `id`, `file`, `old` (must occur EXACTLY once), `new`,
# optional `equivalent` and `targets`. Killed by test/core_text/test_read_stream_swipl.jl (rows rt304, rt324-rt338: the ids name them);
# the nfc refusal by test_canonical_readatom_swipl.jl and test_read_positions_swipl.jl. Verdicts: the battery has not run.
# The `old` strings are in the formatted style BEFORE `tools/warm.sh fmt` (no daemon here): RE-FIT any that fmt rewraps. Each `old` was
# counted to occur exactly once in its file with a python3 -I checker (a text count, no Julia).
# TARGETS (audit D-0238): the tokeniser and the option scan are shared reader code, so every reader test file is named, and the flag
# files that list unicode_atoms; test_type_discipline.jl.
# NOT LISTED: `c >= 0x300 &&` removed from atom_text_not_in_nfc (no unquoted atom carries a control below U+0300 whose wcwidth is
#   below 1, so no row can tell: not proved equivalent, left out); the set_prolog_flag(unicode_atoms) arm and open/4's option (out of scope).
TS = "test/core_text/test_read_stream_swipl.jl"
TARGETS = [
    TS,
    "test/core_text/test_read_comments_swipl.jl",
    "test/core_text/test_read_positions_swipl.jl",
    "test/core_text/test_canonical_readatom_swipl.jl",
    "test/core_text/test_read_term_swipl.jl",
    "test/core_lang/test_read_swipl.jl",
    "test/core_lang/test_lane_d_swipl.jl",     # S13O: rows d385-d387, n00-n13 read the hook field
    "test/core_lang/test_read_dict_swipl.jl",
    "test/core_lang/test_set_flag_swipl.jl",
    "test/core_lang/test_prolog_flag_swipl.jl",
    "test/core_lang/test_push_flag_swipl.jl",
    "test/test_type_discipline.jl",
]
# NARROWED (audit D-1248 (2), D-1250 (3)): RDOPT-A3 (declared equivalent: it must survive, and a survivor's run is doubled by the reach pass, so its
# six read files ran 42 minutes) names the one file that reaches atom_text_has_non_ascii: unicode_atoms(reject) is read only there
# (rt325, rt327, rt331, rt332, rt334). RDOPT-A1 and RDOPT-N4 (the answer "true for every text") are narrowed to the same file and declare
# `expect="hang", site="read_clause"` (the G1GC1 precedent, tools/mutants/G1GC1.py G1GC1-K12): in that file they do not fail a test, they never
# end (read_clause refuses the end token after a refused atom and retries it, pl-read.jl read_clause). The cut reads "caught (hang)" only when
# the SIGQUIT stack tail of the cut shows read_clause; a bare cut stays a blocking TIMEOUT.
NARROW = [TS]
R = "src/pl-read.jl"
P = "src/os/pl-prologflag.jl"
NFC = "atom_text_not_in_nfc(rd.gd, b, start, rd.here - start)"
ASC = "atom_text_has_non_ascii(b, start, rd.here - start)"
TM = "        rd.unicode_atoms = mode\n    elseif rd.unicode_atoms == S_UATOMS_NFC && !ensure_unicode_normalize_hook(ld, true)\n"
CM = "            rd.unicode_atoms = mode\n        elseif rd.unicode_atoms == S_UATOMS_NFC && !ensure_unicode_normalize_hook(ld, true)\n"


def m(id, old, new, file=R, equivalent=None, targets=None, **extra):
    d = dict(id=id, file=file, old=old, new=new, targets=targets or TARGETS)
    if equivalent is not None:
        d["equivalent"] = equivalent
    d.update(extra)                              # expect= / site= (a mutant that must hang, tools/mutate_ci.py)
    return d


MUTANTS = [
    # ── pl-read.c atom_text_has_non_ascii ──
    m("RDOPT-A1 atom_text_has_non_ascii answers true for every text (KILL rt325: reject on f(X))",
      "        b[i] >= 0x80 && return true\n    end\n    return false\n",
      "        b[i] >= 0x80 && return true\n    end\n    return true\n",
      targets=NARROW, expect="hang", site="read_clause"),
    m("RDOPT-A2 atom_text_has_non_ascii answers false for every text (KILL rt327, rt332, rt334)",
      "        b[i] >= 0x80 && return true\n    end\n    return false\n",
      "        b[i] >= 0x80 && return false\n    end\n    return false\n"),
    m("RDOPT-A3 atom_text_has_non_ascii compares `> 0x80` (EQUIVALENT: a UTF-8 text with a non-ASCII character has a lead byte of 0xC2 or more, so some byte exceeds 0x80)",
      "        b[i] >= 0x80 && return true\n",
      "        b[i] > 0x80 && return true\n", targets=NARROW,
      equivalent="src/os/pl-utf8.jl, src/pl-read.jl:2221: every non-ASCII UTF-8 sequence starts with a byte of at least 0xC2, which `> 0x80` also catches (0x80 alone is a continuation byte); RE-OPEN IF atom text can hold bytes that are not well-formed UTF-8"),
    # ── pl-read.c atom_text_not_in_nfc ──
    m("RDOPT-N1 atom_text_not_in_nfc starts at U+0301 (KILL rt333: U+0300)",
      "        if c >= 0x300 && PL_wcwidth(c) < 1\n            any_combining = true\n",
      "        if c >= 0x301 && PL_wcwidth(c) < 1\n            any_combining = true\n"),
    m("RDOPT-N2 atom_text_not_in_nfc starts at U+0302 (KILL rt329, rt333: U+0301, U+0300)",
      "        if c >= 0x300 && PL_wcwidth(c) < 1\n            any_combining = true\n",
      "        if c >= 0x302 && PL_wcwidth(c) < 1\n            any_combining = true\n"),
    m("RDOPT-N3 atom_text_not_in_nfc needs a width below 0 (KILL rt329, rt333, rt335: wcwidth of a combining mark is 0)",
      "        if c >= 0x300 && PL_wcwidth(c) < 1\n            any_combining = true\n",
      "        if c >= 0x300 && PL_wcwidth(c) < 0\n            any_combining = true\n"),
    m("RDOPT-N4 atom_text_not_in_nfc answers true for every text (KILL rt324, rt328, rt338: error reads f(X) and a precomposed atom)",
      "    atom_text_has_non_ascii(b, s, len) || return false\n\n    hook = gd.atoms.normalize_hook\n",
      "    return true\n\n    hook = gd.atoms.normalize_hook\n",
      targets=NARROW, expect="hang", site="read_clause"),
    # ── pl-read.c get_token, the policy at `functor:` ──
    m("RDOPT-G1 get_token: the error mode checks nothing (KILL rt329, rt333, rt335)",
      "    if rd.unicode_atoms == S_UATOMS_ERROR       # switch",
      "    if false       # switch"),
    m("RDOPT-G2 get_token: the reject mode checks nothing (KILL rt327, rt332, rt334)",
      "    elseif rd.unicode_atoms == S_UATOMS_REJECT\n",
      "    elseif false\n"),
    m("RDOPT-G3 get_token: the error mode refuses with non_ascii_atom (KILL rt329, rt335)",
      'errorWarning("non_nfc_atom", nothing, rd)',
      'errorWarning("non_ascii_atom", nothing, rd)'),
    m("RDOPT-G4 get_token: the reject mode refuses with non_nfc_atom (KILL rt327, rt332)",
      'errorWarning("non_ascii_atom", nothing, rd)',
      'errorWarning("non_nfc_atom", nothing, rd)'),
    m("RDOPT-G5 get_token: the error mode tests for non-ASCII text (KILL rt328, rt338: a precomposed atom is read; rt329: a mark on ASCII)",
      "if " + NFC, "if " + ASC),
    m("RDOPT-G6 get_token: the reject mode tests for a combining mark (KILL rt327, rt332, rt334: a precomposed atom is refused)",
      "if " + ASC, "if " + NFC),
    m("RDOPT-G7 get_token: a refused atom does not stop the token (KILL rt327, rt329: the atom is read)",
      '                errorWarning("non_nfc_atom", nothing, rd)\n                return nothing\n',
      '                errorWarning("non_nfc_atom", nothing, rd)\n'),
    # ── pl-prologflag.c atom_to_unicode_atoms_ex ──
    m("RDOPT-U1 atom_to_unicode_atoms_ex: the error atom names the reject mode (KILL rt324, rt328, rt329)",
      "    elseif k == sym_key(mk_sym(T, :error))\n        m = S_UATOMS_ERROR\n",
      "    elseif k == sym_key(mk_sym(T, :error))\n        m = S_UATOMS_REJECT\n", file=P),
    m("RDOPT-U2 atom_to_unicode_atoms_ex: the reject atom names the error mode (KILL rt327, rt332)",
      "    elseif k == sym_key(mk_sym(T, :reject))\n        m = S_UATOMS_REJECT\n",
      "    elseif k == sym_key(mk_sym(T, :reject))\n        m = S_UATOMS_ERROR\n", file=P),
    m("RDOPT-U3 atom_to_unicode_atoms_ex: the accept atom is a domain error (KILL rt304, rt330, rt337)",
      "    if k == sym_key(mk_sym(T, :accept))\n",
      "    if k == sym_key(mk_sym(T, :acceptt))\n", file=P),
    m("RDOPT-U4 atom_to_unicode_atoms_ex: the domain error names another domain (KILL rt326, rt336)",
      "PL_error(ld, ERR_DOMAIN, mk_sym(T, :unicode_atoms), v)",
      "PL_error(ld, ERR_DOMAIN, mk_sym(T, :unicode_atom), v)", file=P),
    m("RDOPT-U5 atom_to_unicode_atoms_ex: a bad atom answers a mode, not nothing (KILL rt326, rt336)",
      "        PL_error(ld, ERR_DOMAIN, mk_sym(T, :unicode_atoms), v)\n        return nothing\n",
      "        PL_error(ld, ERR_DOMAIN, mk_sym(T, :unicode_atoms), v)\n        return S_UATOMS_ACCEPT\n", file=P),
    m("RDOPT-U6 atom_to_unicode_atoms_ex: nfc does not ask for the hook (KILL the nfc refusals: test_canonical_readatom_swipl.jl, test_read_positions_swipl.jl)",
      "    ensure_hook && m == S_UATOMS_NFC && !ensure_unicode_normalize_hook(ld, true) &&\n        return nothing\n",
      "    ensure_hook && false && !ensure_unicode_normalize_hook(ld, true) &&\n        return nothing\n", file=P),
    # ── pl-prologflag.c ensure_unicode_normalize_hook ──
    m("RDOPT-H1 ensure_unicode_normalize_hook: a request after the attempt answers false, not the hook's error (EQUIVALENT: with the attempt flag set the hook is installed, the branch is reached only after PL_atom_normalize_hook(nothing))",
      "        return mandatory ? hook_missing_error(ld) : false\n    gd.atoms.normalize_hook_load_attempted = true\n",
      "        return false\n    gd.atoms.normalize_hook_load_attempted = true\n", file=P,
      equivalent="src/os/pl-prologflag.jl ensure_unicode_normalize_hook: the attempt flag is set only together with the hook's install (the next statements), and the flag is reset only by PL_atom_normalize_hook(…, nothing), which no code calls; RE-OPEN IF a caller removes the hook"),
    m("RDOPT-H2 ensure_unicode_normalize_hook: the hook is never installed (KILL n01-n13 of test_lane_d_swipl.jl: the first nfc request raises existence_error(hook, unicode_normalize))",
      "    PL_atom_normalize_hook(gd, ld, _normalize_hook)",
      "    nothing", file=P),
    m("RDOPT-H3 ensure_unicode_normalize_hook: an installed hook is not recognised (KILL n02: the second nfc request raises)",
      "    gd.atoms.normalize_hook !== nothing && return true                      # if",
      "    false && return true                      # if", file=P),
    m("RDOPT-H4 PL_atom_normalize_hook: the atom_normalize_hook flag is not set (KILL n13: the flag stays false)",
      "    PL_set_prolog_flag(gd, ld, \"atom_normalize_hook\", new !== nothing)\n",
      "    nothing\n", file=P),
    m("RDOPT-H5 PL_atom_normalize_hook: the flag is set false (KILL n13)",
      "    PL_set_prolog_flag(gd, ld, \"atom_normalize_hook\", new !== nothing)\n",
      "    PL_set_prolog_flag(gd, ld, \"atom_normalize_hook\", false)\n", file=P),
    m("RDOPT-H6 PL_atom_normalize_hook: the hook is not stored (KILL n01-n13: the first nfc request raises)",
      "    gd.atoms.normalize_hook = new                                           # GD->atoms.normalize_hook = new\n",
      "", file=P),
    m("RDOPT-H7 atom_text_not_in_nfc: the hook field is never read (KILL n11, n12: a combining mark NFC keeps is refused after the install)",
      "    hook = gd.atoms.normalize_hook\n    if hook !== nothing                             # if",
      "    hook = nothing\n    if hook !== nothing                             # if"),
    m("RDOPT-H8 atom_text_not_in_nfc: without a hook a combining mark is NFC (KILL d385, d387 of test_lane_d_swipl.jl: the pin raises non_nfc_atom)",
      "    # No precise hook available; treat the combining-mark presence as \"not in NFC\" (pl-read.c:964-968)\n    return any_combining\n",
      "    # No precise hook available; treat the combining-mark presence as \"not in NFC\" (pl-read.c:964-968)\n    return false\n"),
    m("RDOPT-H9 get_token: the nfc policy ignores the hook field and always normalises (EQUIVALENT: an nfc read is reached only after ensure_unicode_normalize_hook installed the hook)",
      "rd.unicode_atoms == S_UATOMS_NFC ? rd.gd.atoms.normalize_hook : nothing",
      "rd.unicode_atoms == S_UATOMS_NFC ? _normalize_hook : nothing",
      equivalent="src/pl-read.jl read_term_from_stream, and read_clause call ensure_unicode_normalize_hook before an nfc rd.unicode_atoms is read, and the hook is the one function `_normalize_hook`; RE-OPEN IF a path sets rd.unicode_atoms to nfc without the call"),
    # ── the option's arm in read_term_from_stream and read_clause ──
    m("RDOPT-O1 read_term_from_stream: the option's mode is not applied (KILL rt327, rt329)",
      TM, "        nothing\n    elseif rd.unicode_atoms == S_UATOMS_NFC && !ensure_unicode_normalize_hook(ld, true)\n"),
    m("RDOPT-O2 read_term_from_stream: a bad mode does not end the read (KILL rt326)",
      "        mode = atom_to_unicode_atoms_ex(ld, opt_unicode_atoms::T, true)\n        mode === nothing && return false\n",
      "        mode = atom_to_unicode_atoms_ex(ld, opt_unicode_atoms::T, true)\n        mode === nothing && (mode = S_UATOMS_ACCEPT)\n"),
    m("RDOPT-O3 read_clause: the option's mode is not applied (KILL rt334, rt335)",
      CM, "            nothing\n        elseif rd.unicode_atoms == S_UATOMS_NFC && !ensure_unicode_normalize_hook(ld, true)\n"),
    m("RDOPT-O4 read_clause: a bad mode does not end the read (KILL rt336)",
      "            mode = atom_to_unicode_atoms_ex(ld, opt_unicode_atoms::T, true)\n            if mode === nothing\n",
      "            mode = atom_to_unicode_atoms_ex(ld, opt_unicode_atoms::T, true)\n            if mode === nothing && false\n"),
]
