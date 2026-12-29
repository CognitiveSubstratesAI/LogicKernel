# ORIGINAL: S13CREAD's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CREAD.py — the mutation battery of S13CREAD (library(readutil): packages/clib/readutil.c, the
# PL_DIFF_LIST branch of PL_unify_chars, its static-extension entry). Format: tools/mutate_drive.py's.
# NOT LISTED: the Sferror/PL_exception exits of a failing read (no row has a stream that errors while read).
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13cread_swipl.jl"]
TARGETS = T
R = "packages/clib/readutil.jl"
F = "src/pl-fli.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="RU-L1 library(readutil) is no static extension", file=L, targets=T,
         old='("readutil", install_readutil)', new='("no_readutil", install_readutil)'),
    dict(id="RU-D1 PL_DIFF_LIST sets no tail", file=F, targets=T,
         old='        tail = t + 1\n', new='        tail = 0\n'),
    dict(id="RU-E1 end of file of /2 is the empty list", file=R, targets=T,
         old='if tail == 0 && isempty(buf)', new='if false'),
    dict(id="RU-N1 /2 keeps the newline", file=R, targets=T,
         old='                pop!(buf)\n                if', new='                if'),
    dict(id="RU-N2 /2 keeps the carriage return", file=R, targets=T,
         old="                    pop!(buf)\n                end", new="                end"),
    dict(id="RU-T1 /3 leaves the tail open", file=R, targets=T,
         old=') && PL_unify(ld, diff + 1, tail)\n            else\n                pop!',
         new=')\n            else\n                pop!'),
    dict(id="RU-B1 the line buffer is flushed but not emptied", file=R, targets=T,
         old='                break\n            end\n            empty!(buf)\n',
         new='                break\n            end\n'),
    dict(id="RU-B2 the line buffer drops a carriage return at a flush", file=R, targets=T,
         old="            cr && push!(buf, UInt8('\\r'))\n", new=""),
    dict(id="RU-S1 the stream buffer is flushed but not emptied", file=R, targets=T,
         old='                return false\n            end\n            empty!(buf)\n',
         new='                return false\n            end\n'),
]
