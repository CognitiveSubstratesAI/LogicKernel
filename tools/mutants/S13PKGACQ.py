"""S13PKGACQ: the symbol of a package blob's record, set where the blob is made (the C sets it in the acquire hook);
ssl_read, ssl_write and ssl_inspect_status with a connected peer."""

_T = ["test/library/test_s13pkgacq_wb.jl"]
_S = ["test/library/test_s13pkgacq_ssl_wb.jl"]
TARGETS = _T + _S

MUTANTS = [
    dict(id='S13PKGACQ-1 archive-symbol-zero', file='packages/archive/archive4pl.jl', targets=_T,
         old='    ar.symbol = symbol\n',
         new='    ar.symbol = word(0)\n'),
    dict(id='S13PKGACQ-2 dbenv-symbol-unset', file='packages/bdb/bdb4pl.jl', targets=_T,
         old='function acquire_dbenv(p::dbenvh)::Nothing\n    p.symbol = true\n',
         new='function acquire_dbenv(p::dbenvh)::Nothing\n    p.symbol = false\n'),
    dict(id='S13PKGACQ-3 db-symbol-unset', file='packages/bdb/bdb4pl.jl', targets=_T,
         old='function acquire_db(p::dbh)::Nothing\n    p.symbol = true\n',
         new='function acquire_db(p::dbh)::Nothing\n    p.symbol = false\n'),
    dict(id='S13PKGACQ-4 snapshot-symbol-unset', file='packages/semweb/snapshot.jl', targets=_T,
         old='    ss.symbol = _atom_word!(ld, symbol)\n',
         new='    ss.symbol = word(0)\n'),
    dict(id='S13PKGACQ-5 a timed-out read wire is retried', file='packages/ssl/ssl4pl.jl', targets=_S,
         old='sread !== nothing && (sread.flags & SIO_TIMEOUT) != 0 && return SSL_PL_ERROR',
         new='sread !== nothing && (sread.flags & SIO_TIMEOUT) != 0 && return SSL_PL_RETRY'),
    dict(id='S13PKGACQ-6 a timed-out write wire is retried', file='packages/ssl/ssl4pl.jl', targets=_S,
         old='swrite !== nothing && (swrite.flags & SIO_TIMEOUT) != 0 && return SSL_PL_ERROR',
         new='swrite !== nothing && (swrite.flags & SIO_TIMEOUT) != 0 && return SSL_PL_RETRY'),
    dict(id='S13PKGACQ-7 close_notify is an error', file='packages/ssl/ssl4pl.jl', targets=_S,
         old='    elseif code == SSL_ERROR_ZERO_RETURN\n        return SSL_PL_OK',
         new='    elseif code == SSL_ERROR_ZERO_RETURN\n        return SSL_PL_ERROR'),
    dict(id='S13PKGACQ-8 a protocol error is no fatal alert', file='packages/ssl/ssl4pl.jl', targets=_S,
         old='    elseif code == SSL_ERROR_SSL\n        instance.fatal_alert = true',
         new='    elseif code == SSL_ERROR_SSL\n        instance.fatal_alert = false'),
    dict(id='S13PKGACQ-9 a failed read answers end of file', file='packages/ssl/ssl4pl_io.jl', targets=_S,
         old='return rbytes <= 0 ? 0 : rbytes\n        elseif status == SSL_PL_ERROR\n            return -1',
         new='return rbytes <= 0 ? 0 : rbytes\n        elseif status == SSL_PL_ERROR\n            return 0'),
]
