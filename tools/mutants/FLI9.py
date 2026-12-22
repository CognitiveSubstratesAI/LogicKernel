# tools/mutants/FLI9.py - the mutation battery of FLI9 (pl-fli.c: PL_get_nchars/_chars, PL_get_text_as_atom, PL_get_uint64,
# PL_get_uintptr, PL_get_pointer, PL_get_compound_name_arity_sz/_arity, PL_get_module, PL_get_arg_sz/PL_get_arg of src/pl-fli.jl),
# run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as FLI8.py):
# `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# UNTESTED, nothing compiled: verdicts are the battery's. Every `old` was checked to occur exactly once in src/pl-fli.jl at the
# wip/fli7 head (a text count, no Julia). Killed by the testsets of test/core_lang/test_fli9_wb.jl (named in each id's KILL).
# TARGETS (audit D-0238): test_fli9_wb.jl calls every mutated function directly; no other source file calls the eleven names
# (the functions are new at FLI9: a text search of src/ finds them only in comments), so no other test file reaches the mutated code.
# TEST GAPS (no mutant, or equivalent for these rows):
#  - PL_get_text_as_atom's `PL_canonicalise_text(txt) == 1 || return nothing`: no row builds a text the canonicaliser refuses.
#  - PL_get_nchars' `length(txt.text)`: for every text the rows build, `txt.length` after PL_mb_text equals the byte count, so a
#    mutant reading `txt.length` would survive; the byte count is read from the vector for the ENC_UTF8 case only.
#  - PL_get_compound_name_arity_sz's `$expr` name (no row builds a compound whose head is no symbol) and the
#    VALID_INT_ARITY bound of PL_get_compound_name_arity (no row has an arity above INT_MAX).
#  - PL_get_pointer's `p === nothing && return nothing` guard is redundant in Julia (`return p` answers `nothing` itself):
#    no mutant.
T = [
    "test/core_lang/test_fli9_wb.jl",
    "test/core_lang/test_error_rows.jl",
    "test/core_lang/test_fli10_wb.jl",
    "test/core_lang/test_fli_api1_cells.jl",
    "test/files/test_open_close_swipl.jl",
]
# TARGETS widened (FLI-S06B, D-0238): every test file that names a mutated function after the merge of the FLI lanes.
TARGETS = T                                    # the baseline's (mutate_ci.py plan reads TARGETS)
MUTANTS = [
    dict(id='FLI9-GN1 PL_get_nchars: the text is not recoded to UTF-8 (KILL the é row and the refused-target row)', file='src/pl-fli.jl', targets=T,
         old='    PL_mb_text(txt, flags) || return nothing                # PL_mb_text(&text, flags)\n    return (length(txt.text), txt.text)',
         new='    return (length(txt.text), txt.text)'),
    dict(id='FLI9-GN2 PL_get_nchars: the length is one too many (KILL the length rows)', file='src/pl-fli.jl', targets=T,
         old='return (length(txt.text), txt.text)',
         new='return (length(txt.text) + 1, txt.text)'),
    dict(id='FLI9-GN3 PL_get_nchars: a string is read though only atoms are asked for (KILL the string with CVT_ATOM row)', file='src/pl-fli.jl', targets=T,
         old='txt = PL_get_text(ld, l, flags)                         # PL_get_text(l, &text, flags)',
         new='txt = PL_get_text(ld, l, flags | CVT_STRING)               # PL_get_text(l, &text, flags)'),
    dict(id='FLI9-GN4 PL_get_nchars: no text, still an answer (KILL the compound and variable rows)', file='src/pl-fli.jl', targets=T,
         old='txt = PL_get_text(ld, l, flags)                         # PL_get_text(l, &text, flags)\n    txt === nothing && return nothing',
         new='txt = PL_get_text(ld, l, flags)                         # PL_get_text(l, &text, flags)\n    txt === nothing && return (0, UInt8[])'),
    dict(id='FLI9-GC1 PL_get_chars: the length is answered, not the bytes (KILL the bytes rows)', file='src/pl-fli.jl', targets=T,
         old='    return r[2]\nend\n\n# PORT: pl-fli.c PL_get_text_as_atom',
         new='    return r[1]\nend\n\n# PORT: pl-fli.c PL_get_text_as_atom'),
    dict(id='FLI9-TA1 PL_get_text_as_atom: the isAtom shortcut is dropped (KILL the flags 0 rows)', file='src/pl-fli.jl', targets=T,
         old='    a === nothing || return a\n    txt = PL_get_text(ld, t, flags) ',
         new='    txt = PL_get_text(ld, t, flags) '),
    dict(id='FLI9-TA2 PL_get_text_as_atom: the atom of another text (KILL the string, integer and é rows)', file='src/pl-fli.jl', targets=T,
         old='return _atom_from_text(T, _text_string(txt))            # *a = ta',
         new='return _atom_from_text(T, _text_string(txt) * "x")      # *a = ta'),
    dict(id='FLI9-TA3 PL_get_text_as_atom: flags ignored, the text read as any (KILL the CVT_STRING-only integer row)', file='src/pl-fli.jl', targets=T,
         old='txt = PL_get_text(ld, t, flags)                         # PL_get_text(t, &text, flags)',
         new='txt = PL_get_text(ld, t, CVT_ALL)                       # PL_get_text(t, &text, flags)'),
    dict(id='FLI9-U1 PL_get_uint64: the exception is raised (KILL the exception rows)', file='src/pl-fli.jl', targets=T,
         old='PL_get_uint64(ld::PL_local_data{T}, t::term_t) where {T} = pl_get_uint64(ld, t, false)',
         new='PL_get_uint64(ld::PL_local_data{T}, t::term_t) where {T} = pl_get_uint64(ld, t, true)'),
    dict(id='FLI9-UP1 PL_get_uintptr: a negative integer is a pointer size (KILL the -1 row)', file='src/pl-fli.jl', targets=T,
         old='val < 0 && return nothing ',
         new='val < -1 && return nothing '),
    dict(id='FLI9-UP2 PL_get_uintptr: the value is one more (KILL the value rows)', file='src/pl-fli.jl', targets=T,
         old='return UInt(val)  ',
         new='return UInt(val + 1)  '),
    dict(id='FLI9-UP3 PL_get_uintptr: a term that is no integer is not refused first (KILL the atom row: nothing < 0)', file='src/pl-fli.jl', targets=T,
         old='    val === nothing && return nothing\n    val < 0 && return nothing',
         new='    val < 0 && return nothing'),
    dict(id='FLI9-PP1 PL_get_pointer: the pointer is one more (KILL the value rows)', file='src/pl-fli.jl', targets=T,
         old='return p                                                # *ptr = intToPointer((uintptr_t)p)',
         new='return p + 1                                            # *ptr = intToPointer((uintptr_t)p)'),
    dict(id='FLI9-CN1 PL_get_compound_name_arity_sz: an atom is a compound (KILL the atom rows)', file='src/pl-fli.jl', targets=T,
         old='if k == DU_WORD && _is_gcompound(w)                     # isTerm(w)\n        f = ld.gstack[valPtr(w)]                            # FunctorDef fd',
         new='if k == DU_WORD                                         # isTerm(w)\n        f = ld.gstack[valPtr(w)]                            # FunctorDef fd'),
    dict(id='FLI9-CN2 PL_get_compound_name_arity_sz: the arity is one more (KILL the arity rows)', file='src/pl-fli.jl', targets=T,
         old='return (_atom_value(ld, name), arity)               # *name = fd->name; *arity = fd->arity',
         new='return (_atom_value(ld, name), arity + 1)           # *name = fd->name; *arity = fd->arity'),
    dict(id='FLI9-CA1 PL_get_compound_name_arity: no compound is not refused first (KILL the atom rows: nothing[2])', file='src/pl-fli.jl', targets=T,
         old='    r === nothing && return nothing\n    (r[2] < 0 ||',
         new='    (r[2] < 0 ||'),
    dict(id='FLI9-GM1 PL_get_module: the module of user, whatever the atom (KILL the m9a/m9b rows)', file='src/pl-fli.jl', targets=T,
         old='return lookupModule(_query_gd(ld), a)                   # *m = lookupModule(a)',
         new='return lookupModule(_query_gd(ld), mk_sym(T, :user))    # *m = lookupModule(a)'),
    dict(id='FLI9-GM2 PL_get_module: a term that is no atom is not refused (KILL the integer rows: lookupModule(nothing))', file='src/pl-fli.jl', targets=T,
         old='    a === nothing && return nothing\n    return lookupModule(_query_gd(ld), a) ',
         new='    return lookupModule(_query_gd(ld), a) '),
    dict(id='FLI9-GA1 PL_get_arg_sz: index 0 is an argument (KILL the index 0 rows)', file='src/pl-fli.jl', targets=T,
         old='index > 0        # isTerm(w) && index > 0',
         new='index >= 0       # isTerm(w) && index > 0'),
    dict(id='FLI9-GA2 PL_get_arg_sz: index arity+1 is an argument (KILL the index 4 rows)', file='src/pl-fli.jl', targets=T,
         old='if index <= arityFunctor(ld.functors, f)            # --index < arity',
         new='if index <= arityFunctor(ld.functors, f) + 1        # --index < arity'),
    dict(id='FLI9-GA3 PL_get_arg_sz: the last argument is out of range (KILL the index 3 rows)', file='src/pl-fli.jl', targets=T,
         old='if index <= arityFunctor(ld.functors, f)            # --index < arity',
         new='if index < arityFunctor(ld.functors, f)             # --index < arity'),
    dict(id='FLI9-GA4 PL_get_arg_sz: the cell before the argument (KILL the argument rows)', file='src/pl-fli.jl', targets=T,
         old='_slot_from_cell!(ld, a + 1, valPtr(w) + index)  # setHandle(a, linkValI(&f->arguments[index]))',
         new='_slot_from_cell!(ld, a + 1, valPtr(w) + index - 1)  # setHandle(a, linkValI(&f->arguments[index]))'),
    dict(id='FLI9-GA5 PL_get_arg_sz: the answer is false after the put (KILL the argument rows)', file='src/pl-fli.jl', targets=T,
         old='_slot_from_cell!(ld, a + 1, valPtr(w) + index)  # setHandle(a, linkValI(&f->arguments[index]))\n            return true',
         new='_slot_from_cell!(ld, a + 1, valPtr(w) + index)  # setHandle(a, linkValI(&f->arguments[index]))\n            return false'),
    dict(id='FLI9-GG1 PL_get_arg: index 0 is a fatal error (KILL the index 0 PL_get_arg rows)', file='src/pl-fli.jl', targets=T,
         old='index >= 0 && return PL_get_arg_sz(ld, index, t, a) ',
         new='index > 0 && return PL_get_arg_sz(ld, index, t, a) '),
    dict(id='FLI9-GG2 PL_get_arg: a negative index is no fatal error (KILL the negative-index row)', file='src/pl-fli.jl', targets=T,
         old='    fatalError("PL_get_arg() negative index: $index")       # fatalError("PL_get_arg() negative index: %d", index)\n',
         new=''),
]
# ORIGINAL: FLI9's mutant list - a test tool with no twin in swipl-devel.
