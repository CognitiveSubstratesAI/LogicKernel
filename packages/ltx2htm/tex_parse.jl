# UPSTREAM: swipl-devel packages/ltx2htm/tex.c @ b98007b75290
# CLASS: code
# COPYRIGHT: Copyright (c)  1997-2023, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/ltx2htm/tex.c C port (Phase 1), lines 851-1513: the parser; the file is at the pin
#
# S13TEX2A: the parser, `getArgument` to `parseTeXFile`. A `CallBack` is a function `func(ld, t::tex_token, ctx)`, as
# `_tex_put_token` is one with the `ppcontext`. `_tex_cmd_prolog` is in tex_build.jl (S13TEX2B).
#
# DIVERGES (file-wide):
#   1. A `buf` the C fills is the answer of the function, a byte vector; a `strcpy` of it stops at its first NUL
#      (`_tex_cstr`).
#   2. The two records of an active function are passed to each other's functions by a cast in C; here they are
#      converted (`_tex_as_command`, `_tex_as_environment`). An environment taken as a command has 0 `pre_lines` and
#      `post_lines`.

# ORIGINAL (S13TEX2A): the `token t;` of the C functions; each sets the type and the one value of it.
function _tex_new_token(type::Int)::tex_token
    return tex_token(type, 0, 0, nothing, nothing, nothing, nothing)
end

# ORIGINAL (S13TEX2A): a `strcpy` of a C buffer as a string.
_tex_string(buf::Vector{UInt8})::String = String(copy(_tex_cstr(buf)))

# PORT: tex.c getArgument as _tex_getArgument
"The next argument: a `{...}` group without its braces, a command, or one byte."
function _tex_getArgument(
    ld::PL_local_data, fd::input, flags::Int, size::Int
)::Vector{UInt8}
    c = _tex_mygetc(fd)
    sz = size
    buf = UInt8[]

    if (flags & TEX_F_NOSKIPBLANK) == 0
        while _tex_isspace(c)
            c = _tex_mygetc(fd)
        end
    end

    if _tex_isbegingroup(c)                         # {
        nesting = 1
        while true
            c = _tex_mygetc(fd)
            cls = _tex_CharType(c)
            if cls == _TEX_CM                       # not counted, and no brace of its own
                push!(buf, c % UInt8)
                continue
            elseif cls == _TEX_BG
                nesting += 1
            elseif cls == _TEX_EG
                nesting -= 1
            elseif cls == _TEX_SP
                while _tex_isspace(c)
                    c = _tex_mygetc(fd)
                end
                _tex_myungetc(c, fd)
                c = Int(' ')
            elseif cls == _TEX_EF
                _tex_error(
                    ld, TEX_ERR_UNEXPECTED_EOF, _tex_texfile(ld), _tex_texline(ld)
                )
            end

            nesting > 0 || break
            sz -= 1
            if sz < 0
                _tex(ld).texarg = _tex_string(buf[1:min(length(buf), size - 1)])
                _tex_error(
                    ld, TEX_ERR_RUNAWAY_ARGUMENT, _tex_texfile(ld), _tex_texline(ld)
                )
            end
            push!(buf, c % UInt8)
        end
    elseif _tex_iscommand(c)                        # \
        push!(buf, c % UInt8)
        append!(buf, codeunits(_tex_getCommand(ld, fd, size - 1)))
    else
        push!(buf, c % UInt8)
    end
    return buf
end

# PORT: tex.c getOptionalArgument as _tex_getOptionalArgument
"The argument in `[...]` at the input, without the brackets; `nothing` when there is none."
function _tex_getOptionalArgument(
    ld::PL_local_data, fd::input, flags::Int, size::Int
)::Union{Nothing, Vector{UInt8}}
    c = _tex_mygetc(fd)
    sz = size

    if c == Int('[')
        nesting = 1
        buf = UInt8[]
        while true
            c = _tex_mygetc(fd)
            cls = _tex_CharType(c)
            if cls == _TEX_CM
                push!(buf, c % UInt8)
                continue
            elseif cls == _TEX_BG
                nesting += 1
            elseif cls == _TEX_EG
                nesting -= 1
            elseif cls == _TEX_EF
                _tex_error(
                    ld, TEX_ERR_UNEXPECTED_EOF, _tex_texfile(ld), _tex_texline(ld)
                )
            elseif c == Int('[')
                nesting += 1
            elseif c == Int(']')
                nesting -= 1
            end

            (c != Int(']') || nesting > 0) || break
            sz -= 1
            if sz < 0
                _tex(ld).texarg = _tex_string(buf[1:min(length(buf), size - 1)])
                _tex_error(
                    ld, TEX_ERR_RUNAWAY_ARGUMENT, _tex_texfile(ld), _tex_texline(ld)
                )
            end
            push!(buf, c % UInt8)
        end
        return buf
    else
        _tex_myungetc(c, fd)
    end

    return nothing
end

# PORT: tex.c getDimension as _tex_getDimension
# DIVERGES: a first byte that is no group, command or digit is consumed and the answer is the empty string.
"A dimension: a group, a command, or digits and dots with a unit of two letters."
function _tex_getDimension(
    ld::PL_local_data, fd::input, flags::Int, size::Int
)::Vector{UInt8}
    c = _tex_mygetc(fd)

    if (flags & TEX_F_NOSKIPBLANK) == 0
        while _tex_isspace(c)
            c = _tex_mygetc(fd)
        end
    end

    if _tex_isbegingroup(c)
        _tex_myungetc(c, fd)
        return _tex_getArgument(ld, fd, flags, size)
    end
    s = UInt8[]
    if _tex_iscommand(c)
        push!(s, c % UInt8)
        append!(s, codeunits(_tex_getCommand(ld, fd, size - 1)))
    elseif _tex_isdigit(c)
        while true
            push!(s, c % UInt8)
            c = _tex_mygetc(fd)
            (_tex_isdigit(c) || c == Int('.')) || break
        end
        if _tex_isalnum(c)
            push!(s, c % UInt8)
            c = _tex_mygetc(fd)
        end
        if _tex_isalnum(c)
            push!(s, c % UInt8)
            return s
        end
        _tex_error(ld, TEX_ERR_BAD_DIM, _tex_texfile(ld), _tex_texline(ld))
    end
    return s
end

# PORT: tex.c parseCommand as _tex_parseCommand
# `name` is the command with its `\`.
"Read the arguments of the command `name` and hand it to its function, or to `func`."
function _tex_parseCommand(
    ld::PL_local_data, fd::input, name::Vector{UInt8}, func::F, ctx::C
)::Nothing where {F, C}
    bare = name[2:end]                              # skip \
    cmd = _tex_lookupCommand(ld, bare)
    flags = 0

    if cmd === nothing
        # Commands starting with '_' are produced by the C-side tokeniser when the .tex stream contains an
        # underscore-prefixed identifier after a backslash; latex2html.pl renders them as literal text.
        if isempty(bare) || bare[1] != UInt8('_')
            Sdprintf(
                Serror(ld)::IOSTREAM, "[WARNING: Unknown command: %s]\n", String(copy(name))
            )
        end
        cmd = _tex_newCommand(ld, bare)
    end

    gflags = 0

    cname = codeunits(cmd.name)
    if length(cname) == 1 && !_tex_isalnum(Int(cname[1]))
        flags |= TEX_F_NOSKIPBLANK
    end

    c = _tex_mygetc(fd)
    arguments = Vector{Union{Nothing, String}}(nothing, cmd.arg_count)

    if (flags & TEX_F_NOSKIPBLANK) == 0
        while _tex_isspace(c)
            c = _tex_mygetc(fd)
        end
    end

    if (cmd.flags & TEX_CMD_MODIFY) != 0 && c == Int('*')   # \section* (modified)
        gflags |= TEX_CMD_MODIFY
        c = _tex_mygetc(fd)
        if (flags & TEX_F_NOSKIPBLANK) == 0
            while _tex_isspace(c)
                c = _tex_mygetc(fd)
            end
        end
    end
    _tex_myungetc(c, fd)

    for n in 1:length(arguments)                    # process the arguments
        aflags = cmd.arguments[n].flags
        if (aflags & TEX_CA_OPTIONAL) != 0
            abuf = _tex_getOptionalArgument(ld, fd, flags, TEX_MAXARG)
            abuf === nothing || (arguments[n] = _tex_string(abuf))
        elseif (aflags & TEX_CA_DIM) != 0
            arguments[n] = _tex_string(_tex_getDimension(ld, fd, flags, TEX_MAXARG))
        else
            arguments[n] = _tex_string(_tex_getArgument(ld, fd, flags, TEX_MAXARG))
        end
    end

    g = tex_command(cmd, gflags, arguments)

    if cmd._function != TEXF_NONE
        _tex_call_command(ld, cmd._function, g, fd, func, ctx)
    else
        t = _tex_new_token(TEX_TOK_CMD)
        t.cmd = g
        func(ld, t, ctx)
    end
    return nothing
end

#*******************************
#*       ACTIVE FUNCTIONS      *
#*******************************

# Handle verbatim environment

# PORT: tex.c env_verbatim as _tex_env_verbatim
function _tex_env_verbatim(
    ld::PL_local_data, e::environment, fd::input, func::F, ctx::C
)::Nothing where {F, C}
    finis = Vector{UInt8}(codeunits(string("\\end{", e.environment.name, "}")))
    el = min(length(finis), TEX_MAXCMD - 1)          # snprintf
    left = TEX_MAXVERBATIM - 1
    buf = UInt8[]

    while true
        left -= 1
        left == 0 && _tex_error(
            ld, TEX_ERR_VERBATIM_TOO_LONG, _tex_texfile(ld), _tex_texline(ld)
        )
        push!(buf, _tex_mygetc(fd) % UInt8)

        n = length(buf) - el
        if n >= 0 && buf[n + 1] == UInt8('\\') &&
            view(buf, (n + 1):length(buf)) == view(finis, 1:el)
            resize!(buf, n)
            t = _tex_new_token(TEX_TOK_VERBATIM)
            t.context = e.environment.name
            t.string = _tex_string(buf)
            func(ld, t, ctx)
            return nothing
        end
    end
end

# PORT: tex.c env_normal as _tex_env_normal
function _tex_env_normal(
    ld::PL_local_data, e::environment, fd::input, func::F, ctx::C
)::Nothing where {F, C}
    t = _tex_new_token(TEX_TOK_BEGIN_ENV)
    t.env = e
    func(ld, t, ctx)
    return nothing
end

# PORT: tex.c cmd_normal as _tex_cmd_normal
function _tex_cmd_normal(
    ld::PL_local_data, g::tex_command, fd::input, func::F, ctx::C
)::Nothing where {F, C}
    t = _tex_new_token(TEX_TOK_CMD)
    t.cmd = g
    func(ld, t, ctx)
    return nothing
end

# handle \begin command

# PORT: tex.c cmd_begin as _tex_cmd_begin
function _tex_cmd_begin(
    ld::PL_local_data, g::tex_command, fd::input, func::F, ctx::C
)::Nothing where {F, C}
    eflags = 0
    ename = _tex_cstr(_tex_getArgument(ld, fd, 0, TEX_MAXCMD))
    enl = length(ename)

    # DIVERGES: bounds check of the Julia array. Pinned by row t32 of test/library/test_s13tex4_swipl.pl (not run).
    if enl > 0 && ename[enl] == UInt8('*')          # check for modified env
        ename = ename[1:(enl - 1)]
        eflags |= TEX_CMD_MODIFY
    end

    # find the environment
    env = _tex_lookupEnvironment(ld, ename)
    if env === nothing
        Sdprintf(
            Serror(ld)::IOSTREAM, "WARNING: undefined environment: %s\n",
            String(copy(ename))
        )
        env = _tex_newEnvironment(ld, ename)
    end

    args = Vector{Union{Nothing, String}}(nothing, env.arg_count)
    for n in 1:length(args)                         # process the arguments
        if (env.arguments[n].flags & TEX_CA_OPTIONAL) != 0
            abuf = _tex_getOptionalArgument(ld, fd, 0, TEX_MAXARG)
            abuf === nothing || (args[n] = _tex_string(abuf))
        else
            args[n] = _tex_string(_tex_getArgument(ld, fd, 0, TEX_MAXARG))
        end
    end
    e = environment(env, eflags, args)

    if env._function != TEXF_NONE
        _tex_call_environment(ld, env._function, e, fd, func, ctx)
    else
        t = _tex_new_token(TEX_TOK_BEGIN_ENV)
        t.env = e
        func(ld, t, ctx)
    end
    return nothing
end

# PORT: tex.c cmd_end as _tex_cmd_end
# DIVERGES: a command without arguments ends an environment with no name (`string` is `nothing`).
function _tex_cmd_end(
    ld::PL_local_data, g::tex_command, fd::input, func::F, ctx::C
)::Nothing where {F, C}
    t = _tex_new_token(TEX_TOK_END_ENV)
    t.string = isempty(g.arguments) ? nothing : g.arguments[1]  # name of the environment
    func(ld, t, ctx)
    return nothing
end

# handle \verb command

# PORT: tex.c cmd_verb as _tex_cmd_verb
function _tex_cmd_verb(
    ld::PL_local_data, g::tex_command, fd::input, func::F, ctx::C
)::Nothing where {F, C}
    buf = UInt8[]
    delim = _tex_mygetc(fd)
    c = _tex_mygetc(fd)
    ds = UInt8[delim % UInt8]

    while c != delim && c != _TEX_EOF
        push!(buf, c % UInt8)
        c = _tex_mygetc(fd)
    end
    c == _TEX_EOF &&
        _tex_error(ld, TEX_ERR_UNEXPECTED_EOF, _tex_texfile(ld), _tex_texline(ld))

    t = _tex_new_token(TEX_TOK_VERB)
    t.context = _tex_string(ds)
    t.string = _tex_string(buf)
    func(ld, t, ctx)
    return nothing
end

# ORIGINAL (S13TEX2A): the `(CmdDescr)`/`(Command)` view of an environment (file header, 2).
function _tex_as_command(e::environment)::tex_command
    d = e.environment
    cmd = cmd_descr(
        d.name, d.flags, d.arguments, d.arg_count, 0, 0, d._function, d.fname, nothing
    )
    return tex_command(cmd, e.flags, e.arguments)
end

# ORIGINAL (S13TEX2A): the `(Environment)` view of a command (file header, 2).
function _tex_as_environment(g::tex_command)::environment
    d = g.command
    env = env_descr(
        d.name, d.flags, d.arguments, d.arg_count, d._function, d.fname, nothing
    )
    return environment(env, g.flags, g.arguments)
end

# ORIGINAL (S13TEX2A): `(*cmd->function)(&g, fd, func, ctx)` on the codes of `TEXF_*` (tex_types.jl).
function _tex_call_command(
    ld::PL_local_data, code::Int, g::tex_command, fd::input, func::F, ctx::C
)::Nothing where {F, C}
    if code == TEXF_CMD_VERB
        _tex_cmd_verb(ld, g, fd, func, ctx)
    elseif code == TEXF_CMD_BEGIN
        _tex_cmd_begin(ld, g, fd, func, ctx)
    elseif code == TEXF_CMD_END
        _tex_cmd_end(ld, g, fd, func, ctx)
    elseif code == TEXF_CMD_NORMAL
        _tex_cmd_normal(ld, g, fd, func, ctx)
    elseif code == TEXF_CMD_PROLOG
        _tex_cmd_prolog(ld, g, fd, func, ctx)
    elseif code == TEXF_ENV_VERBATIM
        _tex_env_verbatim(ld, _tex_as_environment(g), fd, func, ctx)
    elseif code == TEXF_ENV_NORMAL
        _tex_env_normal(ld, _tex_as_environment(g), fd, func, ctx)
    end
    return nothing
end

# ORIGINAL (S13TEX2A): `(*env->function)(&e, fd, func, ctx)`.
function _tex_call_environment(
    ld::PL_local_data, code::Int, e::environment, fd::input, func::F, ctx::C
)::Nothing where {F, C}
    if code == TEXF_ENV_VERBATIM
        _tex_env_verbatim(ld, e, fd, func, ctx)
    elseif code == TEXF_ENV_NORMAL
        _tex_env_normal(ld, e, fd, func, ctx)
    else
        _tex_call_command(ld, code, _tex_as_command(e), fd, func, ctx)
    end
    return nothing
end

# PORT: tex.c parseMath as _tex_parseMath
function _tex_parseMath(
    ld::PL_local_data, fd::input, func::F, ctx::C
)::Nothing where {F, C}
    c = _tex_mygetc(fd)
    buf = UInt8[]
    nesting = 0
    left = TEX_MAXMATH - 1

    if _tex_CharType(c) == _TEX_MM                  # $$
        t = _tex_new_token(TEX_TOK_MATH_ENV)
    else
        t = _tex_new_token(TEX_TOK_MATH)
        _tex_myungetc(c, fd)
    end

    while true
        c = _tex_mygetc(fd)
        cls = _tex_CharType(c)
        if cls == _TEX_BG
            nesting += 1
        elseif cls == _TEX_EG
            nesting -= 1
        elseif cls == _TEX_SP
            while _tex_isspace(c)
                c = _tex_mygetc(fd)
            end
            _tex_myungetc(c, fd)
            c = Int(' ')
        elseif cls == _TEX_EF
            _tex_error(ld, TEX_ERR_UNEXPECTED_EOF, _tex_texfile(ld), _tex_texline(ld))
        end

        (c != Int('$') || nesting > 0) || break
        left -= 1
        if left < 0
            _tex(ld).texarg = _tex_string(buf)
            _tex_error(ld, TEX_ERR_RUNAWAY_MATH, _tex_texfile(ld), _tex_texline(ld))
        end
        push!(buf, c % UInt8)
    end

    if t.type == TEX_TOK_MATH_ENV
        c = _tex_mygetc(fd)
        c != Int('$') && _tex_error(
            ld, TEX_ERR_BAD_MATH_ENV_CLOSURE, _tex_texfile(ld), _tex_texline(ld)
        )
    end

    t.string = _tex_string(buf)
    func(ld, t, ctx)
    return nothing
end

# PORT: tex.c parseTeX as _tex_parseTeX
"Hand the tokens of `fd` to `func`, the last one `TEX_TOK_EOF`."
function _tex_parseTeX(ld::PL_local_data, fd::input, func::F, ctx::C)::Nothing where {F, C}
    c = _tex_mygetc(fd)

    while true
        cls = _tex_CharType(c)
        if cls == _TEX_SP                           # blank space
            lines = 0
            while true
                c == Int('\n') && (lines += 1)
                c = _tex_mygetc(fd)
                _tex_isspace(c) || break
            end
            type = if lines >= 2
                TEX_TOK_PAR
            elseif lines == 1
                TEX_TOK_LINE
            else
                TEX_TOK_SPACE
            end
            func(ld, _tex_new_token(type), ctx)
        elseif cls == _TEX_BG || cls == _TEX_EG     # { }
            t = _tex_new_token(cls == _TEX_BG ? TEX_TOK_BEGIN_GROUP : TEX_TOK_END_GROUP)
            t.string = _tex_string(UInt8[c % UInt8])
            func(ld, t, ctx)
            c = _tex_mygetc(fd)
        elseif cls == _TEX_CM                       # \command
            buf = UInt8[c % UInt8]
            append!(buf, codeunits(_tex_getCommand(ld, fd, TEX_MAXCMD - 1)))
            _tex_parseCommand(ld, fd, _tex_cstr(buf), func, ctx)
            c = _tex_mygetc(fd)
        elseif cls == _TEX_MM
            _tex_parseMath(ld, fd, func, ctx)
            c = _tex_mygetc(fd)
        elseif cls == _TEX_SC                       # % comment
            while true
                c = _tex_mygetc(fd)
                (c != _TEX_EOF && c != Int('\n')) || break
            end
            while _tex_isspace(c)
                c = _tex_mygetc(fd)
            end
        elseif cls == _TEX_EF                       # end-of-file
            func(ld, _tex_new_token(TEX_TOK_EOF), ctx)
            return nothing
        elseif cls == _TEX_TD || cls == _TEX_NB || cls == _TEX_BQ || cls == _TEX_SQ
            # Quotes are translated into HTML entities.  As such they do not take part in the regeneration of the
            # spaces between words and we must preserve the spaces around them.
            t = _tex_new_token(
                cls == _TEX_BQ || cls == _TEX_SQ ? TEX_TOK_NOSPACEWORD : TEX_TOK_WORD
            )
            t.string = _tex_string(UInt8[c % UInt8])
            func(ld, t, ctx)
            c = _tex_mygetc(fd)
        else                                        # default: begin a word
            buf = UInt8[]
            while true
                push!(buf, c % UInt8)
                @assert length(buf) < TEX_MAXWORD
                c = _tex_mygetc(fd)
                if _tex_CharType(c) == _TEX_SQ
                    c2 = _tex_mygetc(fd)
                    _tex_myungetc(c2, fd)
                    _tex_isalnum(c2) || break
                end
                _tex_wbreak(c) && break
            end
            t = _tex_new_token(TEX_TOK_WORD)
            word = _tex_string(buf)
            t.string = word == "[]" ? "\\[]" : word
            func(ld, t, ctx)
        end
    end
end

#*******************************
#*           MAIN LOOP          *
#*******************************

# PORT: tex.c parseTeXFile as _tex_parseTeXFile
# DIVERGES: the `errno` text is read after the open has returned.
"Parse the file `file`; `false` when it cannot be opened."
function _tex_parseTeXFile(
    ld::PL_local_data, file::String, func::F, ctx::C
)::Bool where {F, C}
    fd = _tex_openInputFile(ld, file)
    if fd === nothing
        Sdprintf(Serror(ld)::IOSTREAM, "Can't open %s: %s", file, Libc.strerror())
        return false
    end
    _tex_parseTeX(ld, fd, func, ctx)

    _tex_closeInput(ld, fd)

    return true
end
