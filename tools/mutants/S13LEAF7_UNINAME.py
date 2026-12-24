# ORIGINAL: S13LEAF7 — packages/utf8proc/uniname.jl against its white-box test. NOT RUN.
T = ["test/library/test_s13leaf7_uniname.jl"]
TARGETS = T
F = 'packages/utf8proc/uniname.jl'

MUTANTS = [
    dict(id='UNI-buf0', file=F, targets=T,
         old='    buflen == 0 && return 0\n', new='    buflen == 0 && return 1\n'),
    dict(id='UNI-room', file=F, targets=T,
         old='        n < buflen || return 0\n', new='        n <= buflen || return 0\n'),
    dict(id='UNI-jamo', file=F, targets=T,
         old='            t = s % HANGUL_TCOUNT\n', new='            t = 0\n'),
    dict(id='UNI-nul', file=F, targets=T,
         old='    nul === nothing || (name = name[1:(nul - 1)])\n', new=''),
    dict(id='UNI-canon', file=F, targets=T,
         old='                    codeunits(text) == name && return UInt32(v)\n',
         new='                    return UInt32(v)\n'),
    dict(id='UNI-iterinit', file=F, targets=T,
         old='    it.phase = 0\n', new='    it.phase = 1\n'),
    dict(id='UNI-word', file=F, targets=T,
         old='(next - 2) ', new='(next - 3) '),
    dict(id='UNI-u32', file=F, targets=T,
         old='(UInt32(b[at + 1]) << 8)', new='(UInt32(b[at + 1]) << 7)'),
]
