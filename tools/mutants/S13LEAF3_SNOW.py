# ORIGINAL: S13LEAF3 — the rows of S13SNOW1 whose code is on this line, against the white-box test. NOT RUN.
T = ["test/library/test_s13leaf3_snowball.jl"]
TARGETS = T

MUTANTS = [
    dict(
        id='SNOW-skip-cont',
        file='packages/nlp/snowball_runtime.jl',
        targets=T,
        old='                    (b >= 0xC0 || b < 0x80) && break\n',
        new='                    break\n',
    ),
    dict(
        id='SNOW-utf8-3',
        file='packages/nlp/snowball_runtime.jl',
        targets=T,
        old='    (b0 < 0xE0 || c == l) && return (2, (b0 & 0x1F) << 6 | (b1 & 0x3F))\n',
        new='    return (2, (b0 & 0x1F) << 6 | (b1 & 0x3F))\n',
    ),
    dict(
        id='SNOW-ingroup-min',
        file='packages/nlp/snowball_runtime.jl',
        targets=T,
        old='function in_grouping_U(z::SN_env, s::Vector{UInt8}, min::Int, max::Int, repeat::Int)::Int\n    while true\n        w, ch = get_utf8(z.p, z.c, z.l)\n        w == 0 && return -1\n        if ch > max ||',
        new='function in_grouping_U(z::SN_env, s::Vector{UInt8}, min::Int, max::Int, repeat::Int)::Int\n    while true\n        w, ch = get_utf8(z.p, z.c, z.l)\n        w == 0 && return -1\n        if',
    ),
    dict(
        id='SNOW-eqs-b-lb',
        file='packages/nlp/snowball_runtime.jl',
        targets=T,
        old='    z.c - z.lb < s_size && return 0\n',
        new='    z.c < s_size && return 0\n',
    ),
    dict(
        id='SNOW-among-func',
        file='packages/nlp/snowball_runtime.jl',
        targets=T,
        old='function find_among_b(\n    call::F, z::SN_env, v::Vector{SN_among}, v_size::Int\n)::Int where {F <: Function}',
        new='function find_among_b(\n    call::F, z::SN_env, v::Vector{SN_among}, v_size::Int\n)::Int where {F <: Function}\n    call = (_, _) -> 1',
    ),
    dict(
        id='SNOW-replace-c',
        file='packages/nlp/snowball_runtime.jl',
        targets=T,
        old='            z.c += adjustment\n',
        new='            z.c += 0\n',
    ),
    dict(
        id='SNOW-insert-ket',
        file='packages/nlp/snowball_runtime.jl',
        targets=T,
        old='    bra <= z.ket && (z.ket += adjustment)\n',
        new='',
    ),
    dict(
        id='SNOW-slice-to',
        file='packages/nlp/snowball_runtime.jl',
        targets=T,
        old='    copyto!(p, 1, z.p, z.bra + 1, len)\n',
        new='    copyto!(p, 1, z.p, z.bra, len)\n',
    ),
    dict(
        id='SNOW-code-en',
        file='packages/nlp/stemmer/modules_utf8.jl',
        targets=T,
        old='    ("en", 3),\n',
        new='    ("en", 10),\n',
    ),
    dict(
        id='SNOW-enc-unknown',
        file='packages/nlp/libstemmer.jl',
        targets=T,
        old='    return SB_ENC_UNKNOWN\n',
        new='    return SB_ENC_UTF_8\n',
    ),
]
