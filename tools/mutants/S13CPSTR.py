# ORIGINAL: S13CPSTR's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CPSTR.py — the mutation battery of S13CPSTR (library(prolog_stream): packages/clib/prolog_stream.c,
# its static-extension entry). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13cpstr_swipl.jl"]
TARGETS = T
P = "packages/clib/prolog_stream.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="PS-L1 library(prolog_stream) is no static extension", file=L, targets=T,
         old='("prolog_stream", install_prolog_stream)', new='("no_prolog_stream", install_prolog_stream)'),
    dict(id="PS-M1 an unknown mode names another domain", file=P, targets=T,
         old='PL_domain_error(ld, "io_mode", mode)', new='PL_domain_error(ld, "mode", mode)'),
    dict(id="PS-R1 an empty answer is no end of file", file=P, targets=T,
         old="len == 0 && (rc = 0)                    # EOF", new="len == 0 && (rc = -1)                   # EOF"),
    dict(id="PS-R2 a long answer repeats its start", file=P, targets=T,
         old="            ctx.sent += size\n", new=""),
    dict(id="PS-R3 the read handler is not given CVT_WRITEQ", file=P, targets=T,
         old="CVT_ALL | CVT_WRITEQ | CVT_EXCEPTION", new="CVT_ALL | CVT_EXCEPTION"),
    dict(id="PS-R4 a failed read handler has another message", file=P, targets=T,
         old='"Prolog read handler failed"', new='"read handler failed"'),
    dict(id="PS-W1 the written text loses its last character", file=P, targets=T,
         old="len = div(size, sizeof(UInt32))", new="len = div(size, sizeof(UInt32)) - 1"),
    dict(id="PS-W2 a written character keeps its low byte only", file=P, targets=T,
         old="UInt32(mem[k + 1]) << 8 |", new="UInt32(0) |"),
    dict(id="PS-W3 a failed write handler counts as written", file=P, targets=T,
         old='        stream_handler_failed(ld, ctx, "Prolog write handler failed")\n        rc = -1\n    end\n\n    fid != 0 && PL_close_foreign_frame(ld, fid)\n\n    return rc',
         new='        rc = size\n    end\n\n    fid != 0 && PL_close_foreign_frame(ld, fid)\n\n    return rc'),
    dict(id="PS-C1 a flush is not handled", file=P, targets=T,
         old="op == SIO_FLUSHOUTPUT && return 0", new="op == SIO_FLUSHOUTPUT && return -1"),
    dict(id="PS-X1 a failed close handler is no error", file=P, targets=T,
         old='        stream_handler_failed(ld, ctx, "Prolog write handler failed")\n        rc = -1\n    end\n\n    fid != 0 && PL_close_foreign_frame(ld, fid)\n\n    free_stream_context(ctx)',
         new='    end\n\n    fid != 0 && PL_close_foreign_frame(ld, fid)\n\n    free_stream_context(ctx)'),
    dict(id="PS-E1 a handler's exception is dropped", file=P, targets=T,
         old="        Sset_exception(ld, s, ex)\n", new="        Sseterr(s, SIO_FERR, message)\n"),
    dict(id="PS-O1 the stream has the default encoding", file=P, targets=T,
         old="    s.encoding = ENC_WCHAR\n", new="    s.encoding = ENC_UTF8\n"),
]
