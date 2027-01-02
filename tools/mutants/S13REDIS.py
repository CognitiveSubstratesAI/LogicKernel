# ORIGINAL: S13REDIS's mutant list — no swipl-devel counterpart.
# tools/mutants/S13REDIS.py — the mutation battery of S13REDIS (packages/redis: redis4pl.c). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13redis_swipl.jl"]
TARGETS = T
R = "packages/redis/redis4pl.jl"

MUTANTS = [
    dict(id="REDIS-1 a status is not lowercased", file=R, targets=T,
         old="UInt8('A') <= s[i] <= UInt8('Z') && (s[i] += 0x20)", new="false"),
    dict(id="REDIS-2 the error code is not lowercased", file=R, targets=T,
         old="        s[q + 1] += UInt8('a') - UInt8('A')\n", new=''),
    dict(id="REDIS-3 a nil bulk is the empty string", file=R, targets=T,
         old='        rc = read_bulk(ld, in, cb)\n        if rc == -1\n            rc = Int(PL_unify_atom(ld, message, mk_sym(T, :nil)))\n',
         new='        rc = read_bulk(ld, in, cb)\n        if rc == -1\n            rc = Int(unify_bulk(ld, message, error_t, 0, cb, rt, ti))\n'),
    dict(id="REDIS-4 an array of length -1 is the empty list", file=R, targets=T,
         old='v == -1 && return PL_unify_atom(ld, array, mk_sym(T, :nil))', new=''),
    dict(id="REDIS-5 pairs from an array do not halve the length", file=R, targets=T,
         old='            v = div(v, 2)\n', new=''),
    dict(id="REDIS-6 the end of a stream is unexpected at the top of an array", file=R, targets=T,
         old='if push == 0 && expect_crlf(ld, in)', new='if false'),
    dict(id="REDIS-7 the T mark is not read back as a term", file=R, targets=T,
         old="        if data[2] == UInt8('T')\n", new="        if false\n"),
    dict(id="REDIS-8 auto numbers stay text", file=R, targets=T,
         old='if nt >= 0 && compatible_num(nt, ntype.kind)', new='if false'),
    dict(id="REDIS-9 a tagged integer has no range", file=R, targets=T,
         old='return i >= (lo::Int) && i <= (hi::Int)', new='return true'),
    dict(id="REDIS-10 bytes reads UTF-8", file=R, targets=T,
         old='            type.pltype = Int(PL_CODE_LIST)\n            type.encoding = Int(REP_ISO_LATIN_1)\n',
         new='            type.pltype = Int(PL_CODE_LIST)\n'),
    dict(id="REDIS-11 the command count misses the name", file=R, targets=T,
         old='Sfprintf(out, "*%zd\\r\\n", arity + 1)', new='Sfprintf(out, "*%zd\\r\\n", arity)'),
    dict(id="REDIS-12 a key is joined without the colon", file=R, targets=T,
         old="            add_byte_charbuf(cb, UInt8(':'))\n", new=''),
    dict(id="REDIS-13 the typed bulk length misses the mark", file=R, targets=T,
         old='len + 3, 0, Int(type), 0', new='len, 0, Int(type), 0'),
    dict(id="REDIS-14 resync does not check the line end", file=R, targets=T,
         old="                Sgetc(s) == Int('\\r') &&\n                Sgetc(s) == Int('\\n')\n",
         new="                true\n"),
    dict(id="REDIS-15 a syntax error names no stream position", file="src/pl-string.jl", targets=T,
         old='        if pos !== nothing\n            PL_unify_term(', new='        if false\n            PL_unify_term('),
    dict(id="REDIS-16 the type array does not grow past its seven entries", file=R, targets=T,
         old="while length(rt) < i\n", new="while length(rt) < i && length(rt) < 7\n"),
    dict(id="REDIS-17 a short verbatim string is read as empty", file=R, targets=T,
         old="length(cb) < 4 || cb[4] != UInt8(':')", new="false"),
]
