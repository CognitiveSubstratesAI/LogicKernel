# ORIGINAL: S13LEAFM2 — packages/ltx2htm/tex_types.jl against its white-box test. NOT RUN.
T = ["test/library/test_s13leafm2_tex_types.jl"]
TARGETS = T
F = 'packages/ltx2htm/tex_types.jl'

MUTANTS = [
    dict(id='S13LEAFM2-tex-1 two error numbers are one', file=F, targets=T,
         old='const TEX_ERR_BAD_ENV_SPEC = 9\n', new='const TEX_ERR_BAD_ENV_SPEC = 8\n'),
    dict(id='S13LEAFM2-tex-2 an error text is missing', file=F, targets=T,
         old='    "Undefined function",\n', new=''),
    dict(id='S13LEAFM2-tex-3 the dimension flag is the text flag', file=F, targets=T,
         old='const TEX_CA_DIM = 0x04 ', new='const TEX_CA_DIM = 0x02 '),
    dict(id='S13LEAFM2-tex-4 a word is a paragraph', file=F, targets=T,
         old='const TEX_TOK_WORD = 11 ', new='const TEX_TOK_WORD = 10 '),
    dict(id='S13LEAFM2-tex-5 the command table is half its size', file=F, targets=T,
         old='const TEX_CMD_HASH_SIZE = 256\n', new='const TEX_CMD_HASH_SIZE = 128\n'),
    dict(id='S13LEAFM2-tex-6 the environment table is half its size', file=F, targets=T,
         old='const TEX_ENV_HASH_SIZE = 256\n', new='const TEX_ENV_HASH_SIZE = 128\n'),
    dict(id='S13LEAFM2-tex-7 the writer starts inside an environment', file=F, targets=T,
         old='        ppcontext(0, 0, 0, 0, 0, 0, 0, 0, nothing),\n', new='        ppcontext(1, 0, 0, 0, 0, 0, 0, 0, nothing),\n'),
    dict(id='S13LEAFM2-tex-8 the last HTML token was a word', file=F, targets=T,
         old='        nothing, nothing, false, false\n', new='        nothing, nothing, false, true\n'),
]
