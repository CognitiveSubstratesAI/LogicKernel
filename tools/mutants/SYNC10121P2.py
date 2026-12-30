# ORIGINAL: S13SYNCQ's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/SYNC10121P2.py - the packages' C of upstream 10.1.21, second list (the first is S13SYNCP.py): jpl, swipy, json, cpp, pcre, semweb, clib.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (exactly once in its file), `new`, `targets`. NOT RUN: written with
# the code, the verdicts are the battery's.
# TARGETS (audit D-0238): every test file that exercises the mutated code.
# Split in three (the baseline of the one list was cut at 100 minutes): SYNC10121P.py, SYNC10121P2.py (semweb, http),
# SYNC10121P3.py (clib, with test_s13plt_clib.jl). This part holds the groups RDF MAP RDFL HTTP.
JPL = [
    "test/foreign/test_jpl_refs.jl",
    "test/foreign/test_jpl_convert.jl",
    "test/foreign/test_s13jpl10_wb.jl",
    "test/foreign/test_s13atref3_jpl.jl",
]
JANUS = [
    "test/library/test_s13swipyx_swipy.jl",
    "test/library/test_s13janus11_wb.jl",
    "test/library/test_s13plt_janus.jl",
    "test/library/test_s13plt_xsb_janus.jl",
]
JSON = ["test/library/test_json_native_swipl.jl", "test/library/test_s13json_swipl.jl", "test/library/test_s13plt_json.jl"]
FFI = ["test/library/test_s13cppx_ffi.jl"]
PCRE = [
    "test/library/test_pcre_offsets.jl",
    "test/library/test_pcre_match.jl",
    "test/library/test_pcre_fold.jl",
    "test/library/test_s13plt_pcre.jl",
]
RDF = ["test/library/test_s13rdf1_swipl.jl", "test/library/test_s13ttl_swipl.jl", "test/library/test_s13plt_semweb.jl"]
MAP = ["test/library/test_s13atref1_wb.jl", "test/library/test_s13plt_semweb.jl"]
CLIB = [
    "test/library/test_s13cpstr_swipl.jl",
    "test/library/test_s13cunix_swipl.jl",
    "test/library/test_s13plt_clib.jl",
]
SGML = [
    "test/library/test_s13divsgml_swipl.jl",
    "test/library/test_s13sgml_swipl.jl",
    "test/library/test_s13sg3_swipl.jl",
    "test/library/test_s13plt_sgml.jl",
]
SG = "packages/sgml/"
HTTP = [
    "test/library/test_s13divhttp_swipl.jl",
    "test/library/test_s13h1_swipl.jl",
    "test/library/test_s13h2_swipl.jl",
    "test/library/test_s13h3_swipl.jl",
    "test/library/test_s13divhttp_wb.jl",
    "test/library/test_s13plt_http.jl",
]
SSLC = [
    "test/library/test_s13ssl1_swipl.jl",
    "test/library/test_s13ssl4_swipl.jl",
    "test/library/test_s13ssl5_swipl.jl",
    "test/library/test_s13divssl_wb.jl",
    "test/library/test_s13atref2_wb.jl",
]
RDFL = [
    "test/library/test_s13rdf28_wb.jl",
    "test/library/test_s13rdf32_swipl.jl",
    "test/library/test_s13rdf34_wb.jl",
]
SSLP = [
    "test/library/test_s13ssl12_wb.jl",
    "test/library/test_s13sslt_wb.jl",
    "test/library/test_s13ssl9_wb.jl",
    "test/library/test_s13ssl11_wb.jl",
    "test/library/test_s13divssl_wb.jl",
    "test/library/test_s13atref2_wb.jl",
]
CGI = ["test/library/test_s13ccgi_swipl.jl"]
CRY = ["test/library/test_s13ccry_swipl.jl"]
MEMF = ["test/library/test_s13cmemf_swipl.jl", "test/core_lang/test_s13b1d_wb.jl"]
SHA = ["test/library/test_s13csha_swipl.jl"]
SOCK = [
    "test/library/test_s13csock2_swipl.jl",
    "test/library/test_s13sockgc_wb.jl",
    "test/core_lang/test_s13b1e_wb.jl",
    "test/library/test_s13clibc3_tipc_stream.jl",
    "test/library/test_s13plt_clib.jl",
]
TIME = ["test/library/test_s13ctime_swipl.jl"]
UID = ["test/library/test_s13cuid_swipl.jl"]
URI = ["test/library/test_s13curi_swipl.jl", "test/library/test_s13plt_clib.jl"]
PROC = ["test/library/test_s13cproc_swipl.jl", "test/library/test_s13cunix_swipl.jl", "test/library/test_s13plt_clib.jl"]
TARGETS = RDF + MAP + RDFL + HTTP
JR = "packages/jpl/jpl_refs.jl"
JF = "packages/jpl/jpl_fli.jl"
JA = "packages/swipy/janus.jl"
JU = "packages/swipy/janus_unify.jl"
JP = "packages/swipy/janus_from_prolog.jl"
JS = "packages/json/json.jl"
CF = "packages/cpp/test_ffi.jl"
SW = "packages/semweb/"
CL = "packages/clib/"
HT = "packages/http/"
CRYPTO = "packages/ssl/crypto4pl.jl"

MUTANTS = [
    dict(id="SYNCQ-R1 ntriples takes any code", file=SW + "ntriples.jl", targets=RDF,
         old="    c > 0x10ffff && return Int(nt_syntax_error", new="    false && return Int(nt_syntax_error"),
    dict(id="SYNCQ-R2 turtle takes any code", file=SW + "turtle.jl", targets=RDF,
         old="    c > 0x10ffff && return ttl_syntax_error", new="    false && return ttl_syntax_error"),
    dict(id="SYNCQ-R3 an atom datum is the next atom", file=SW + "atom_map.jl", targets=MAP,
         old="MK_ATOM(d >> 1)", new="MK_ATOM((d >> 1) + 1)"),
    dict(id="SYNCR-H1 a trailer replaces the last one", file=HT + "http_chunked.jl", targets=HTTP,
         old="        tail.next = tr\n        md.trailer_tail = tr\n", new="        tail.next = tr\n"),
    dict(id="SYNCR-H2 any number of trailers", file=HT + "http_chunked.jl", targets=HTTP,
         old="if (trailers += 1) > MAXTRAILERS", new="if false"),
    dict(id="SYNCR-H3 the longest header is one byte shorter", file=HT + "http_chunked.jl", targets=HTTP,
         old="c == 0 || len + 1 >= length(buf)", new="c == 0 || len + 2 >= length(buf)"),
    dict(id="SYNCR-H4 a newline is part of the header", file=HT + "http_chunked.jl", targets=HTTP,
         old="if c == Int('\\n') || c == 0 ||", new="if c == 0 ||"),
    dict(id="SYNCR-H5 the end of the file ends a range", file=HT + "stream_range.jl", targets=HTTP,
         old="    if rd > 0\n", new="    if rd >= 0\n"),
    dict(id="SYNCR-H6 a refused range calls the hook", file=HT + "stream_range.jl", targets=HTTP,
         old="        ctx.onclose = nothing\n    end\n    Sclose(s2, ld)", new="    end\n    Sclose(s2, ld)"),
    dict(id="SYNCR-H7 a refused CGI stream calls the hook", file=HT + "cgi_stream.jl", targets=HTTP,
         old="    ctx.state = CGI_DISCARDED                   # close without", new="    # close without"),
    dict(id="SYNCR-H8 the chunks are not counted", file=HT + "cgi_stream.jl", targets=HTTP,
         old="    rc > 0 && (ctx.chunked_written += rc)\n", new=""),
    dict(id="SYNCR-H9 a refused multipart stream closes its parent", file=HT + "multipart.jl", targets=HTTP,
         old="    ctx.close_parent = false                    # restores", new="    # restores"),
    dict(id="SYNCR-H10 a boundary of any length", file=HT + "multipart.jl", targets=HTTP,
         old="boundary_len == 0 || boundary_len > 200", new="boundary_len == 0"),
    dict(id="SYNCR-H11 a boundary of 200 bytes is refused", file=HT + "multipart.jl", targets=HTTP,
         old="boundary_len > 200", new="boundary_len >= 200"),
    dict(id="SYNCR-H12 the carriage return stays in the line", file=HT + "http_stream.jl", targets=HTTP,
         old="buf[end] == Int('\\r') && pop!(buf)", new="buf[end] == Int('\\r')"),
    dict(id="SYNCR-H13 a line one character too long", file=HT + "http_stream.jl", targets=HTTP,
         old="    length(buf) % UInt64 > maxlen && return", new="    false && return"),
    dict(id="SYNCR-H14 a last line without a newline is the end of the file", file=HT + "http_stream.jl", targets=HTTP,
         old="            isempty(buf) && return PL_unify_atom(", new="            return PL_unify_atom("),
    dict(id="SYNCR-W1 a reserved opcode is read", file=HT + "websocket.jl", targets=HTTP,
         old="opcode > WS_OP_BINARY && opcode < WS_OP_CLOSE", new="false"),
    dict(id="SYNCR-W2 a control frame of any length", file=HT + "websocket.jl", targets=HTTP,
         old="(!fin || payload_len > 125)", new="!fin"),
    dict(id="SYNCR-W3 a control frame in parts", file=HT + "websocket.jl", targets=HTTP,
         old="(!fin || payload_len > 125)", new="payload_len > 125"),
    dict(id="SYNCR-W4 only a frame counts for the size of a message", file=HT + "websocket.jl", targets=HTTP,
         old="ctx.message_len += payload_len", new="ctx.message_len = payload_len"),
    dict(id="SYNCR-W5 the payload of a ping is not skipped", file=HT + "websocket.jl", targets=HTTP,
         old="            # TBD: Reply\n            ws_skip_payload(ctx) < 0 && return false\n", new="            # TBD: Reply\n"),
    dict(id="SYNCR-W6 a frame cut short is the end of the message", file=HT + "websocket.jl", targets=HTTP,
         old="    if n == 0\n        Sseterr(", new="    if false\n        Sseterr("),
    dict(id="SYNCR-W7 invalid text is a warning", file=HT + "websocket.jl", targets=HTTP,
         old="    s2.encoding_errors = true ", new="    s2.encoding_errors = false "),
    dict(id="SYNCR-W8 the timeout of the websocket stream is not used", file=HT + "websocket.jl", targets=HTTP,
         old="    ws.timeout >= 0 && (ctx.stream.timeout = ws.timeout)\n", new=""),
    dict(id="SYNCT-R1 an integer of any number of bytes", file='packages/semweb/rdf_db_load.jl', targets=RDFL,
         old='if bytes > sizeof(first)',
         new='if false'),
    dict(id="SYNCT-R2 the second message replaces the first", file='packages/semweb/rdf_db_load.jl', targets=RDFL,
         old='Sferror(in_) != 0 || Sseterr(in_, SIO_FERR, msg)',
         new='Sseterr(in_, SIO_FERR, msg)'),
    dict(id="SYNCT-R3 the size of a unit is not counted", file='packages/semweb/rdf_db_load.jl', targets=RDFL,
         old='typemax(UInt64) ÷ (unit % UInt64)',
         new='typemax(UInt64)'),
    dict(id="SYNCT-R4 a wrong reference is no error", file='packages/semweb/rdf_db_load.jl', targets=RDFL,
         old='        a == 0 && load_error(in_, "Illegal atom reference in RDF triple file")\n',
         new=''),
    dict(id="SYNCT-R5 a short text is an atom", file='packages/semweb/rdf_db_load.jl', targets=RDFL,
         old='if Sfread(buf, 1, len, in_) != len',
         new='if Sfread(buf, 1, len, in_) > len'),
    dict(id="SYNCT-R6 a short wide text is an atom", file='packages/semweb/rdf_db_load.jl', targets=RDFL,
         old='t = i == len ? PL_new_atom_wchars(ld, len, w) : nothing',
         new='t = PL_new_atom_wchars(ld, i, w)'),
    dict(id="SYNCT-R7 a wrong predicate reference is no error", file='packages/semweb/rdf_db_load.jl', targets=RDFL,
         old='        p === nothing && load_error(in_, "Illegal predicate reference in RDF triple file")\n',
         new=''),
    dict(id="SYNCT-R8 every record is valid", file='packages/semweb/rdf_db_load.jl', targets=RDFL,
         old='!valid_term_record(ld, s, len)',
         new='false'),
    dict(id="SYNCT-R9 a language is read as a type", file='packages/semweb/rdf_db_load.jl', targets=RDFL,
         old="c == Int('l') ? Q_LANG : Q_TYPE",
         new="c == Int('l') ? Q_TYPE : Q_LANG"),
    dict(id="SYNCT-R11 a failed triple keeps its literal", file='packages/semweb/rdf_db_load.jl', targets=RDFL,
         old='    free_triple(ld, db, t, false)                 # error:\n',
         new=''),
    dict(id="SYNCT-R12 a broken line number is accepted", file='packages/semweb/rdf_db_load.jl', targets=RDFL,
         old='    Sferror(in_) != 0 && return false\n    ctx.graph === nothing',
         new='    ctx.graph === nothing'),
    dict(id="SYNCT-R13 the end mark hides an error", file='packages/semweb/rdf_db_load.jl', targets=RDFL,
         old='            return Sferror(in_) == 0\n',
         new='            return true\n'),
    dict(id="SYNCT-R14 a file without its end mark is loaded", file='packages/semweb/rdf_db_load.jl', targets=RDFL,
         old='    return load_error(in_, "Premature end of RDF triple file")\nend',
         new='    return true\nend'),
    dict(id="SYNCT-R15 an update that changes nothing fails", file='packages/semweb/rdf_db_search.jl', targets=RDFL,
         old='            free_unallocated_triple(ld, db, t2)\n            return (true, nothing)',
         new='            return (false, nothing)'),
]
