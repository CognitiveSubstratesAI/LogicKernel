# ORIGINAL: S13SG1's mutant list (packages/sgml: the character maps, the content-model engine, the name space
# lookup) — no swipl-devel counterpart.
# tools/mutants/S13SG1.py. NOT RUN YET (edit-only).
T = "test/library/test_s13sg1.jl"
TARGETS = [T]
M = "packages/sgml/model.jl"
C = "packages/sgml/charmap.jl"
X = "packages/sgml/xmlns.jl"
MUTANTS = [
    dict(id='S13SG1-1 an optional element has no equivalence link', file=M, targets=TARGETS,
         old='        link(from, to, nothing)\n        translate_one(m, from, to)\n',
         new='        translate_one(m, from, to)\n'),
    dict(id='S13SG1-2 a repeated element goes to the final state', file=M, targets=TARGETS,
         old='        translate_one(m, from, from)\n',
         new='        translate_one(m, from, to)\n'),
    dict(id='S13SG1-3 one-or-more does not loop', file=M, targets=TARGETS,
         old='        translate_one(m, to, to)\n', new=''),
    dict(id='S13SG1-4 the sequence does not advance', file=M, targets=TARGETS,
         old='            from = tmp\n', new=''),
    dict(id='S13SG1-5 an expanded state keeps the model just seen', file=M, targets=TARGETS,
         old='                        l === left ||\n', new='                        false ||\n'),
    dict(id='S13SG1-6 character data does not loop', file=M, targets=TARGETS,
         old='        link(from, from, CDATA_ELEMENT)\n', new=''),
    dict(id='S13SG1-7 same_state follows element transitions', file=M, targets=TARGETS,
         old='        if t.element === nothing && visit(to, visited)\n            find_same_state',
         new='        if visit(to, visited)\n            find_same_state'),
    dict(id='S13SG1-8 the engine is made on every call', file=M, targets=TARGETS,
         old='    if def.initial_state === nothing\n', new='    if true\n'),
    dict(id='S13SG1-9 an allowed element is listed twice', file=M, targets=TARGETS,
         old='        elseif !any(a -> a === e, allow)\n', new='        else\n'),
    dict(id='S13SG1-10 a dead end stays on the omitted path', file=M, targets=TARGETS,
         old='                resize!(path, pathlen)\n', new=''),
    dict(id='S13SG1-11 a tag that may not be omitted is omitted', file=M, targets=TARGETS,
         old='def !== nothing && def.omit_open && visit', new='def !== nothing && visit'),
    dict(id='S13SG1-12 upper case is classed CH_UCLETTER', file=C, targets=TARGETS,
         old="Int('A'), Int('Z'), sgml_CH_LCLETTER)", new="Int('A'), Int('Z'), sgml_CH_UCLETTER)"),
    dict(id='S13SG1-13 a range stops one short', file=C, targets=TARGETS,
         old='    for i in from:to\n', new='    for i in from:(to - 1)\n'),
    dict(id='S13SG1-14 the parser bindings are searched first', file=X, targets=TARGETS,
         old='    env = p.environments\n    while env !== nothing\n        n = env.xmlns\n',
         new='    env = p.environments\n    while env !== nothing && p.xmlns === nothing\n        n = env.xmlns\n'),
    dict(id='S13SG1-15 the prefix starts at the colon', file=X, targets=TARGETS,
         old='return @view s[7:end]', new='return @view s[6:end]'),
]
