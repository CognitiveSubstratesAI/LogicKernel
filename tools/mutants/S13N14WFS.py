# ORIGINAL: S13N14WFS's mutant list: upstream's WFS repairs 15ac02539 (an answer made unconditional counts as an answer of its
# worklist) and 74a460b04 (answer completion reads each literal in the table of the delay, '$tbl_answer_ac'/3).
# tools/mutants/S13N14WFS.py — run in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's.
# Verdicts: the battery has not run.
TB = 'src/pl-tabling.jl'
TARGETS = ['test/core_lang/test_s13upfix.jl', 'test/core_lang/test_tabling_tb5rows_swipl.jl']
MUTANTS = [
    dict(id='S13N14WFS-1 make_answer_unconditional does not mark the worklist as having answers (KILL: true_beside_removed)', file=TB,
         old='wl.has_answers = true\n        isempty(wl.delays)', new='isempty(wl.delays)'),
    dict(id='S13N14WFS-2 an unconditional answer after a conditional one does not mark the worklist', file=TB,
         old='wl.has_answers = true\n            simplify_answer', new='simplify_answer'),
    dict(id="S13N14WFS-3 '$tbl_answer_ac'/3 answers as '$tbl_answer'/3", file=TB,
         old='A3, TRIE_GEN_DELAY_INFO_TRIES, PL__ctx)', new='A3, TRIE_GEN_DELAY_INFO, PL__ctx)'),
    dict(id='S13N14WFS-4 a positive literal is not written with its table', file=TB,
         old='PL_cons_functor(ld, c1, dtbl_dl2, tmp, ret) || return false', new='true'),
    dict(id='S13N14WFS-5 a negative literal is written as tnot/1 of the table', file=TB,
         old='PL_cons_functor(ld, c1, dtbl_tnot1, c1) || return false', new='PL_cons_functor(ld, c1, tnot1, c1) || return false'),
    dict(id='S13N14WFS-6 the trie walk drops the tries flag', file='src/pl-trie.jl',
         old='unify_delay_info(ld, Data, tr, nid, skel, true)', new='unify_delay_info(ld, Data, tr, nid, skel, false)'),
]
