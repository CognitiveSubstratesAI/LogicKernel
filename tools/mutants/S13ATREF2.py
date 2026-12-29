# ORIGINAL: S13ATREF2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13ATREF2.py — atom references of the foreign libraries. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13atref2_wb.jl"]
TARGETS = T

MUTANTS = [
    dict(id='ATREF2-chunk-unreg', file='packages/http/http_chunked.jl', targets=T,
         old='        PL_unregister_atom(ld, tr.value)\n', new=''),
    dict(id='ATREF2-ssl-unreg', file='packages/ssl/ssl4pl.jl', targets=T,
         old='        PL_unregister_atom(instance.config.gd.atoms, instance.config.atom)\n', new=''),
    dict(id='ATREF2-crypto-acquire', file='packages/ssl/crypto4pl.jl', targets=T,
         old='        acquire_hash_context(context, ld.atoms, _deref_loc(ld, -(tcontext + 1))[2])\n', new=''),
    dict(id='ATREF2-crypto-reg', file='packages/ssl/crypto4pl.jl', targets=T,
         old='        PL_register_atom(ld.atoms, context.atom)\n', new=''),
    dict(id='ATREF2-snow-reg', file='packages/nlp/snowball.jl', targets=T,
         old='    PL_register_atom(ld, lang)\n', new=''),
    dict(id='ATREF2-snow-unreg', file='packages/nlp/snowball.jl', targets=T,
         old='            PL_unregister_atom(ld, s.language)\n', new=''),
    dict(id='ATREF2-archive-unreg', file='packages/archive/archive4pl.jl', targets=T,
         old='        PL_unregister_atom(ar.ld.atoms, ar.symbol, ar.ld)\n', new=''),
    dict(id='ATREF2-pcre-acquire', file='packages/pcre/pcre4pl.jl', targets=T,
         old='    re.symbol = symbol\n', new=''),
    dict(id='ATREF2-memfile-compare', file='packages/clib/memfile.jl', targets=T,
         old='    return cmp(na, nb)\n', new='    return cmp(nb, na)\n'),
]
