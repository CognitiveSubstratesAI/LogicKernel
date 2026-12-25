# S13EDIT2: the line tail, the prompt, the buffered line and the function swap of packages/libedit/libedit4pl.jl.
F = "packages/libedit/libedit4pl.jl"
TARGETS = ["test/library/test_s13edit2_wb.jl"]
MUTANTS = [
    dict(id='ED2-tail-width', file=F, targets=TARGETS,
         old='ctx.cols > 0 && ctx.line_tail_cols >= ctx.cols && return nothing',
         new='ctx.cols > 0 && ctx.line_tail_cols > ctx.cols && return nothing'),
    dict(id='ED2-tail-full', file=F, targets=TARGETS,
         old='if at + len > MAX_LINE_TAIL',
         new='if at + len > MAX_LINE_TAIL + 1'),
    dict(id='ED2-tail-surrogate-ascii', file=F, targets=TARGETS,
         old='elseif enc == TAIL_ASCII || c < 0',
         new='elseif c < 0'),
    dict(id='ED2-esc-csi-final', file=F, targets=TARGETS,
         old='return (c >= 0x40 && c <= 0x7e) ? s + 1 - at : 0',
         new='return s + 1 - at'),
    dict(id='ED2-literal-merge', file=F, targets=TARGETS,
         old='pop!(out)                               # merge',
         new='push!(out, mark)                        # merge'),
    dict(id='ED2-prompt-mark2', file=F, targets=TARGETS,
         old='a = continuation ? OSC133_PROMPT2 : OSC133_PROMPT',
         new='a = OSC133_PROMPT'),
    dict(id='ED2-send-rest', file=F, targets=TARGETS,
         old='ctx.buffered = line[(slen + 1):end]',
         new='ctx.buffered = line[(slen + 2):end]'),
    dict(id='ED2-wrap-twice', file=F, targets=TARGETS,
         old='f !== nothing && f[] isa el_stream{T} &&\n        return nothing',
         new='false && return nothing'),
]
