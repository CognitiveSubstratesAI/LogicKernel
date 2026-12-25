# ORIGINAL: S13CSTRI's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CSTRI.py — the mutation battery of S13CSTRI (library(streaminfo): packages/clib/streaminfo.c and uuid.c,
# their static-extension entries, uuid.pl). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13cstri_swipl.jl"]
UT = ["test/library/test_s13cuuid_swipl.jl"]
TARGETS = T + UT
U = "packages/clib/uuid.jl"
P = "packages/clib/uuid.pl"
S = "packages/clib/streaminfo.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="SI-L1 library(streaminfo) is no static extension", file=L, targets=T,
         old='("streaminfo", install_streaminfo)', new='("no_streaminfo", install_streaminfo)'),
    dict(id="SI-B1 white space is escaped", file=S, targets=T,
         old=" ||\n        ccall(:isspace, Cint, (Cint,), value) != 0\n", new="\n"),
    dict(id="SI-B2 the escape has one backslash", file=S, targets=T,
         old='"\\\\\\\\u%04x"', new='"\\\\u%04x"'),
    dict(id="SI-P1 a run of ten 0-bytes prints its count", file=S, targets=T,
         old='if zeros > 10\n', new='if zeros >= 10\n'),
    dict(id="SI-P2 the byte after a run of 0-bytes is printed", file=S, targets=T,
         old='            i += zeros\n', new='            i += zeros - 1\n'),
    dict(id="SI-P3 no newline is added to an unterminated buffer", file=S, targets=T,
         old='        Sfprintf(out, "\\n")\n', new='        nothing\n'),
    dict(id="SI-A1 the first argument's error names position only", file=S, targets=T,
         old='1, to, "stream"; pred="stream_info"', new='1, to, "atom"; pred="stream_info"'),
    dict(id="SI-A2 the second argument's error names another type", file=S, targets=T,
         old='2, stream, "stream"; pred="stream_info"', new='2, stream, "atom"; pred="stream_info"'),
    dict(id="SI-I1 processed input is not dumped", file=S, targets=T,
         old='                        print_buffer(out, s, s.buffer, s.bufp - s.buffer)\n                    end\n\n                    if s.bufp < s.limitp\n                        Sfprintf(out, "Unprocessed',
         new='                    end\n\n                    if s.bufp < s.limitp\n                        Sfprintf(out, "Unprocessed'),
    dict(id="SI-I2 unprocessed input starts at the buffer's start", file=S, targets=T,
         old='                        Sfprintf(out, "Unprocessed input:\\n")\n                        print_buffer(out, s, s.bufp,',
         new='                        Sfprintf(out, "Unprocessed input:\\n")\n                        print_buffer(out, s, s.buffer,'),
    dict(id="SI-O1 an output stream is not dumped", file=S, targets=T,
         old='elseif (s.flags & SIO_OUTPUT) != 0\n', new='elseif (s.flags & SIO_OUTPUT) == 0\n'),
    dict(id="UU-L1 library(uuid) is no static extension", file=L, targets=UT,
         old='("uuid", install_uuid)', new='("no_uuid", install_uuid)'),
    dict(id="UU-V1 version 3 makes a version 5 uuid", file=U, targets=UT,
         old="elseif v == 3\n            mode = UUID_MAKE_V3", new="elseif v == 3\n            mode = UUID_MAKE_V5"),
    dict(id="UU-V2 a namespace leaves version 1", file=U, targets=UT,
         old="            mode = UUID_MAKE_V3\n        end\n    end\n\n    uuid = C_NULL", new="        end\n    end\n\n    uuid = C_NULL"),
    dict(id="UU-V3 an unknown version has another domain", file=U, targets=UT,
         old='"uuid_version"', new='"uuid_versions"'),
    dict(id="UU-F1 an unknown format has another domain", file=U, targets=UT,
         old='"uuid_format"', new='"uuid_formats"'),
    dict(id="UU-N1 url uses the DNS namespace", file=U, targets=UT,
         old='ns = "ns:URL"', new='ns = "ns:DNS"'),
    dict(id="UU-N2 oid uses the DNS namespace", file=U, targets=UT,
         old='ns = "ns:OID"', new='ns = "ns:DNS"'),
    dict(id="UU-N3 x500 uses the DNS namespace", file=U, targets=UT,
         old='ns = "ns:X500"', new='ns = "ns:DNS"'),
    dict(id="UU-C1 a missing namespace has another type", file=U, targets=UT,
         old='"uuid_context"', new='"uuid_contexts"'),
    dict(id="UU-I1 format(integer) exports the text form", file=U, targets=UT,
         old="_uuid_export(uuid, UUID_FMT_SIV, UUID_LEN_SIV)", new="_uuid_export(uuid, UUID_FMT_STR, UUID_LEN_STR)"),
    dict(id="UU-P1 is_uuid accepts a letter that is no hex digit", file=P, targets=UT,
         old="code_type(Code, xdigit(_)).", new="code_type(Code, alnum)."),
    dict(id="UU-P2 a version 2 uuid has no time", file=P, targets=UT,
         old="has_time('2').\n", new=""),
]
