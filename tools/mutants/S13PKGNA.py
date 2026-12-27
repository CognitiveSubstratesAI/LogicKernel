"""S13PKGNA: the package functions written or given their upstream names."""

_T = ["test/library/test_s13pkgna_wb.jl"]
TARGETS = _T

MUTANTS = [
    dict(id='S13PKGNA-1 utf8 two bytes unread', file='packages/yaml/yaml4pl.jl', targets=_T,
         old='        (2, 0xc0, 0xe0),\n', new='        (2, 0x00, 0xff),\n'),
    dict(id='S13PKGNA-2 utf8 continuation unchecked', file='packages/yaml/yaml4pl.jl', targets=_T,
         old='(input[i + k] & 0xc0) == 0x80, 1:(n - 1))\n        ) ||', new='true, 1:(n - 1))) ||'),
    dict(id='S13PKGNA-3 any charenc is UTF-8', file='packages/nlp/libstemmer.jl', targets=_T,
         old='    return SB_ENC_UNKNOWN\n', new='    return SB_ENC_UTF_8\n'),
    dict(id='S13PKGNA-4 ssl_err silent', file='packages/ssl/ssl4pl.jl', targets=_T,
         old='ssl_err(msg::String)::Nothing = print(_std_io(Base.stderr, 2), msg)', new='ssl_err(msg::String)::Nothing = nothing'),
    dict(id='S13PKGNA-5 no limit on choices', file='packages/semweb/atom.jl', targets=_T,
         old='    length(choices) < MAX_CHOICES || return false\n', new=''),
]
