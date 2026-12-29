# ORIGINAL: S13DIVSGML's mutant list — no swipl-devel counterpart.
# tools/mutants/S13DIVSGML.py — the mutation battery of packages/sgml/error.jl and of the parts of sgml2pl.jl and
# parser.jl that test_s13divsgml_swipl.jl reaches. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
D = ["test/library/test_s13divsgml_swipl.jl"]
S = ["test/library/test_s13sgml_swipl.jl"]
TARGETS = D + S
E = "packages/sgml/error.jl"
G = "packages/sgml/sgml2pl.jl"
P = "packages/sgml/parser.jl"
U = "packages/sgml/util.jl"

MUTANTS = [
    dict(id='DSG-E1 a type error of an unbound value stays a type error', file=E, targets=TARGETS,
         old='if PL_is_variable(ld, arg) && what != "variable"',
         new='if false'),
    dict(id='DSG-E2 a domain error named variable keeps the unbound value', file=E, targets=TARGETS,
         old='        if PL_is_variable(ld, arg)\n',
         new='        if PL_is_variable(ld, arg) && what != "variable"\n'),
    dict(id='DSG-E3 a miscellaneous error has no message', file=E, targets=TARGETS,
         old='        PL_CHARS, codeunits(what))\n    return _sgml_raise(ld, fid, rc, except, formal, swi, msg)',
         new='        PL_CHARS, codeunits(what))\n    return _sgml_raise(ld, fid, rc, except, formal, swi, "")'),
    dict(id='DSG-E4 a missing file is a system error', file=E, targets=TARGETS,
         old='elseif arg == Base.Libc.ENOENT',
         new='elseif false'),
    dict(id='DSG-E5 a refused file is a system error', file=E, targets=TARGETS,
         old='elseif arg == Base.Libc.EACCES',
         new='elseif false'),
    dict(id='DSG-G1 the location name is the file only', file=G, targets=TARGETS,
         old='l.name_file === nothing ? l.name_entity : l.name_file',
         new='l.name_file'),
    dict(id='DSG-G2 positions(true) adds no position', file=G, targets=TARGETS,
         old='if pd.positions && put_tag_position(p, a + 1)',
         new='if false && put_tag_position(p, a + 1)'),
    dict(id='DSG-G3 a list value is one atom', file=G, targets=TARGETS,
         old='if def.islist && text !== nothing',
         new='if false && text !== nothing'),
    dict(id='DSG-P1 the first record end is kept', file=P, targets=TARGETS,
         old='            if p.first\n                c = Int(fetch_ocharbuf(cdata, offset))',
         new='            if false\n                c = Int(fetch_ocharbuf(cdata, offset))'),
    dict(id='DSG-P3 the end of the input is looked up as a byte', file=P, targets=TARGETS,
         old='    chr = Int(chr % UInt32)             # `wint_t` is unsigned',
         new='    # `wint_t` is unsigned'),
    dict(id='DSG-P2 a declared entity is read as its text only', file=P, targets=TARGETS,
         old='elseif e.content == EC_SDATA || e.content == EC_NDATA',
         new='elseif e.content == EC_NDATA'),
    dict(id='DSG-U1 a file is read one byte short', file=U, targets=TARGETS,
         old='    left = Int(filesize(RawFD(fd)))',
         new='    left = max(Int(filesize(RawFD(fd))) - 1, 0)'),
    dict(id='DSG-U2 the last record end of a file stays', file=U, targets=TARGETS,
         old='    if last_is_lf && n2 > 0',
         new='    if false && n2 > 0'),
    dict(id='DSG-P4 a quoted value that starts with a digit counts as a name', file=P, targets=TARGETS,
         old='\n                    DIG_FIRST\n',
         new='\n                    NAM_FIRST\n'),
    dict(id='DSG-P5 an unquoted value that starts with a digit counts as a name', file=P, targets=TARGETS,
         old='sgml_CH_DIGIT)\n                DIG_FIRST\n',
         new='sgml_CH_DIGIT)\n                NAM_FIRST\n'),
    dict(id='DSG-P6 an element without a state is incomplete', file=P, targets=TARGETS,
         old='same_state(def.final_state, env.state) || return false',
         new='(env.state !== nothing && same_state(def.final_state, env.state)) || return false'),
    dict(id='DSG-P7 an illegal UTF-8 code point is kept as a 16-bit integer, which add_cdata does not take', file=P, targets=TARGETS,
         old='                chr = Int(0xfffd)\n', new='                chr = 0xfffd\n'),
]
