# UPSTREAM: swipl-devel packages/ltx2htm/tex.c @ 77513ddd5e38
# CLASS: code
# COPYRIGHT: Copyright (c)  1997-2023, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/ltx2htm/tex.c C port (Phase 1), the declarations: the file is at the pin, ported in pieces
#
# S13TEX1: the constants, records and statics of the WHOLE of tex.c. The reader and the registry are tex_read.jl; the
# parser is tex_parse.jl, the writer tex_write.jl.
#
# DIVERGES (file-wide):
#   1. The statics of tex.c (and of its functions) are the fields of `tex_statics`, one per database (GD.tex), not one per
#      process.
#   2. A C function pointer (`CmdFunc`, `EnvFunc`) is a code `TEXF_*`; `TEXF_NONE` is NULL.
#   3. A `char *` is a `String` or a byte vector; `NULL` is `nothing`.

# PORT: tex.c MAXFUNC as TEX_MAXFUNC
const TEX_MAXFUNC = 100          # max bounded function name length
# PORT: tex.c MAXCMD as TEX_MAXCMD
const TEX_MAXCMD = 256           # max length of a \foobar
# PORT: tex.c MAXARG as TEX_MAXARG
const TEX_MAXARG = 4096          # max {..} argument length
# PORT: tex.c MAXWORD as TEX_MAXWORD
const TEX_MAXWORD = 1024         # max length of a word (no spaces)
# PORT: tex.c MAXVERB as TEX_MAXVERB
const TEX_MAXVERB = 1024         # max length of \verb|string|
# PORT: tex.c MAXMATH as TEX_MAXMATH
const TEX_MAXMATH = 4096         # max length of $...$
# PORT: tex.c MAXVERBATIM as TEX_MAXVERBATIM
const TEX_MAXVERBATIM = 10240    # max size of verbatim
# PORT: tex.c MAXOUTPUT as TEX_MAXOUTPUT
const TEX_MAXOUTPUT = 11000      # output() max
# PORT: tex.c MAXCMDARGS as TEX_MAXCMDARGS
const TEX_MAXCMDARGS = 32
# PORT: tex.c MAXENVNESTING as TEX_MAXENVNESTING
const TEX_MAXENVNESTING = 256    # max depth of environment

# PORT: tex.c ERR_UNEXPECTED_EOF as TEX_ERR_UNEXPECTED_EOF
const TEX_ERR_UNEXPECTED_EOF = 1
# PORT: tex.c ERR_RUNAWAY_ARGUMENT as TEX_ERR_RUNAWAY_ARGUMENT
const TEX_ERR_RUNAWAY_ARGUMENT = 2
# PORT: tex.c ERR_VERBATIM_TOO_LONG as TEX_ERR_VERBATIM_TOO_LONG
const TEX_ERR_VERBATIM_TOO_LONG = 3
# PORT: tex.c ERR_NOCMD_SPECS as TEX_ERR_NOCMD_SPECS
const TEX_ERR_NOCMD_SPECS = 4
# PORT: tex.c ERR_BAD_COMMAND_SPEC as TEX_ERR_BAD_COMMAND_SPEC
const TEX_ERR_BAD_COMMAND_SPEC = 5
# PORT: tex.c ERR_ENV_NESTING as TEX_ERR_ENV_NESTING
const TEX_ERR_ENV_NESTING = 6
# PORT: tex.c ERR_UNDEF_FUNCTION as TEX_ERR_UNDEF_FUNCTION
const TEX_ERR_UNDEF_FUNCTION = 7
# PORT: tex.c ERR_BAD_ARG_SPEC as TEX_ERR_BAD_ARG_SPEC
const TEX_ERR_BAD_ARG_SPEC = 8
# PORT: tex.c ERR_BAD_ENV_SPEC as TEX_ERR_BAD_ENV_SPEC
const TEX_ERR_BAD_ENV_SPEC = 9
# PORT: tex.c ERR_RUNAWAY_MATH as TEX_ERR_RUNAWAY_MATH
const TEX_ERR_RUNAWAY_MATH = 10
# PORT: tex.c ERR_BAD_MATH_ENV_CLOSURE as TEX_ERR_BAD_MATH_ENV_CLOSURE
const TEX_ERR_BAD_MATH_ENV_CLOSURE = 11
# PORT: tex.c ERR_ENV_UNDERFLOW as TEX_ERR_ENV_UNDERFLOW
const TEX_ERR_ENV_UNDERFLOW = 12
# PORT: tex.c ERR_CMD_TOO_LONG as TEX_ERR_CMD_TOO_LONG
const TEX_ERR_CMD_TOO_LONG = 13
# PORT: tex.c ERR_BAD_DIM as TEX_ERR_BAD_DIM
const TEX_ERR_BAD_DIM = 14

# PORT: tex.c tex_error_strings as TEX_ERROR_STRINGS
# The C array ends with a NULL pointer; here the tuple's length says it. The number `eno` is at index `eno + 1`.
const TEX_ERROR_STRINGS = (
    "No error",
    "Unexpected end of file",
    "Runaway argument",
    "Verbatim environment too long",
    "Cannot find command specification file",
    "Syntax error",
    "Environment-stack overflow",
    "Undefined function",
    "Syntax error in argument definition",
    "Syntax error in environment definition",
    "\$: Runaway argument",
    "\$\$ closed by single \$",
    "Too many '}' or \\end{}",
    "Command name too long",
    "Bad dimension"
)

# PORT: tex.c F_NOSKIPBLANK as TEX_F_NOSKIPBLANK
const TEX_F_NOSKIPBLANK = 0x01   # argument handling
# PORT: tex.c CA_OPTIONAL as TEX_CA_OPTIONAL
const TEX_CA_OPTIONAL = 0x01     # [optional arg]
# PORT: tex.c CA_TEXT as TEX_CA_TEXT
const TEX_CA_TEXT = 0x02         # argument contains output text
# PORT: tex.c CA_DIM as TEX_CA_DIM
const TEX_CA_DIM = 0x04          # argument is a dimension
# PORT: tex.c CMD_MODIFY as TEX_CMD_MODIFY
const TEX_CMD_MODIFY = 0x01      # command allows for modifier
# PORT: tex.c PRE_COMMENT as TEX_PRE_COMMENT
const TEX_PRE_COMMENT = -1       # put %\n before command (C `(char)-1`)
# PORT: tex.c VERB_PRE as TEX_VERB_PRE
const TEX_VERB_PRE = 2
# PORT: tex.c EOS as TEX_EOS
const TEX_EOS = 0x00
# PORT: tex.c CMD_HASH_SIZE as TEX_CMD_HASH_SIZE
const TEX_CMD_HASH_SIZE = 256
# PORT: tex.c ENV_HASH_SIZE as TEX_ENV_HASH_SIZE
const TEX_ENV_HASH_SIZE = 256

# ORIGINAL (S13TEX1): the codes of the functions of `active_list`; see the file header, 2.
const TEXF_NONE = 0
const TEXF_CMD_VERB = 1
const TEXF_CMD_BEGIN = 2
const TEXF_CMD_END = 3
const TEXF_CMD_NORMAL = 4
const TEXF_CMD_PROLOG = 5
const TEXF_ENV_VERBATIM = 6
const TEXF_ENV_NORMAL = 7

# PORT: tex.c INPUT_FILE as TEX_INPUT_FILE
const TEX_INPUT_FILE = 0         # reading from a file
# PORT: tex.c INPUT_STRING as TEX_INPUT_STRING
const TEX_INPUT_STRING = 1       # reading from a string

# PORT: tex.c TOK_CMD as TEX_TOK_CMD
const TEX_TOK_CMD = 0            # \cmd
# PORT: tex.c TOK_BEGIN_GROUP as TEX_TOK_BEGIN_GROUP
const TEX_TOK_BEGIN_GROUP = 1    # {
# PORT: tex.c TOK_END_GROUP as TEX_TOK_END_GROUP
const TEX_TOK_END_GROUP = 2      # }
# PORT: tex.c TOK_BEGIN_ENV as TEX_TOK_BEGIN_ENV
const TEX_TOK_BEGIN_ENV = 3      # \begin{cmd}
# PORT: tex.c TOK_END_ENV as TEX_TOK_END_ENV
const TEX_TOK_END_ENV = 4        # \end{cmd}
# PORT: tex.c TOK_VERB as TEX_TOK_VERB
const TEX_TOK_VERB = 5           # \verb|foo|
# PORT: tex.c TOK_VERBATIM as TEX_TOK_VERBATIM
const TEX_TOK_VERBATIM = 6       # verbatim environment
# PORT: tex.c TOK_PRE as TEX_TOK_PRE
const TEX_TOK_PRE = 7            # pre environment
# PORT: tex.c TOK_MATH as TEX_TOK_MATH
const TEX_TOK_MATH = 8           # $...$
# PORT: tex.c TOK_MATH_ENV as TEX_TOK_MATH_ENV
const TEX_TOK_MATH_ENV = 9       # $$...$$
# PORT: tex.c TOK_PAR as TEX_TOK_PAR
const TEX_TOK_PAR = 10           # implicit paragraph (blank line)
# PORT: tex.c TOK_WORD as TEX_TOK_WORD
const TEX_TOK_WORD = 11          # general word
# PORT: tex.c TOK_NOSPACEWORD as TEX_TOK_NOSPACEWORD
const TEX_TOK_NOSPACEWORD = 12   # word without reintroducing spaces
# PORT: tex.c TOK_SPACE as TEX_TOK_SPACE
const TEX_TOK_SPACE = 13         # blank space
# PORT: tex.c TOK_LINE as TEX_TOK_LINE
const TEX_TOK_LINE = 14          # single line
# PORT: tex.c TOK_EOF as TEX_TOK_EOF
const TEX_TOK_EOF = 15           # end-of-file

# ORIGINAL (S13TEX1): the `exit(1)` of tex.c `error`: a library does not end the process that loaded it, so the reader
# throws this; `status` is what upstream passes to `exit`.
"The fatal error of the TeX reader (tex.c `error`): upstream ends the process with `status`."
struct tex_exit <: Exception
    status::Int
end

# PORT: tex.c cmd_arg
mutable struct cmd_arg
    flags::Int                                  # command arguments flags
end

# PORT: tex.c cmd_descr
# `pre_lines` and `post_lines` are C `char`s, `_function` a code (file header, 2).
mutable struct cmd_descr
    name::String                                # name of the command
    flags::Int                                  # command-flags
    arguments::Vector{cmd_arg}                  # argument specifiers
    arg_count::Int                              # # arguments
    pre_lines::Int                              # # newlines needed before
    post_lines::Int                             # # newlines needed after
    _function::Int                              # associated function
    fname::Union{Nothing, String}               # function-name
    next::Union{Nothing, cmd_descr}             # next in hash-table
end

# PORT: tex.c command as tex_command
# (libedit4pl.c has a `command` record too.)
struct tex_command
    command::cmd_descr                          # the commands
    flags::Int                                  # general flags
    arguments::Vector{Union{Nothing, String}}   # the actual arguments
end

# PORT: tex.c env_descr
mutable struct env_descr
    name::String                                # name of the environment
    flags::Int                                  # environment flags
    arguments::Vector{cmd_arg}                  # argument-list
    arg_count::Int                              # # arguments
    _function::Int                              # associated function
    fname::Union{Nothing, String}               # function-name
    next::Union{Nothing, env_descr}
end

# PORT: tex.c environment
struct environment
    environment::env_descr
    flags::Int
    arguments::Vector{Union{Nothing, String}}
end

# PORT: tex.c input
# DIVERGES: `stream` is the bytes and the read position for both types: a file's bytes are read when it is opened.
mutable struct input
    const type::Int                             # TEX_INPUT_FILE or TEX_INPUT_STRING
    lineno::Int
    const name::String                          # name (for feedback)
    const parent::Union{Nothing, input}         # parent input
    const stream::Vector{UInt8}
    pos::Int                                    # bytes of `stream` read
end

# PORT: tex.c token as tex_token
# (pl-read.c has a `token` record too.) The union `value` is three fields; only the one of the token's `type` is set.
mutable struct tex_token
    type::Int                                   # type identifier
    prelines::Int                               # HTML stuff
    postlines::Int                              # HTML stuff
    context::Union{Nothing, String}             # additional context info
    string::Union{Nothing, String}              # value.string: related text
    cmd::Union{Nothing, tex_command}            # value.cmd: related TeX command
    env::Union{Nothing, environment}            # value.env: related TeX environment
end

# PORT: tex.c ppcontext
# DIVERGES: `fd` is `nothing` for `stdout`.
mutable struct ppcontext
    envnesting::Int                             # nesting of begin/end
    last_type::Int                              # type of previous token
    line_pos::Int                               # position in line
    newlines::Int                               # # consecutive newlines
    spaces::Int                                 # # consecutive spaces
    verbatim::Int                               # verbatim output: VERB_* (S13TEX3)
    left_margin::Int                            # left margin for text
    right_margin::Int                           # right margin for text
    fd::Union{Nothing, IOStream}                # output descriptor
end

# PORT: tex.c pl_context
mutable struct pl_context
    list::term_t                                # list we are working on
    head::term_t                                # head (tmp term ref)
    envnesting::Int                             # depth of stack
    prev_type0::Int                             # type of previous token
    prev_type1::Int                             # type of token before that
    const stack::Vector{term_t}                 # pushed environment (TEX_MAXENVNESTING)
end

# PORT: tex.c active
struct active
    name::String                                # name
    _function::Int                              # associated function
end

# ORIGINAL (S13TEX1): the statics of tex.c (file header, 1): the file's, then `put_token`'s `CMD_BEGIN` and `CMD_END`
# and the `last_is_word` of `pl_put_tex_token` and of `put_html_token`. `install_tex` fills `ppctx`.
"The state of library(latex2html)'s foreign module `tex` in a database."
mutable struct tex_statics
    debuglevel::Int
    emit_space::Int
    curin::Union{Nothing, input}                # current input (file)
    texarg::String                              # argument for runaway message
    const cmd_table::Vector{Union{Nothing, cmd_descr}}
    const env_table::Vector{Union{Nothing, env_descr}}
    const ppctx::ppcontext
    CMD_BEGIN::Union{Nothing, cmd_descr}        # (put_token)
    CMD_END::Union{Nothing, cmd_descr}          # (put_token)
    put_tex_last_is_word::Bool                  # (pl_put_tex_token)
    put_html_last_is_word::Bool                 # (put_html_token)
end

# ORIGINAL (S13TEX1): the initial values of the C statics (all zero).
"The statics of a new database."
function tex_statics()::tex_statics
    return tex_statics(
        0, 0, nothing, "",
        fill!(Vector{Union{Nothing, cmd_descr}}(undef, TEX_CMD_HASH_SIZE), nothing),
        fill!(Vector{Union{Nothing, env_descr}}(undef, TEX_ENV_HASH_SIZE), nothing),
        ppcontext(0, 0, 0, 0, 0, 0, 0, 0, nothing),
        nothing, nothing, false, false
    )
end
