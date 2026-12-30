# ORIGINAL: S13S1104P's mutant list — the pin of V11.0.4: the pin checks for a pin on a release tag, and the two functors that src/ATOMS
# of 11.0.4 names. Format: tools/mutate_drive.py's. NOT RUN (written edit-only): each KILL is read off the test named.
GS = 'test/test_gate_split.jl'
UP = 'test/core_lang/test_s13_1104b_tabling.jl'
TARGETS = [GS, UP]
SH = 'tools/lib_evidence.sh'
JL = 'tools/swipl_pin.jl'
TAB = 'src/pl-tabling.jl'
MUTANTS = [
    dict(id="S13S1104P-1 the shell check takes every text that starts with the version (KILL GS: 9.9.9-DIRTY and 9.9.90 are refused)", file=SH, targets=[GS],
         old='        if [ "$vg" != "$ver" ]; then\n', new='        if [ "${vg#"$ver"}" = "$vg" ]; then\n'),
    dict(id="S13S1104P-2 the Julia check takes every text that starts with the version (KILL GS: the same rows)", file=JL, targets=[GS],
         old=': vg == ver) ||\n', new=': startswith(vg, ver)) ||\n'),
    dict(id="S13S1104P-3 the shell check does not compare the tag with the version (KILL GS: tag V9.9.8)", file=SH, targets=[GS],
         old='{ [ "$tag" != "V$ver" ] || [ -n "$orc" ]; }', new='{ [ -n "$orc" ]; }'),
    dict(id="S13S1104P-4 the Julia check does not compare the tag with the version (KILL GS: tag V9.9.8)", file=JL, targets=[GS],
         old='(tag == "V" * ver && isempty(orc))', new='isempty(orc)'),
    dict(id="S13S1104P-5 the shell check allows a tag beside backports (KILL GS: the row with both)", file=SH, targets=[GS],
         old='{ [ "$tag" != "V$ver" ] || [ -n "$orc" ]; }', new='{ [ "$tag" != "V$ver" ]; }'),
    dict(id="S13S1104P-8 the shell check does not compare the tag's commit in the clone (KILL GS: the tag with another commit)", file=SH, targets=[GS],
         old='    elif [ "$at" != "$2" ]; then\n', new='    elif false; then\n'),
    dict(id="S13S1104P-9 the Julia check does not compare the tag's commit in the clone (KILL GS: the same rows)", file=JL, targets=[GS],
         old='    (isempty(at) || at == commit) && return nothing\n', new='    return nothing\n'),
    dict(id="S13S1104P-10 the shell check takes the tag object for its commit (KILL GS: both right)", file=SH, targets=[GS],
         old='"refs/tags/$1^{commit}"', new='"refs/tags/$1"'),
    dict(id="S13S1104P-11 the Julia check takes the tag object for its commit (KILL GS: both right)", file=JL, targets=[GS],
         old='ref = "refs/tags/$tag^{commit}"', new='ref = "refs/tags/$tag"'),
    dict(id="S13S1104P-12 the shell check takes a tag without a full commit (KILL GS: tags(\"\"))", file=SH, targets=[GS],
         old="    if ! printf '%s' \"$2\" | grep -qE '^[0-9a-f]{40}$'; then\n", new='    if false; then\n'),
    dict(id="S13S1104P-13 the Julia check takes a tag without a full commit (KILL GS: the same rows)", file=JL, targets=[GS],
         old='    occursin(r"^[0-9a-f]{40}$", commit) ||\n', new='    true ||\n'),
    dict(id="S13S1104P-6 a positive delayed literal is another functor (KILL UP test_wfs_model)", file=TAB, targets=[UP],
         old='builtin_functor("dtbl_dl", 2)', new='builtin_functor("comma", 2)'),
    dict(id="S13S1104P-7 a negative delayed literal is another functor (KILL UP test_wfs_model)", file=TAB, targets=[UP],
         old='builtin_functor("dtbl_tnot", 1)', new='builtin_functor("tnot", 1)'),
]
