# ORIGINAL: S13SYNCQ's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/SYNC10121P3.py - the packages' C of upstream 10.1.21, second list (the first is S13SYNCP.py): jpl, swipy, json, cpp, pcre, semweb, clib.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (exactly once in its file), `new`, `targets`. NOT RUN: written with
# the code, the verdicts are the battery's.
# TARGETS (audit D-0238): every test file that exercises the mutated code.
# Split in three (the baseline of the one list was cut at 100 minutes): SYNC10121P.py, SYNC10121P2.py (semweb, http),
# SYNC10121P3.py (clib, with test_s13plt_clib.jl). This part holds the groups PROC URI SOCK CLIB.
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
TARGETS = PROC + URI + SOCK + CLIB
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
    dict(id="SYNCQ-L1 the rest of a buffer is kept when it fits exactly", file=CL + "prolog_stream.jl", targets=CLIB,
         old="        if left <= size ", new="        if left < size "),
    dict(id="SYNCQ-L2 the name keeps the value", file=CL + "unix.jl", targets=CLIB,
         old="PL_put_atom_nchars(ld, nt, len, entry)", new="PL_put_atom_chars(ld, nt, entry)"),
    dict(id='SYNCV-K1 any port is taken', file='packages/clib/nonblockio.jl', targets=SOCK,
         old='0 <= port <= 65535 && return port',
         new='return port'),
    dict(id='SYNCV-K2 the last port is out of range', file='packages/clib/nonblockio.jl', targets=SOCK,
         old='0 <= port <= 65535 && return port',
         new='0 <= port < 65535 && return port'),
    dict(id='SYNCV-K3 a socket may be connected to itself', file='packages/clib/nonblockio.jl', targets=SOCK,
         old='(s.domain == AF_INET || s.domain == AF_INET6) && is_self_connected(s.socket)',
         new='false'),
    dict(id='SYNCV-K4 only an IPv4 socket is asked for itself', file='packages/clib/nonblockio.jl', targets=SOCK,
         old='(s.domain == AF_INET || s.domain == AF_INET6) && is_self_connected',
         new='s.domain == AF_INET && is_self_connected'),
    dict(id='SYNCV-K5 every connected socket is its own peer', file='packages/clib/nonblockio.jl', targets=SOCK,
         old='view(here, 1:Int(llen[])) == view(peer, 1:Int(llen[]))',
         new='true'),
    dict(id='SYNCV-K6 an accepted socket asks its own flag', file='packages/clib/nonblockio.jl', targets=SOCK,
         old='((@atomic master.flags) & PLSOCK_NONBLOCK) != 0 &&',
         new='((@atomic s.flags) & PLSOCK_NONBLOCK) != 0 &&'),
    dict(id='SYNCV-K7 an address for a socket without a family is taken', file='packages/clib/nonblockio.jl', targets=SOCK,
         old='        return PL_domain_error(ld, "inet_socket", Address)\n',
         new='        true\n'),
    dict(id='SYNCV-K8 the input closes the socket while the output is open', file='packages/clib/nonblockio.jl', targets=SOCK,
         old='(old & PLSOCK_OUTSTREAM) == 0 && (rc = closeSocket(s, ld))',
         new='(rc = closeSocket(s, ld))'),
    dict(id='SYNCV-K9 the output does not close the socket after the input', file='packages/clib/nonblockio.jl', targets=SOCK,
         old='        if (old & PLSOCK_INSTREAM) == 0 ',
         new='        if false '),
    dict(id='SYNCV-K10 an IPv6 sender is refused', file='packages/clib/socket.jl', targets=SOCK,
         old='    if family != AF_INET && family != AF_INET6\n',
         new='    if family != AF_INET\n'),
    dict(id='SYNCV-K11 an accepted peer is read as IPv4', file='packages/clib/socket.jl', targets=SOCK,
         old='        addr = zeros(UInt8, 128)                                # struct sockaddr_storage',
         new='        addr = zeros(UInt8, 16)'),
    dict(id='SYNCV-R1 an overlong encoding is a character', file='packages/clib/uri.jl', targets=URI,
         old='        chr < min ||     ',
         new='        false ||     '),
    dict(id='SYNCV-R2 a surrogate is a character', file='packages/clib/uri.jl', targets=URI,
         old='(chr >= 0xd800 && chr <= 0xdfff)',
         new='false'),
    dict(id='SYNCV-R3 a code after the last one is a character', file='packages/clib/uri.jl', targets=URI,
         old='        chr > 0x10ffff ||',
         new='        false ||'),
    dict(id='SYNCV-R4 an encoded reserved character is decoded', file='packages/clib/uri.jl', targets=URI,
         old='(charflags[c + 1] & CH_GENDELIM) != 0',
         new='false'),
    dict(id='SYNCV-R5 an encoded % is decoded', file='packages/clib/uri.jl', targets=URI,
         old=" || c == Int('%'))\n",
         new=')\n'),
    dict(id='SYNCV-R6 a % that encodes nothing is kept as encoded', file='packages/clib/uri.jl', targets=URI,
         old='            if encoded && keep_encoded(c)\n                add_pct_charbuf(cb, c)',
         new='            if keep_encoded(c)\n                add_pct_charbuf(cb, c)'),
    dict(id='SYNCV-R7 a path that starts with // follows no authority', file='packages/clib/uri.jl', targets=URI,
         old='    if !has_authority && len >= 2 &&',
         new='    if false && len >= 2 &&'),
    dict(id='SYNCV-R8 a path that starts with // is changed after an authority', file='packages/clib/uri.jl', targets=URI,
         old='    if !has_authority && len >= 2 &&',
         new='    if len >= 2 &&'),
    dict(id='SYNCV-P1 an argument with a 0 code is cut', file='packages/clib/process.jl', targets=PROC,
         old='        a = PL_get_chars(ld, arg, UInt32(CVT_ATOMIC | CVT_EXCEPTION | REP_FN))\n',
         new='        a = PL_get_nchars(ld, arg, UInt32(CVT_ATOMIC | CVT_EXCEPTION | REP_FN))\n        a = a === nothing ? a : a[2]\n'),
    dict(id='SYNCV-P2 a pid may be 0', file='packages/clib/process.jl', targets=PROC,
         old='    if n <= 0  ',
         new='    if n < 0  '),
    dict(id='SYNCV-P3 a program that cannot be spawned is a child that fails', file='packages/clib/process.jl', targets=PROC,
         old='    if method != PCREATE_SPAWN && rc != 0 &&',
         new='    if rc != 0 &&'),
    dict(id='SYNCV-P4 a child with a directory is spawned', file='packages/clib/process.jl', targets=PROC,
         old='    if info.cwd !== nothing || needs_ctty',
         new='    if needs_ctty'),
    dict(id='SYNCV-P5 a child is spawned with the method fork', file='packages/clib/process.jl', targets=PROC,
         old=' ||\n        create_process_method[] != PCREATE_SPAWN\n',
         new='\n'),
    dict(id='SYNCV-P6 a child that is not detached is spawned', file='packages/clib/process.jl', targets=PROC,
         old='    info.detached || return false                       # HAVE_PRCTL\n',
         new=''),
    dict(id='SYNCV-P7 a user stream stays open in the child', file='packages/clib/process.jl', targets=PROC,
         old='p.type == std_stream && p.fd0 > 2 && ',
         new='false && '),
    dict(id='SYNCV-P9 the other end of a user stream is closed', file='packages/clib/process.jl', targets=PROC,
         old='        if rc == 0 && p.type == std_pipe && !p.cloexec\n',
         new='        if rc == 0 && !p.cloexec\n'),
]

# The file that caught each row (GitHub run 53122603586, 1 January 2027; its starting run was cut in test_s13plt_clib.jl): a row runs that
# file alone. SYNCV-R6 passed every file (run 53195207054); row t77 was written for it. The last
# two rows passed their own files and were cut in test_s13plt_clib.jl, whose child processes need the workload.
_CAUGHT_BY = {
    'test/library/test_s13cproc_swipl.jl': (
        'SYNCV-P1', 'SYNCV-P3', 'SYNCV-P4', 'SYNCV-P5', 'SYNCV-P6', 'SYNCV-P7', 'SYNCV-P9',
    ),
    'test/library/test_s13csock2_swipl.jl': (
        'SYNCV-K1', 'SYNCV-K2', 'SYNCV-K3', 'SYNCV-K4', 'SYNCV-K5', 'SYNCV-K7', 'SYNCV-K8', 'SYNCV-K9', 'SYNCV-K10', 'SYNCV-K11',
    ),
    'test/library/test_s13cunix_swipl.jl': (
        'SYNCQ-L2',
    ),
    'test/library/test_s13curi_swipl.jl': (
        'SYNCV-R1', 'SYNCV-R2', 'SYNCV-R3', 'SYNCV-R4', 'SYNCV-R5', 'SYNCV-R6', 'SYNCV-R7', 'SYNCV-R8',
    ),
    'test/library/test_s13sockgc_wb.jl': (
        'SYNCV-K6',
    ),
}
_CHILDREN = ('SYNCQ-L1', 'SYNCV-P2')
_FILES = {i: t for t, v in _CAUGHT_BY.items() for i in v}
MUTANTS = [dict(r, targets=["test/library/test_s13plt_clib.jl"], workload="on") if r["id"].split()[0] in _CHILDREN else
           dict(r, targets=[_FILES[r["id"].split()[0]]]) for r in MUTANTS]
TARGETS = list(dict.fromkeys(t for r in MUTANTS for t in r["targets"]))
