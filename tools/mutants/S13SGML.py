# ORIGINAL: S13SGML's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SGML.py — the mutation battery of library(sgml): packages/sgml/parser.jl, sgml2pl.jl and catalog.jl
# through test/library/test_s13sgml_swipl.jl. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13sgml_swipl.jl"]
TARGETS = T
P = "packages/sgml/parser.jl"
S = "packages/sgml/sgml2pl.jl"
C = "packages/sgml/catalog.jl"

MUTANTS = [
    dict(id='SGML-P1 a freed parser keeps its handle', file=P, targets=T,
         old='    _sgml_forget_parser(p)                              # the handle',
         new='    nothing                                             # the handle'),
    dict(id='SGML-P2 a character entity has no value', file=P, targets=T,
         old='v = char_entity_value(name)\n',
         new='v = 0\n'),
    dict(id='SGML-P3 removed space is not removed', file=P, targets=T,
         old='elseif env.space_mode == SP_REMOVE\n',
         new='elseif env.space_mode == SP_PRESERVE\n'),
    dict(id='SGML-P4 an end tag of an element that is not open is silent', file=P, targets=T,
         old='return gripe(p, ERC_NOT_OPEN, (e.name::dtd_symbol).name)',
         new='return true'),
    dict(id='SGML-P5 the catalogue DOCTYPE entry is not asked for a document without a DTD', file=P, targets=T,
         old='CAT_DOCTYPE, ename, nothing, nothing, IS_XML_DIALECT(d.dialect)',
         new='CAT_PUBLIC, ename, nothing, nothing, IS_XML_DIALECT(d.dialect)'),
    dict(id='SGML-C1 a PUBLIC entry never matches', file=C, targets=T,
         old='pubid !== nothing && result === nothing &&\n                        cs_streql(pubid, item.target)',
         new='false'),
    dict(id='SGML-C2 a DOCTYPE entry never matches', file=C, targets=T,
         old='name !== nothing && kind == CAT_DOCTYPE && result === nothing &&',
         new='false &&'),
    dict(id='SGML-C3 the keyword PUBLIC is not known', file=C, targets=T,
         old='return (CAT_PUBLIC, buffer)',
         new='return (CAT_OTHER, buffer)'),
    dict(id='SGML-C4 the keyword DOCTYPE is not known', file=C, targets=T,
         old='return (CAT_DOCTYPE, buffer)',
         new='return (CAT_OTHER, buffer)'),
    dict(id='SGML-S1 space(remove) preserves', file=S, targets=T,
         old='(p.dtd::dtd).space_mode = SP_REMOVE',
         new='(p.dtd::dtd).space_mode = SP_PRESERVE'),
    dict(id='SGML-S2 number(integer) keeps tokens', file=S, targets=T,
         old='(p.dtd::dtd).number_mode = NU_INTEGER',
         new='(p.dtd::dtd).number_mode = NU_TOKEN'),
    dict(id='SGML-S3 parse(element) does not stop after the first element', file=S, targets=T,
         old='if pd.stopat == SA_ELEMENT && (p.environments::sgml_environment).parent === nothing',
         new='if false'),
    dict(id='SGML-S4 a freed DTD keeps its handle', file=S, targets=T,
         old='d.magic == SGML_DTD_MAGIC && return nothing',
         new='return nothing'),
    dict(id='SGML-S5 dtd_property notations answers as a notation', file=S, targets=T,
         old='i == 8 && return dtd_prop_notations',
         new='i == 0 && return dtd_prop_notations'),
    dict(id='SGML-S6 content_length is not an integer', file=S, targets=T,
         old='_PL_get_arg(ld, 1, head, a)\n            len = PL_get_int64(ld, a)\n',
         new='_PL_get_arg(ld, 1, head, a)\n            len = nothing\n'),
]
