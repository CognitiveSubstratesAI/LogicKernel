# ORIGINAL: S13DIVHTTP's mutant list — no swipl-devel counterpart.
# tools/mutants/S13DIVHTTP.py — the mutation battery of S13DIVHTTP2 (packages/http: the references a stream holds, the
# engine its callbacks run in, the debug lines). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
W = "test/library/test_s13divhttp_wb.jl"
D = "test/library/test_s13divhttp_swipl.jl"
H1 = "test/library/test_s13h1_swipl.jl"
H2 = "test/library/test_s13h2_swipl.jl"
H3 = "test/library/test_s13h3_swipl.jl"
TARGETS = [W, D, H1, H2, H3]
S = "src/pl-thread.jl"
C = "packages/http/http_chunked.jl"
R = "packages/http/stream_range.jl"
G = "packages/http/cgi_stream.jl"
M = "packages/http/multipart.jl"
K = "packages/http/websocket.jl"

MUTANTS = [
    dict(id="DH-K1 ws_open takes no reference on the subprotocol", file=K, targets=[W, D, H2],
         old='    PL_register_atom(ld, subprotocol)\n', new=''),
    dict(id="DH-K2 ws_set takes no reference on the new subprotocol", file=K, targets=[W, D, H2],
         old='            PL_register_atom(ld, a)\n', new=''),
    dict(id="DH-K3 ws_set keeps the reference on the old subprotocol", file=K, targets=[W, D, H2],
         old='            PL_unregister_atom(ld, ctx.subprotocol)\n', new=''),
    dict(id="DH-K4 closing keeps the reference on the subprotocol", file=K, targets=[W, D, H2],
         old='\n    PL_unregister_atom(ld, ctx.subprotocol)\n', new='\n'),
    dict(id="DH-K5 the mask is asked for in the engine of ws_open", file=K, targets=[W, D, H2],
         old='ws_random(_callback_ld(ctx.gd, ctx.ld), ctx)', new='ws_random(ctx.ld, ctx)'),
    dict(id="DH-K6 a dead websocket handle sets no errno", file=K, targets=[W, D, H2],
         old='        Base.Libc.errno(Base.Libc.EINVAL)\n', new=''),
    dict(id="DH-K7 every parent accepts a change of encoding", file=K, targets=[W, D, H2],
         old='op == SIO_SETENCODING && ctx.stream.functions == Siofunctions ? 0 : -1',
         new='op == SIO_SETENCODING ? 0 : -1'),
    dict(id="DH-K8 no parent accepts a change of encoding", file=K, targets=[W, D, H2],
         old='op == SIO_SETENCODING && ctx.stream.functions == Siofunctions ? 0 : -1', new='-1'),
    dict(id="DH-G1 the hook record is not erased", file=G, targets=[W, D, H3],
         old='    hook === nothing || PL_erase(ld, hook)\n', new=''),
    dict(id="DH-G2 the request record is not erased", file=G, targets=[W, D, H3],
         old='    request === nothing || PL_erase(ld, request)\n    header =', new='    header ='),
    dict(id="DH-G3 the header record is not erased", file=G, targets=[W, D, H3],
         old='    header === nothing || PL_erase(ld, header)\n', new=''),
    dict(id="DH-G4 set_term keeps the old record", file=G, targets=[W, D, H3],
         old='    r === nothing || PL_erase(ld, r)\n', new=''),
    dict(id="DH-G5 a bad encoding keeps the stream", file=G, targets=[W, D, H3],
         old='    rc = cgi_set_value(ld, ctx, prop, arg)\n', new='    rc = cgi_set_value(ld, ctx, prop, arg)\n    PL_exception(ld, 0) != 0 && return FFALSE\n'),
    dict(id="DH-G6 cgi_write runs in the engine of cgi_open", file=G, targets=[W, D, H3],
         old='    ld = _callback_ld(ctx.gd, ctx.ld)\n\n    ctx.gd.http_debuglevel >= 1 &&\n        Sdprintf(',
         new='    ld = ctx.ld\n\n    ctx.gd.http_debuglevel >= 1 &&\n        Sdprintf('),
    dict(id="DH-G7 cgi_close runs in the engine of cgi_open", file=G, targets=[W, D, H3],
         old='    rc = 0\n    ld = _callback_ld(ctx.gd, ctx.ld)\n', new='    rc = 0\n    ld = ctx.ld\n'),
    dict(id="DH-G8 cgi_write prints no debug line", file=G, targets=[W, D, H3],
         old='        Sdprintf(Serror(ld)::IOSTREAM, "cgi_write(%ld bytes)\\n", Int64(size))', new='        nothing'),
    dict(id="DH-G9 cgi_close prints no debug line", file=G, targets=[W, D, H3],
         old='Sdprintf(Serror(ld)::IOSTREAM, "cgi_close()\\n")', new='nothing'),
    dict(id="DH-G10 a dead CGI handle sets no errno", file=G, targets=[W, D, H3],
         old='        Base.Libc.errno(Base.Libc.EINVAL)\n', new=''),
    dict(id="DH-G11 the original stream's mark is not tested", file=G, targets=[W, D, H3],
         old='    if ctx.magic != CGI_MAGIC || orig.magic != SIO_MAGIC\n', new='    if ctx.magic != CGI_MAGIC\n'),
    dict(id="DH-S1 the thread's own engine is not looked at", file=S, targets=[W, D],
         old='    me === nothing || return me\n    info = gd.thread.infos[1]\n    (info', new='    info = gd.thread.infos[1]\n    (info'),
    dict(id="DH-S2 the main thread runs in the opener's engine", file=S, targets=[W, D],
         old='    return main isa PL_local_data{T} ? main : ld\n', new='    return ld\n'),
    dict(id="DH-C1 chunked_write runs in the engine of the opener", file=C, targets=[W, D, H1],
         old='    ld = _callback_ld(ctx.gd, ctx.ld)\n    return chunked_write_chunk',
         new='    ld = ctx.ld\n    return chunked_write_chunk'),
    dict(id="DH-C2 chunked_close prints no debug line", file=C, targets=[W, D, H1],
         old='Sdprintf(Serror(ld)::IOSTREAM, "chunked_close() ...\\n")', new='nothing'),
    dict(id="DH-R1 the onclose hook runs in the engine of the opener", file=R, targets=[W, D, H1],
         old='    ld = _callback_ld(ctx.gd, ctx.ld)\n', new='    ld = ctx.ld\n'),
    dict(id="DH-M1 the parser prints no debug line", file=M, targets=[W, D, H3],
         old='            gd.http_debuglevel >= 1 && Sdprintf(\n', new='            false && Sdprintf(\n'),
    dict(id="DH-M2 the unprocessed bytes are not printed", file=M, targets=[W, D, H3],
         old='            Sdprintf(Serror(ld)::IOSTREAM, "Unprocessed: %ld\\n", Int64(len))', new='            nothing'),
    dict(id="DH-M3 the reply is not printed", file=M, targets=[W, D, H3],
         old='                Sdprintf(Serror(ld)::IOSTREAM, "Reply %ld bytes\\n", Int64(out - from))',
         new='                nothing'),
    dict(id="DH-M4 the close is not printed", file=M, targets=[W, D, H3],
         old='Sdprintf(Serror(ld)::IOSTREAM, "multipart_close() ...\\n")', new='nothing'),
]
