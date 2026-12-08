# ORIGINAL: LEFTROWS2's mutant list — no swipl-devel counterpart.
# tools/mutants/LEFTROWS2.py — the mutation battery of LEFTROWS2 (the pl-utf8.c and os/pl-string.c LEFT rows written on wip/lane-leftrows2):
# src/os/pl-utf8.jl `_PL__utf8_type`, `utf8_strlen1`, `utf8_skip`, `utf8_strncmp`; src/os/pl-string.jl `_c_strlen`, `_c_streq`, `store_string`,
# `strprefix`, `strpostfix`, `strcasecmp`, `strlwr`, `stripostfix`, `wstolower`, `int_mbscoll`, `mbscoll`, `mbscasecoll`.
# Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run).
# Format: tools/mutate_drive.py's (as tools/mutants/DICT.py, LEFTROWS6.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`,
# optional `equivalent`.
# NOT RUN YET (written edit-only, 2026-12-08, NOTHING compiled or run): the KILLs are read off the rows of test/core_text/test_os_string_utf8.jl
# (OS = the only file that reaches any of these functions: grepped 2026-12-08 over src/*.jl src/os/*.jl test/*.jl test/*/*.jl, the other hits of the
# names are comments, a different `strcasecmp`/`strprefix` mention in prose, or the manifest). Every `old` was counted EXACTLY once in its file at
# the wip/lane-leftrows2 tip by a python3 -I script (a text count, no Julia). RE-FIT any `old` that `tools/warm.sh fmt` rewraps.
# EXPECTED SURVIVORS (a gap of the test rows, not a kill; to be ruled on from the battery's verdict, the test file is the lane's and is not edited here):
#   * LR2-T4, LR2-T5 (`_PL__utf8_type` boundaries 255/256 and 127/128): the rows use U+00E9 and U+20AC only, no U+00FF/U+0100/U+007F/U+0080.
#   * LR2-N4 (`utf8_strncmp` without the NUL stop): after both strings end the buffer bytes read as 0 and equal: only a vector with different bytes
#     behind the NUL tells the two apart, and no row has one.
#   * LR2-C5 (`strcasecmp` final difference of s2 not lowered): no row has an uppercase letter at the differing position of the SECOND string.
#   * LR2-W2 (`wstolower` stops one character early): the last character of the `len` in the row is `x`, already lower case.
#   * LR2-M3 (the `-2` return of `int_mbscoll` changed to 2) and LR2-M4 (the `2` changed to -2): the invalid-multibyte returns depend on the locale's
#     encoding and are deliberately not pinned (the row's own comment).
#   * LR2-M5 (the second string is not folded under `icase`): the rows with an uppercase second argument also compare equal/ordered without folding.
#   * LR2-M6 (`mbscoll` folds case): every `mbscoll` row is lower case.
# NOT LISTED (each with its reason):
#   * remove_string: a one-line no-op (`= nothing`), nothing to mutate.
#   * store_string's `s === nothing` guard: `return s` would be the same value (nothing); the guard's body cannot differ.
#   * int_mbscoll's buffer sizes, `mbs` and the NUL terminator of `c1`/`c2`: a mutant reads outside the buffers (undefined, not a verdict).
#   * the loop `n -= 1` / `i += 1` increments of utf8_skip, utf8_strncmp, strprefix, and strcasecmp's NUL guard: dropping them is an endless loop, a timeout and not a kill.
#   * the survivors above are left WITHOUT `equivalent` (as LEFTROWS6.py): they are gaps of the rows, not mutants that cannot be told apart.
# TARGETS (audit D-0238): every mutant lists every test file that exercises its mutated code (grepped 2026-12-08): only OS runs these functions;
# test/test_type_discipline.jl (the three term types) is in every list as the neighbours'.
OS = "test/core_text/test_os_string_utf8.jl"
TT = "test/test_type_discipline.jl"
TARGETS = [OS, TT]
PU = "src/os/pl-utf8.jl"
PS = "src/os/pl-string.jl"
MUTANTS = [
    # ── pl-utf8.c _PL__utf8_type ──
    dict(id="LR2-T1 _PL__utf8_type: a character above 255 gives S_LATIN, not S_WIDE (KILL OS `a€` == S_WIDE, `é€` == S_WIDE)", file=PU, targets=TARGETS,
         old="        chr > 255 && return S_WIDE\n",
         new="        chr > 255 && return S_LATIN\n"),
    dict(id="LR2-T2 _PL__utf8_type: a latin character (128..255) does not raise the type from S_ASCII (KILL OS `aé` == S_LATIN, `xaé` from 2)", file=PU, targets=TARGETS,
         old="        chr > 127 && (type = S_LATIN)\n",
         new="        chr > 255 && (type = S_LATIN)\n"),
    dict(id="LR2-T3 _PL__utf8_type scans one byte past the `len` (`<=` for `<`): `aé€` with len 3 reads the euro sign (KILL OS `aé€` len 3 == S_LATIN)", file=PU, targets=TARGETS,
         old="    while i < e\n        i, chr = utf8_get_char(b, i)\n        chr > 255",
         new="    while i <= e\n        i, chr = utf8_get_char(b, i)\n        chr > 255"),
    dict(id="LR2-T4 _PL__utf8_type: U+00FF is wide (`>=` 255) (EXPECTED SURVIVOR: no row has U+00FF, the rows use U+00E9 and U+20AC)", file=PU, targets=TARGETS,
         old="        chr > 255 && return S_WIDE\n",
         new="        chr >= 255 && return S_WIDE\n"),
    dict(id="LR2-T5 _PL__utf8_type: U+007F (DEL) is latin (`>=` 127) (EXPECTED SURVIVOR: no row has a code 127 or 128)", file=PU, targets=TARGETS,
         old="        chr > 127 && (type = S_LATIN)\n",
         new="        chr >= 127 && (type = S_LATIN)\n"),
    dict(id="LR2-T6 _PL__utf8_type: the end is the length, not the index plus the length (`e = len`): from index 2 the loop stops at once (KILL OS `xaé` from 2 len 3 == S_LATIN)", file=PU, targets=TARGETS,
         old="    e = i + len\n    type = S_ASCII\n",
         new="    e = len\n    type = S_ASCII\n"),
    dict(id="LR2-T7 _PL__utf8_type starts at S_LATIN: a pure ASCII text reports latin (KILL OS `abc` == S_ASCII, the empty text)", file=PU, targets=TARGETS,
         old="    type = S_ASCII\n    while i < e\n",
         new="    type = S_LATIN\n    while i < e\n"),
    # ── pl-utf8.c utf8_strlen1 ──
    dict(id="LR2-L1 utf8_strlen1 does not stop at a NUL byte: it counts to the end of the vector (KILL OS `UInt8[0x61,0,0x62]` == 1, the `_z` rows)", file=PU, targets=TARGETS,
         old="    while _byte(b, i) != 0\n        i = utf8_skip_char(b, i)\n",
         new="    while i <= length(b)\n        i = utf8_skip_char(b, i)\n"),
    dict(id="LR2-L2 utf8_strlen1 steps a byte, not a character: `aé€😀` counts its bytes (KILL OS `aé€😀` == 4)", file=PU, targets=TARGETS,
         old="    while _byte(b, i) != 0\n        i = utf8_skip_char(b, i)\n        l += 1\n",
         new="    while _byte(b, i) != 0\n        i += 1\n        l += 1\n"),
    dict(id="LR2-L3 utf8_strlen1 starts its count at 1 (KILL OS `\"\"` == 0)", file=PU, targets=TARGETS,
         old="function utf8_strlen1(b::AbstractVector{UInt8}, i::Int)::Int\n    l = 0\n",
         new="function utf8_strlen1(b::AbstractVector{UInt8}, i::Int)::Int\n    l = 1\n"),
    # ── pl-utf8.c utf8_skip ──
    dict(id="LR2-K1 utf8_skip skips one character too few (`n > 1`) (KILL OS `utf8_skip(s,1,1) == 2`, the other counts)", file=PU, targets=TARGETS,
         old="function utf8_skip(b::AbstractVector{UInt8}, i::Int, n::Int)::Int\n    while n > 0\n",
         new="function utf8_skip(b::AbstractVector{UInt8}, i::Int, n::Int)::Int\n    while n > 1\n"),
    dict(id="LR2-K2 utf8_skip steps one byte per character (KILL OS `utf8_skip(s,1,2) == 4`, `(s,1,3) == 7`)", file=PU, targets=TARGETS,
         old="        n -= 1\n        i = utf8_skip_char(b, i)\n    end\n    return i\n",
         new="        n -= 1\n        i += 1\n    end\n    return i\n"),
    # ── pl-utf8.c utf8_strncmp ──
    dict(id="LR2-N1 utf8_strncmp compares one character fewer (`n > 1`) (KILL OS `abc` against `abd` with n = 3 == 'c' - 'd')", file=PU, targets=TARGETS,
         old="    while n > 0\n        n -= 1\n        i1, chr1 = utf8_get_char(b1, i1)\n",
         new="    while n > 1\n        n -= 1\n        i1, chr1 = utf8_get_char(b1, i1)\n"),
    dict(id="LR2-N2 utf8_strncmp returns the difference with the wrong sign (KILL OS `'c' - 'd'`, `-Int('c')`, `0xe9 - 0x20ac`)", file=PU, targets=TARGETS,
         old="        (chr1 - chr2) != 0 && return chr1 - chr2\n",
         new="        (chr1 - chr2) != 0 && return chr2 - chr1\n"),
    dict(id="LR2-N3 utf8_strncmp returns 1 at a common end instead of 0 (KILL OS `abc` against `abc` with n = 10 == 0)", file=PU, targets=TARGETS,
         old="        chr1 == 0 && return 0\n",
         new="        chr1 == 0 && return 1\n"),
    dict(id="LR2-N4 utf8_strncmp does not stop at a common NUL: it goes on to n (EXPECTED SURVIVOR: past both ends the bytes read 0 and compare equal; no row has differing bytes behind the NUL)", file=PU, targets=TARGETS,
         old="        chr1 == 0 && return 0\n",
         new="        false && return 0\n"),
    dict(id="LR2-N5 utf8_strncmp compares code points by their first BYTE: a latin and a wide character compare as bytes (KILL OS `aé` against `a€` == 0xe9 - 0x20ac)", file=PU, targets=TARGETS,
         old="        i2, chr2 = utf8_get_char(b2, i2)\n        (chr1 - chr2)",
         new="        i2, chr2 = utf8_get_char(b2, i2)\n        chr2 = chr2 & 0xff\n        (chr1 - chr2)"),
    # ── pl-string.c helpers _c_strlen, _c_streq ──
    dict(id="LR2-H1 _c_strlen stops one byte short of the vector's end (`<` for `<=`): a vector without NUL loses its last byte (KILL OS `_c_strlen(_b(\"abc\")) == 3`)", file=PS, targets=TARGETS,
         old="    while i + n <= length(b) && b[i + n] != 0\n",
         new="    while i + n < length(b) && b[i + n] != 0\n"),
    dict(id="LR2-H2 _c_strlen does not stop at a NUL byte (KILL OS `UInt8[0x61,0,0x62]` == 1)", file=PS, targets=TARGETS,
         old="    while i + n <= length(b) && b[i + n] != 0\n",
         new="    while i + n <= length(b)\n"),
    dict(id="LR2-H3 _c_strlen's default start is index 2 (KILL OS `_c_strlen(_z(\"abc\")) == 3`)", file=PS, targets=TARGETS,
         old="function _c_strlen(b::AbstractVector{UInt8}, i::Int=1)::Int\n",
         new="function _c_strlen(b::AbstractVector{UInt8}, i::Int=2)::Int\n"),
    dict(id="LR2-H4 _c_streq calls two strings equal at once when the first ends (`return false`): equal strings come out unequal (KILL OS `_c_streq(_z(\"abc\"),1,_b(\"abc\"),1)`)", file=PS, targets=TARGETS,
         old="        c1 == 0 && return true\n",
         new="        c1 == 0 && return false\n"),
    dict(id="LR2-H5 _c_streq does not advance the second index (KILL OS `abc` against `abc`, `xabc` from 2)", file=PS, targets=TARGETS,
         old="        i1 += 1\n        i2 += 1\n",
         new="        i1 += 1\n"),
    dict(id="LR2-H6 _c_streq calls strings with a differing byte equal (`&&` for `||`): `abc` against `abd` equal (KILL OS `!_c_streq(abc, abd)`)", file=PS, targets=TARGETS,
         old="        c1 == _byte(b2, i2) || return false\n",
         new="        c1 == _byte(b2, i2) && return false\n"),
    # ── pl-string.c store_string ──
    dict(id="LR2-S1 store_string copies up to the vector's length, not the NUL: the bytes behind a NUL come along (KILL OS `UInt8[0x61,0,0x62]` copies to `UInt8[0x61,0x00]`)", file=PS, targets=TARGETS,
         old="    n = _c_strlen(s)\n    copy = Vector{UInt8}(undef, n + 1)\n",
         new="    n = length(s)\n    copy = Vector{UInt8}(undef, n + 1)\n"),
    dict(id="LR2-S2 store_string's terminator is 1 (KILL OS `store_string(_b(\"ab\")) == _z(\"ab\")`, `c == s`)", file=PS, targets=TARGETS,
         old="    copy[n + 1] = 0x00\n",
         new="    copy[n + 1] = 0x01\n"),
    dict(id="LR2-S3 store_string returns the original, not a copy (KILL OS `c !== s`, the independence of the copy after `s[1] = 0x58`)", file=PS, targets=TARGETS,
         old="    copyto!(copy, 1, s, 1, n)\n    copy[n + 1] = 0x00\n    return copy\n",
         new="    copyto!(copy, 1, s, 1, n)\n    copy[n + 1] = 0x00\n    return s\n"),
    # ── pl-string.c strprefix ──
    dict(id="LR2-P1 strprefix compares the bytes for inequality (`!=`): the loop never walks a matching prefix (KILL OS `strprefix(foobar, foo)`)", file=PS, targets=TARGETS,
         old="    while _byte(prefix, j) != 0 && _byte(string, i) == _byte(prefix, j)\n",
         new="    while _byte(prefix, j) != 0 && _byte(string, i) != _byte(prefix, j)\n"),
    dict(id="LR2-P2 strprefix answers that the prefix is NOT consumed (`!= 0`) (KILL OS `strprefix(foobar, foo)`, the empty prefix)", file=PS, targets=TARGETS,
         old="    return _byte(prefix, j) == 0\nend\n\n# PORT: pl-string.c strpostfix",
         new="    return _byte(prefix, j) != 0\nend\n\n# PORT: pl-string.c strpostfix"),
    dict(id="LR2-P3 strprefix starts the string's scan at index 2 (KILL OS `strprefix(foobar, foo)`)", file=PS, targets=TARGETS,
         old="function strprefix(string::AbstractVector{UInt8}, prefix::AbstractVector{UInt8})::Bool\n    i = 1\n",
         new="function strprefix(string::AbstractVector{UInt8}, prefix::AbstractVector{UInt8})::Bool\n    i = 2\n"),
    # ── pl-string.c strpostfix ──
    dict(id="LR2-X1 strpostfix: equal strings have no postfix (`offset <= 0`) (KILL OS `strpostfix(bar, bar)`)", file=PS, targets=TARGETS,
         old="    offset < 0 && return false\n    return _c_streq(string, offset + 1, postfix, 1)\n",
         new="    offset <= 0 && return false\n    return _c_streq(string, offset + 1, postfix, 1)\n"),
    dict(id="LR2-X2 strpostfix has no guard for a longer postfix: a negative index is read (KILL OS `!strpostfix(bar, foobar)`: false answer or a BoundsError)", file=PS, targets=TARGETS,
         old="    offset < 0 && return false\n    return _c_streq(string, offset + 1, postfix, 1)\n",
         new="    false && return false\n    return _c_streq(string, offset + 1, postfix, 1)\n"),
    dict(id="LR2-X3 strpostfix compares from the offset one byte too far left (KILL OS `strpostfix(foobar, bar)`)", file=PS, targets=TARGETS,
         old="    return _c_streq(string, offset + 1, postfix, 1)\n",
         new="    return _c_streq(string, offset, postfix, 1)\n"),
    dict(id="LR2-X4 strpostfix takes the length of the string minus the length of the string: offset 0 (KILL OS `strpostfix(foobar, bar)`: compared from index 1 it is false)", file=PS, targets=TARGETS,
         old="    offset = _c_strlen(string) - _c_strlen(postfix)\n",
         new="    offset = _c_strlen(string) - _c_strlen(string)\n"),
    # ── pl-string.c strcasecmp ──
    dict(id="LR2-C1 strcasecmp: the loop compares the first string's bytes raw (KILL OS `ABC` against `abd` == 'c' - 'd': the loop stops at once and the final lowered difference is 0)", file=PS, targets=TARGETS,
         old="    while _byte(s1, i) != 0 && makeLower(_byte(s1, i)) == makeLower(_byte(s2, i))\n",
         new="    while _byte(s1, i) != 0 && _byte(s1, i) == makeLower(_byte(s2, i))\n"),
    dict(id="LR2-C3 strcasecmp: the final difference has the wrong sign (KILL OS `'c' - 'd'`, `-Int('c')`)", file=PS, targets=TARGETS,
         old="    return makeLower(_byte(s1, i)) - makeLower(_byte(s2, i))\n",
         new="    return makeLower(_byte(s2, i)) - makeLower(_byte(s1, i))\n"),
    dict(id="LR2-C4 strcasecmp: the final difference does not lower the first string's byte (KILL OS `ABC` against `abd` == 'c' - 'd': 'C' - 'd' differs)", file=PS, targets=TARGETS,
         old="    return makeLower(_byte(s1, i)) - makeLower(_byte(s2, i))\n",
         new="    return _byte(s1, i) - makeLower(_byte(s2, i))\n"),
    dict(id="LR2-C5 strcasecmp: the final difference does not lower the second string's byte (EXPECTED SURVIVOR: no row has an uppercase letter at the differing position of the second string)", file=PS, targets=TARGETS,
         old="    return makeLower(_byte(s1, i)) - makeLower(_byte(s2, i))\n",
         new="    return makeLower(_byte(s1, i)) - _byte(s2, i)\n"),
    dict(id="LR2-C6 strcasecmp starts at index 2 (EXPECTED SURVIVOR: no row differs at the first byte, all start with the same letter)", file=PS, targets=TARGETS,
         old="function strcasecmp(s1::AbstractVector{UInt8}, s2::AbstractVector{UInt8})::Int\n    i = 1\n",
         new="function strcasecmp(s1::AbstractVector{UInt8}, s2::AbstractVector{UInt8})::Int\n    i = 2\n"),
    # ── pl-string.c strlwr ──
    dict(id="LR2-W1 strlwr does not stop at a NUL byte (KILL OS `UInt8[0x41,0,0x42]` stays `UInt8[0x61,0,0x42]`)", file=PS, targets=TARGETS,
         old="    while q <= length(s) && s[q] != 0\n",
         new="    while q <= length(s)\n"),
    dict(id="LR2-W2 strlwr writes the byte unchanged (KILL OS `Hello, WORLD 42` -> `hello, world 42`)", file=PS, targets=TARGETS,
         old="        s[q] = makeLower(Int(s[q])) % UInt8\n",
         new="        s[q] = Int(s[q]) % UInt8\n"),
    dict(id="LR2-W3 strlwr starts at the second byte (KILL OS `Hello` keeps its `H`)", file=PS, targets=TARGETS,
         old="function strlwr(s::Vector{UInt8})::Vector{UInt8}\n    q = 1\n",
         new="function strlwr(s::Vector{UInt8})::Vector{UInt8}\n    q = 2\n"),
    # ── pl-string.c stripostfix ──
    dict(id="LR2-Y1 stripostfix: a string as long as the postfix has none (`>` for `>=`) (KILL OS `stripostfix(pl, pl)`)", file=PS, targets=TARGETS,
         old="    ls >= le && return strcasecmp(",
         new="    ls > le && return strcasecmp("),
    dict(id="LR2-Y2 stripostfix compares from one byte too far left (`ls - le`, not `ls - le + 1`) (KILL OS `File.PL` against `.pl`)", file=PS, targets=TARGETS,
         old="view(s, (ls - le + 1):length(s))",
         new="view(s, (ls - le):length(s))"),
    dict(id="LR2-Y3 stripostfix answers true for a differing postfix (`!= 0`) (KILL OS `!stripostfix(file.pr, .pl)`)", file=PS, targets=TARGETS,
         old="length(s)), e) == 0\n    return false\n",
         new="length(s)), e) != 0\n    return false\n"),
    dict(id="LR2-Y4 stripostfix answers true for a postfix longer than the string (KILL OS `!stripostfix(pl, .pl)`)", file=PS, targets=TARGETS,
         old="e) == 0\n    return false\nend\n",
         new="e) == 0\n    return true\nend\n"),
    # ── pl-string.c wstolower ──
    dict(id="LR2-V1 wstolower goes one character past `len` (KILL OS the fifth character `Q` stays upper case after `wstolower(w, 4)`)", file=PS, targets=TARGETS,
         old="    for i in 1:len\n        w[i] = Cwchar_t(_pl_tolower(Int(w[i])))\n",
         new="    for i in 1:(len + 1)\n        w[i] = Cwchar_t(_pl_tolower(Int(w[i])))\n"),
    dict(id="LR2-V2 wstolower stops one character early (EXPECTED SURVIVOR: the row's fourth character `x` is already lower case)", file=PS, targets=TARGETS,
         old="    for i in 1:len\n        w[i] = Cwchar_t(_pl_tolower(Int(w[i])))\n",
         new="    for i in 1:(len - 1)\n        w[i] = Cwchar_t(_pl_tolower(Int(w[i])))\n"),
    dict(id="LR2-V3 wstolower leaves the characters unchanged (KILL OS `A Z É` -> `a z é`)", file=PS, targets=TARGETS,
         old="        w[i] = Cwchar_t(_pl_tolower(Int(w[i])))\n",
         new="        w[i] = Cwchar_t(Int(w[i]))\n"),
    # ── pl-string.c int_mbscoll, mbscoll, mbscasecoll ──
    dict(id="LR2-M1 int_mbscoll compares in the other order (KILL OS `mbscoll(abc, abd) < 0`)", file=PS, targets=TARGETS,
         old="    return Int(ccall(:wcscoll, Cint, (Ptr{Cwchar_t}, Ptr{Cwchar_t}), w1, w2))\n",
         new="    return Int(ccall(:wcscoll, Cint, (Ptr{Cwchar_t}, Ptr{Cwchar_t}), w2, w1))\n"),
    dict(id="LR2-M2 int_mbscoll folds case when it must not (`!icase`) (KILL OS `mbscasecoll(ABC, abc) == 0`: ABC and abc are then not folded)", file=PS, targets=TARGETS,
         old="    if icase\n        wstolower(w1, l1)\n",
         new="    if !icase\n        wstolower(w1, l1)\n"),
    dict(id="LR2-M3 int_mbscoll: an invalid first string answers 2 instead of -2 (EXPECTED SURVIVOR: the invalid-multibyte returns are locale-dependent and not pinned)", file=PS, targets=TARGETS,
         old="        n1 == typemax(Csize_t) && return -2\n",
         new="        n1 == typemax(Csize_t) && return 2\n"),
    dict(id="LR2-M4 int_mbscoll: an invalid second string answers -2 instead of 2 (EXPECTED SURVIVOR: as LR2-M3)", file=PS, targets=TARGETS,
         old="        n2 == typemax(Csize_t) && return 2\n",
         new="        n2 == typemax(Csize_t) && return -2\n"),
    dict(id="LR2-M5 int_mbscoll does not fold the second string (EXPECTED SURVIVOR: every row with an upper-case second argument orders the same unfolded in the C and the en_US collation)", file=PS, targets=TARGETS,
         old="        wstolower(w2, l2)\n",
         new="        nothing\n"),
    dict(id="LR2-M6 mbscoll folds case (`true`) (EXPECTED SURVIVOR: every mbscoll row is lower case)", file=PS, targets=TARGETS,
         old="mbscoll(s1::AbstractVector{UInt8}, s2::AbstractVector{UInt8})::Int = int_mbscoll(s1, s2, false)\n",
         new="mbscoll(s1::AbstractVector{UInt8}, s2::AbstractVector{UInt8})::Int = int_mbscoll(s1, s2, true)\n"),
    dict(id="LR2-M7 mbscasecoll does not fold case (`false`) (KILL OS `mbscasecoll(ABC, abc) == 0`)", file=PS, targets=TARGETS,
         old="mbscasecoll(s1::AbstractVector{UInt8}, s2::AbstractVector{UInt8})::Int = int_mbscoll(s1, s2, true)\n",
         new="mbscasecoll(s1::AbstractVector{UInt8}, s2::AbstractVector{UInt8})::Int = int_mbscoll(s1, s2, false)\n"),
    dict(id="LR2-M8 int_mbscoll does not fold the first string (KILL OS `mbscasecoll(ABC, abc) == 0`)", file=PS, targets=TARGETS,
         old="        wstolower(w1, l1)\n",
         new="        nothing\n"),
]
