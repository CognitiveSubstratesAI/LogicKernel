# ORIGINAL: S13LEAF5's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13LEAF5.py - the rule for never-written tables (tools/lint_globals.jl) and the NULL buffer of the stemmers' run time.
# The leaf files of S13LEAF5 (sgml utf8 and util, crypt_blowfish, murmur, hash) have their rows here too; the crypto4pl
# bcrypt path (test_s13ssl4_swipl.jl) is not on this branch, so test_s13leaf5_blowfish.jl is crypt_blowfish.jl's one target.
# Format: tools/mutate_drive.py's. Nothing was compiled or run: the verdicts are the battery's.
T = ["test/test_lint_globals.jl"]
G = ["test/library/test_s13leaf5_sgml.jl"]
W = ["test/library/test_s13leaf5_semweb.jl"]
B = ["test/library/test_s13leaf5_blowfish.jl"]
TARGETS = T + G + W + B
L = "tools/lint_globals.jl"
U = "packages/sgml/utf8.jl"
C = "packages/sgml/util.jl"
F = "packages/ssl/crypt_blowfish.jl"
M = "packages/semweb/murmur.jl"
H = "packages/semweb/hash.jl"


def m(i, file, old, new, targets=T):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("LG1", L, "            delete!(tables, String(m[1]))\n", "            nothing\n"),
    m("LG2", L, "isconst(m, n) && v isa Vector && String(n) in tables && continue\n",
      "isconst(m, n) && v isa Vector && continue\n"),
    m("LG3", L, "isconst(m, n) && v isa Vector && String(n) in tables && continue\n",
      "isconst(m, n) && String(n) in tables && continue\n"),
    m("LG4", L, '''    r"([A-Za-z_]\\w*)[ \\t]*\\.(?:[-+*/|&^÷%⊻])?=(?!=)",\n''', ""),
    m("LG5", L, '''    r"[A-Za-z_]\\w*!\\(\\s*([A-Za-z_]\\w*)(?=\\s*[,)])"\n''', '''    r"push!\\(\\s*(t_none)"\n'''),
    m("SU1", U, "return (i + 1, Int(_sgml_byte(b, i) % Int8))", "return (i + 1, Int(_sgml_byte(b, i)))", G),
    m("SU2", U, "i + 4,\n            ((c & 0x1) << 30)", "i + 6,\n            ((c & 0x1) << 30)", G),
    m("SU3", C, "        i += 1\n    end\n    value ⊻= value >> 16\n    return Int(value % (tsize % UInt32))\nend\n\n# PORT: util.c istrcasehash",
      "        i += 1\n    end\n    return Int(value % (tsize % UInt32))\nend\n\n# PORT: util.c istrcasehash", G),
    m("SU4", C, "    sgml_at(s, 1) == 0 && return nothing\n", "", G),
    m("SU5", C, "    last_is_lf = normalise_rsre && len > 0", "    last_is_lf = len > 0", G),
    m("SU6", C, "    needed = 1\n", "    needed = 0\n", G),
    m("SU7", C, "    left = Int(filesize(RawFD(fd)))", "    left = max(Int(filesize(RawFD(fd))) - 1, 0)", G),
    m("SB1", F, "count < min || BF_decode", "BF_decode", B),
    m("SB2", F, "reinterpret(UInt8, binary)), 23)", "reinterpret(UInt8, binary)), 24)", B),
    m("SB3", F, "    count == 0 && (count = 5)\n", "    count == 0 && (count = 6)\n", B),
    m("SB4", F, "    if length(input) < 16 ||\n", "    if length(input) < 15 ||\n", B),
    m("SB5", F, "(count < 4 || count > 31)", "(count < 4 || count > 32)", B),
    m("SB6", F, "        (output[2] = UInt8('1'))\n", "        (output[2] = UInt8('0'))\n", B),
    m("SB7", F, "    size < 3 && return nothing\n", "    size < 2 && return nothing\n", B),
    m("SM1", M, "const SUBJ_MURMUR_SEED = 0x2161d395", "const SUBJ_MURMUR_SEED = 0x2161d396", W),
    m("SH1", H, "        node.value == value && return false              # already in hash\n", "", W),
    m("SH2", H, "            func(node, closure) || return false\n", "            func(node, closure)\n", W),
]
