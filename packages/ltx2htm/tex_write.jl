# UPSTREAM: swipl-devel packages/ltx2htm/tex.c @ b98007b75290
# CLASS: code
# COPYRIGHT: Copyright (c)  1997-2023, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/ltx2htm/tex.c C port (Phase 1), the writer: the file is at the pin, ported in pieces
#
# S13TEX3: the writer of tex.c (:1496-1759 output, nl, put_token; :1907-2058 put_tex_token/1; :2379-2482 the switches and
# the output file; :2540-2766 the HTML writer). The records and statics are tex_types.jl, the command tables
# tex_read.jl. `install_tex` (tex.c:2799), which registers the predicates and sets `ppctx`, is tex_install.jl.
#
# DIVERGES (file-wide):
#   1. The functions that read the statics take `ld`; the writer's `FILE *` is `ppcontext.fd`, `nothing` for `stdout`.
#   2. A C `printf` of a NULL `char *` writes `(null)`: `_tex_str` gives the same text.

# PORT: tex.c VERB_NORMAL as TEX_VERB_NORMAL
const TEX_VERB_NORMAL = 0
# PORT: tex.c VERB_VERBATIM as TEX_VERB_VERBATIM
const TEX_VERB_VERBATIM = 1

# PORT: tex.c tok_names as _TEX_TOK_NAMES
# The names and their order are those of `tok_names`.
const _TEX_TOK_NAMES = (
    "CMD", "BG", "EG", "BE", "EE", "VERB", "VERBATIM", "\$", "\$\$", "PAR", "W", "S", "L",
    "EOF"
)

# ORIGINAL (S13TEX3): `%s` of a C string that may be NULL (file header, 2).
@inline _tex_str(s::Union{Nothing, String})::String = s === nothing ? "(null)" : s

# ORIGINAL (S13TEX3): C `putc(c, pp->fd)`.
function _tex_putc(pp::ppcontext, c::UInt8)::Nothing
    fd = pp.fd
    if fd === nothing
        write(_std_io(Base.stdout, 1), c)
    else
        write(fd, c)
    end
    return nothing
end

# ORIGINAL (S13TEX3): C `fputs(s, pp->fd)`.
function _tex_fputs(pp::ppcontext, s::String)::Nothing
    for c in codeunits(s)
        _tex_putc(pp, c)
    end
    return nothing
end

# PORT: tex.c output as _tex_output
# DIVERGES: the caller formats the text; `output` cuts it as `vsnprintf` into `buf[MAXOUTPUT]` and stops at a NUL.
"Write `text` to the output of `pp`, folding white space unless `pp.verbatim` is set (tex.c `output`)."
function _tex_output(pp::ppcontext, text::String)::Nothing
    buf = codeunits(text)
    for i in 1:min(length(buf), TEX_MAXOUTPUT - 1)
        c = buf[i]
        c == TEX_EOS && return nothing
        if pp.verbatim != TEX_VERB_NORMAL
            if c == UInt8('\n')
                _tex_putc(pp, c)
                pp.line_pos = 0
                pp.spaces += 1
            elseif c == UInt8('\t')
                _tex_putc(pp, c)
                pp.line_pos |= 0x7
                pp.line_pos += 1
                pp.spaces += 1
            elseif c == UInt8(' ')
                pp.spaces += 1
                _tex_putc(pp, c)
                pp.line_pos += 1
            else
                pp.spaces = 0
                if pp.verbatim == TEX_VERB_PRE
                    if c == UInt8('<')
                        _tex_fputs(pp, "&lt;")
                    elseif c == UInt8('>')
                        _tex_fputs(pp, "&gt;")
                    elseif c == UInt8('&')
                        _tex_fputs(pp, "&amp;")
                    else
                        _tex_putc(pp, c)
                    end
                else
                    _tex_putc(pp, c)
                end
                pp.line_pos += 1
            end
        else
            if c == UInt8('\n')
                pp.newlines += 1
                pp.newlines <= 2 && _tex_putc(pp, c)
                pp.line_pos = 0
                pp.spaces = 1
            elseif c == UInt8('\t') || c == UInt8(' ')
                pp.newlines = 0
                pp.spaces += 1
                if pp.spaces <= 1
                    _tex_putc(pp, UInt8(' '))
                    pp.line_pos += 1
                end
            else
                pp.newlines = 0
                pp.spaces = 0
                _tex_putc(pp, c)
                pp.line_pos += 1
            end
        end
    end
    return nothing
end

# PORT: tex.c nl as _tex_nl
"Start a new line at the left margin."
function _tex_nl(pp::ppcontext)::Nothing
    spaces = rem(pp.left_margin, 8)
    tabs = div(pp.left_margin, 8)
    _tex_output(pp, "\n")
    for _ in 1:tabs
        _tex_output(pp, "\t")
    end
    for _ in 1:spaces
        _tex_output(pp, " ")
    end
    return nothing
end

# PORT: tex.c outputBlank as _tex_outputBlank
"Write the blank the previous token asks for."
function _tex_outputBlank(pp::ppcontext)::Nothing
    if pp.last_type == TEX_TOK_SPACE
        pp.newlines == 0 && _tex_output(pp, " ")
    elseif pp.last_type == TEX_TOK_LINE
        pp.newlines < 1 && _tex_output(pp, "\n")
    end
    return nothing
end

# ORIGINAL (S13TEX3): tex.c's `while(pp->newlines < n) output(pp, "\n");`.
function _tex_newlines(pp::ppcontext, n::Int)::Nothing
    while pp.newlines < n
        _tex_output(pp, "\n")
    end
    return nothing
end

# ORIGINAL (S13TEX3): the word of `put_token` and `put_html_token`: the blank before it, and the line break at the right
# margin when the input had a blank there. The text itself is written by the caller.
function _tex_before_word(pp::ppcontext, word::String)::Nothing
    pp.last_type == TEX_TOK_LINE && (pp.last_type = TEX_TOK_SPACE)
    pendingblank = pp.last_type == TEX_TOK_SPACE
    _tex_outputBlank(pp)                                    # as space!
    if pendingblank && ncodeunits(word) + pp.line_pos > pp.right_margin
        _tex_nl(pp)                                         # no blanks in input: concatenate!
    end
    return nothing
end

# PORT: tex.c put_token as _tex_put_token
# DIVERGES: the `void *ctx` is the `ppcontext`. Unlike upstream, the line counts of an undeclared `begin` or `end` are 0,
# an argument a command has no slot for is NULL, and the debug name of a type past `tok_names` is `[(null)]`.
"Write the token `t` as TeX source (tex.c `put_token`)."
function _tex_put_token(ld::PL_local_data, t::tex_token, pp::ppcontext)::Nothing
    st = _tex(ld)
    if st.CMD_BEGIN === nothing
        st.CMD_BEGIN = _tex_lookupCommand(ld, Vector{UInt8}("begin"))
        st.CMD_END = _tex_lookupCommand(ld, Vector{UInt8}("end"))
    end
    cmd_begin = st.CMD_BEGIN
    cmd_end = st.CMD_END
    begin_pre = cmd_begin === nothing ? 0 : cmd_begin.pre_lines
    begin_post = cmd_begin === nothing ? 0 : cmd_begin.post_lines
    if st.debuglevel >= 1
        name = t.type < length(_TEX_TOK_NAMES) ? _TEX_TOK_NAMES[t.type + 1] : "(null)"
        _tex_output(pp, string("[", name, "]"))
    end

    if t.type == TEX_TOK_CMD
        g = t.cmd::tex_command
        d = g.command
        args_printed = 0
        _tex_outputBlank(pp)
        if d.pre_lines == TEX_PRE_COMMENT
            _tex_output(pp, "%\n")
        else
            _tex_newlines(pp, d.pre_lines)
        end
        _tex_output(pp, string("\\", d.name))
        g.flags & TEX_CMD_MODIFY != 0 && _tex_output(pp, "*")
        for n in 1:(d.arg_count)
            value = n <= length(g.arguments) ? g.arguments[n] : nothing
            if d.arguments[n].flags & TEX_CA_OPTIONAL != 0
                if value !== nothing
                    _tex_output(pp, string("[", value, "]"))
                    args_printed += 1
                end
            else
                _tex_output(pp, string("{", _tex_str(value), "}"))
                args_printed += 1
            end
        end
        if args_printed == 0 && !isempty(d.name)
            _tex_isalnum(Int(codeunit(d.name, ncodeunits(d.name)))) && _tex_output(pp, " ")
        end
        _tex_newlines(pp, d.post_lines)
    elseif t.type == TEX_TOK_BEGIN_ENV
        e = t.env::environment
        d = e.environment
        _tex_outputBlank(pp)
        _tex_newlines(pp, begin_pre)
        _tex_output(pp, string("\\begin{", d.name))
        e.flags & TEX_CMD_MODIFY != 0 && _tex_output(pp, "*")
        _tex_output(pp, "}")
        for n in 1:(d.arg_count)
            value = n <= length(e.arguments) ? e.arguments[n] : nothing
            if d.arguments[n].flags & TEX_CA_OPTIONAL != 0
                value === nothing || _tex_output(pp, string("[", value, "]"))
            else
                _tex_output(pp, string("{", _tex_str(value), "}"))
            end
        end
        _tex_newlines(pp, begin_post)
    elseif t.type == TEX_TOK_END_ENV
        _tex_outputBlank(pp)
        _tex_newlines(pp, cmd_end === nothing ? 0 : cmd_end.pre_lines)
        _tex_output(pp, string("\\begin{", _tex_str(t.string), "}"))
        _tex_newlines(pp, cmd_end === nothing ? 0 : cmd_end.post_lines)
    elseif t.type == TEX_TOK_BEGIN_GROUP
        _tex_outputBlank(pp)
        _tex_output(pp, "{")
    elseif t.type == TEX_TOK_END_GROUP
        _tex_outputBlank(pp)
        _tex_output(pp, "}")
    elseif t.type == TEX_TOK_MATH
        _tex_outputBlank(pp)
        _tex_output(pp, string("\$", _tex_str(t.string), "\$"))
    elseif t.type == TEX_TOK_MATH_ENV
        _tex_outputBlank(pp)
        _tex_output(pp, string("\$\$", _tex_str(t.string), "\$\$"))
    elseif t.type == TEX_TOK_VERB
        _tex_outputBlank(pp)
        pp.verbatim = TEX_VERB_VERBATIM
        delim = _tex_str(t.context)
        _tex_output(pp, string("\\verb", delim, _tex_str(t.string), delim))
        pp.verbatim = TEX_VERB_NORMAL
    elseif t.type == TEX_TOK_VERBATIM
        _tex_newlines(pp, begin_pre)
        _tex_output(pp, string("\\begin{", _tex_str(t.context), "}"))
        pp.verbatim = TEX_VERB_VERBATIM
        _tex_output(pp, _tex_str(t.string))
        pp.verbatim = TEX_VERB_NORMAL
        _tex_output(pp, string("\\end{", _tex_str(t.context), "}"))
        _tex_newlines(pp, begin_post)
    elseif t.type == TEX_TOK_PAR
        _tex_output(pp, "\n\n")
    elseif t.type == TEX_TOK_WORD || t.type == TEX_TOK_NOSPACEWORD
        word = _tex_str(t.string)
        _tex_before_word(pp, word)
        _tex_output(pp, word)
    elseif t.type == TEX_TOK_LINE || t.type == TEX_TOK_SPACE
    elseif t.type == TEX_TOK_EOF
        _tex_output(pp, "\n")
    else
        @assert false "put_token: token type $(t.type)"
    end

    pp.last_type = t.type
    return nothing
end

#*******************************
#*        PROLOG TOKENS        *
#*******************************

# ORIGINAL (S13TEX3): a token with no type yet (the C's uninitialised `token t` with `t.type = -1`).
_tex_no_token()::tex_token = tex_token(-1, 0, 0, nothing, nothing, nothing, nothing)

# ORIGINAL (S13TEX3): `PL_get_chars` as the C string it gives, or `nothing`.
function _tex_get_string(
    ld::PL_local_data{T}, t::term_t, flags::UInt32
)::Union{Nothing, String} where {T}
    s = PL_get_chars(ld, t, flags)
    s === nothing && return nothing
    return String(copy(_tex_cstr(s)))
end

# ORIGINAL (S13TEX3): the `lookupCommand` or warn and `newCommand` of tex.c `pl_put_tex_token`.
function _tex_token_command(ld::PL_local_data, name::Vector{UInt8})::cmd_descr
    d = _tex_lookupCommand(ld, name)
    d === nothing || return d
    Sdprintf(Serror(ld)::IOSTREAM, "[WARNING: Undefined command: %s]\n", String(copy(name)))
    return _tex_newCommand(ld, name)
end

# ORIGINAL (S13TEX3): the same for an environment.
function _tex_token_environment(ld::PL_local_data, name::Vector{UInt8})::env_descr
    d = _tex_lookupEnvironment(ld, name)
    d === nothing || return d
    Sdprintf(
        Serror(ld)::IOSTREAM, "[WARNING: Undefined environment: %s]\n", String(copy(name))
    )
    return _tex_newEnvironment(ld, name)
end

# ORIGINAL (S13TEX3): the `\/2`, `\/3`, `env/2` and `env/3` branch of tex.c `pl_put_tex_token`, `ismod` for the arity 3
# forms. A name that is not an atom leaves the token without a type.
# DIVERGES: unlike upstream, the type is set only once the name is read.
function _tex_token_with_arguments!(
    ld::PL_local_data{T}, t::tex_token, term::term_t, isenv::Bool, ismod::Bool
)::Nothing where {T}
    arg = PL_new_term_ref(ld)
    alist = PL_new_term_ref(ld)
    flags = 0
    if ismod
        _PL_get_arg(ld, 2, term, arg)
        a = PL_get_atom(ld, arg)
        a !== nothing && _sym_is(a, :*) && (flags |= TEX_CMD_MODIFY)
        _PL_get_arg(ld, 3, term, alist)
    else
        _PL_get_arg(ld, 2, term, alist)
    end
    _PL_get_arg(ld, 1, term, arg)
    cname = PL_get_atom_chars(ld, arg)
    cname === nothing && return nothing
    name = _tex_cstr(cname)
    if isenv
        e = _tex_token_environment(ld, name)
        args = _tex_token_arguments(ld, alist, e.arg_count)
        t.type = TEX_TOK_BEGIN_ENV
        t.env = environment(e, flags, args)
    else
        g = _tex_token_command(ld, name)
        args = _tex_token_arguments(ld, alist, g.arg_count)
        t.type = TEX_TOK_CMD
        t.cmd = tex_command(g, flags, args)
    end
    return nothing
end

# ORIGINAL (S13TEX3): the argument loop of that branch: `Name(Value)` for each argument of the declaration.
function _tex_token_arguments(
    ld::PL_local_data{T}, alist::term_t, argn::Int
)::Vector{Union{Nothing, String}} where {T}
    args = Vector{Union{Nothing, String}}(nothing, argn)
    arg = PL_new_term_ref(ld)
    a2 = PL_new_term_ref(ld)
    for n in 1:argn
        if PL_get_list(ld, alist, arg, alist) && PL_get_arg(ld, 1, arg, a2)
            args[n] = _tex_get_string(ld, a2, CVT_ATOMIC)
        end
    end
    return args
end

# PORT: tex.c pl_put_tex_token as pl_put_tex_token1_va
"`put_tex_token(+Token)`: write a token of the TeX parser as TeX source."
function pl_put_tex_token1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    st = _tex(ld)
    term = PL__t0
    t = _tex_no_token()
    atom = PL_get_atom(ld, term)
    if atom !== nothing
        if _sym_is(atom, Symbol("\\{"))
            t.type = TEX_TOK_BEGIN_GROUP
            t.string = "{"
        elseif _sym_is(atom, Symbol("\\}"))
            t.type = TEX_TOK_END_GROUP
            t.string = "}"
        elseif _sym_is(atom, Symbol(" "))
            t.type = TEX_TOK_SPACE
            t.string = " "
        elseif _sym_is(atom, Symbol("\n"))
            t.type = TEX_TOK_LINE
            t.string = "\n"
        else
            if st.put_tex_last_is_word                      # regenerate the space tokens
                t.type = TEX_TOK_SPACE
                t.string = " "
                _tex_put_token(ld, t, st.ppctx)
            else
                st.put_tex_last_is_word = true
            end
            t.type = TEX_TOK_WORD
            t.string = String(copy(_tex_cstr(PL_atom_chars(ld, atom))))
        end
    else
        f = PL_get_functor(ld, term)
        if f !== nothing
            name, arity = f
            arg = PL_new_term_ref(ld)
            if arity == 2 && (_sym_is(name, :verb) || _sym_is(name, :verbatim))
                if PL_get_arg(ld, 1, term, arg)
                    context = _tex_get_string(ld, arg, CVT_ATOMIC)
                    if context !== nothing
                        t.context = context
                        if PL_get_arg(ld, 2, term, arg)
                            s = _tex_get_string(ld, arg, CVT_ATOMIC)
                            if s !== nothing
                                t.string = s
                                t.type =
                                    _sym_is(name, :verb) ? TEX_TOK_VERB :
                                    TEX_TOK_VERBATIM
                            end
                        end
                    end
                end
            elseif arity == 1 && _sym_is(name, Symbol("\\"))
                if PL_get_arg(ld, 1, term, arg)
                    cname = PL_get_chars(ld, arg, CVT_ATOMIC)
                    if cname !== nothing
                        g = _tex_token_command(ld, _tex_cstr(cname))
                        t.type = TEX_TOK_CMD
                        t.cmd = tex_command(g, 0, Union{Nothing, String}[])
                    end
                end
            elseif (arity == 2 || arity == 3) &&
                (_sym_is(name, Symbol("\\")) || _sym_is(name, :env))
                _tex_token_with_arguments!(ld, t, term, _sym_is(name, :env), arity == 3)
            elseif arity == 1 &&
                (_sym_is(name, Symbol("\$")) || _sym_is(name, Symbol("\$\$")))
                if PL_get_arg(ld, 1, term, arg)
                    s = _tex_get_string(ld, arg, CVT_ATOMIC)
                    if s !== nothing
                        t.type =
                            _sym_is(name, Symbol("\$")) ? TEX_TOK_MATH :
                            TEX_TOK_MATH_ENV
                        t.string = s
                    end
                end
            end
        end
    end

    t.type != TEX_TOK_WORD && (st.put_tex_last_is_word = false)

    if t.type >= 0
        _tex_put_token(ld, t, st.ppctx)
        return FTRUE
    end

    PL_warning(gd, ld, "put_tex_token/1: instantiation error")
    return FFALSE
end
# (PL_register_foreign("put_tex_token", 1, pl_put_tex_token, 0))

#*******************************
#*   SWITCHES AND THE OUTPUT   *
#*******************************

# PORT: tex.c pl_tex_emit_spaces as pl_tex_emit_spaces2_va
"`tex_emit_spaces(-Old, +New)`: the switch that makes tex_tokens/2 give the blank space tokens."
function pl_tex_emit_spaces2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    st = _tex(ld)
    old = mk_sym(T, st.emit_space != 0 ? Symbol("true") : Symbol("false"))
    if PL_unify_atom(ld, PL__t0, old)
        a = PL_get_atom(ld, PL__t0 + 1)
        if a !== nothing
            st.emit_space = _sym_is(a, Symbol("true")) ? 1 : 0
            return FTRUE
        end
    end
    return FFALSE
end
# (PL_register_foreign("tex_emit_spaces", 2, pl_tex_emit_spaces, 0))

# PORT: tex.c pl_tex_debug as pl_tex_debug2_va
"`tex_debug(-Old, +New)`: the debug level."
function pl_tex_debug2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    st = _tex(ld)
    PL_unify_integer(ld, PL__t0, st.debuglevel) || return FFALSE
    level = PL_get_integer(ld, PL__t0 + 1)
    level === nothing && return FFALSE
    st.debuglevel = level
    return FTRUE
end
# (PL_register_foreign("tex_debug", 2, pl_tex_debug, 0))

# PORT: tex.c pl_tex_tell as pl_tex_tell1_va
"`tex_tell(+File)`: write the tokens put from now on to `File`, `-` for standard output."
function pl_tex_tell1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    name = _tex_get_string(ld, PL__t0, CVT_ALL)
    name === nothing && return FFALSE
    fd::Union{Nothing, IOStream} = nothing                  # streq(name, "-") ? stdout
    if name != "-"
        try
            fd = open(name, "w")
        catch err
            err isa SystemError || rethrow()                # fopen() gives NULL
            return FFALSE
        end
    end
    pp = _tex(ld).ppctx                                     # separate predicate?
    pp.envnesting = 0
    pp.last_type = TEX_TOK_EOF
    pp.line_pos = 0
    pp.newlines = 0
    pp.spaces = 0
    pp.verbatim = TEX_VERB_NORMAL
    pp.left_margin = 0
    pp.right_margin = 72
    pp.fd = fd
    return FTRUE
end
# (PL_register_foreign("tex_tell", 1, pl_tex_tell, 0))

# PORT: tex.c pl_tex_told as pl_tex_told0_va
"`tex_told`: flush and close the output file; standard output takes over."
function pl_tex_told0_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    pp = _tex(ld).ppctx
    fd = pp.fd
    if fd === nothing
        flush(_std_io(Base.stdout, 1))
    else
        close(fd)
    end
    pp.fd = nothing
    return FTRUE
end
# (PL_register_foreign("tex_told", 0, pl_tex_told, 0))

#*******************************
#*         HTML OUTPUT         *
#*******************************

# PORT: tex.c output_n as _tex_output_n
"Write the bytes `s` through `_tex_output`, in pieces of at most 1024 bytes."
function _tex_output_n(pp::ppcontext, s::AbstractVector{UInt8})::Nothing
    from = 1
    l = length(s)
    while l > 0
        n = min(l, 1024)
        _tex_output(pp, String(s[from:(from + n - 1)]))
        from += n
        l -= n
    end
    return nothing
end

# PORT: tex.c output_html as _tex_output_html
"Write `s` with `<`, `>` and `&` as HTML entities."
function _tex_output_html(pp::ppcontext, s::String)::Nothing
    bytes = codeunits(s)
    from = 1
    for i in eachindex(bytes)
        c = bytes[i]
        entity = if c == UInt8('<')
            "&lt;"
        elseif c == UInt8('>')
            "&gt;"
        elseif c == UInt8('&')
            "&amp;"
        else
            nothing
        end
        if entity !== nothing
            _tex_output_n(pp, view(bytes, from:(i - 1)))
            from = i + 1
            _tex_output(pp, entity)
        end
    end
    _tex_output_n(pp, view(bytes, from:length(bytes)))
    return nothing
end

# PORT: tex.c put_html_token as _tex_put_html_token
# DIVERGES: the `void *ctx` is the `ppcontext`.
"Write the token `t` of the HTML output (tex.c `put_html_token`)."
function _tex_put_html_token(t::tex_token, pp::ppcontext)::Nothing
    if t.type == TEX_TOK_CMD
        _tex_outputBlank(pp)
        _tex_newlines(pp, t.prelines)
        _tex_output(pp, _tex_str(t.string))
        _tex_newlines(pp, t.postlines)
    elseif t.type == TEX_TOK_VERBATIM
        pp.verbatim = TEX_VERB_VERBATIM
        _tex_output(pp, _tex_str(t.string))
        pp.verbatim = TEX_VERB_NORMAL
    elseif t.type == TEX_TOK_PRE
        pp.verbatim = TEX_VERB_PRE
        _tex_output(pp, _tex_str(t.string))
        pp.verbatim = TEX_VERB_NORMAL
    elseif t.type == TEX_TOK_VERB
        _tex_outputBlank(pp)
        pp.verbatim = TEX_VERB_VERBATIM
        _tex_output(pp, _tex_str(t.string))
        pp.verbatim = TEX_VERB_NORMAL
    elseif t.type == TEX_TOK_SPACE || t.type == TEX_TOK_LINE
    elseif t.type == TEX_TOK_NOSPACEWORD
        _tex_outputBlank(pp)
        _tex_output_html(pp, _tex_str(t.string))
    elseif t.type == TEX_TOK_WORD
        word = _tex_str(t.string)
        _tex_before_word(pp, word)
        _tex_output_html(pp, word)
    elseif t.type == TEX_TOK_EOF
        _tex_output(pp, "\n")
    else
        @assert false "put_html_token: token type $(t.type)"
    end

    pp.last_type = t.type
    return nothing
end

# ORIGINAL (S13TEX3): the word of `pl_put_html_token`: the space token the previous word left out comes first.
function _tex_html_word!(st::tex_statics, t::tex_token, s::String)::Nothing
    if st.put_html_last_is_word                             # regenerate the space tokens
        t.type = TEX_TOK_SPACE
        t.string = " "
        _tex_put_html_token(t, st.ppctx)
    else
        st.put_html_last_is_word = true
    end
    t.type = TEX_TOK_WORD
    t.string = s
    return nothing
end

# ORIGINAL (S13TEX3): the text of argument 1 of the `html/1`, `html/3`, `verbatim/1`, `verb/1`, `pre/1` and `nospace/1`
# forms of `pl_put_html_token`, read into `a` (C `BUF_RING`: the string here is a copy).
function _tex_html_text(
    ld::PL_local_data{T}, term::term_t, a::term_t
)::Union{Nothing, String} where {T}
    PL_get_arg(ld, 1, term, a) || return nothing
    return _tex_get_string(ld, a, CVT_ATOMIC | REP_UTF8)
end

# PORT: tex.c pl_put_html_token as pl_put_html_token1_va
# Control output of HTML data format:
#   html(Text, Pre, Post)   output a command
#   verbatim(Text)          output verbatim text
#   verb(Text)              output short text
#   Atom                    output plain text
"`put_html_token(+Token)`: write a token of the HTML translation."
function pl_put_html_token1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    st = _tex(ld)
    term = PL__t0
    t = _tex_no_token()
    a = PL_new_term_ref(ld)

    if PL_is_functor(ld, term, mk_sym(T, :html), 3)
        s = _tex_html_text(ld, term, a)
        if s !== nothing && PL_get_arg(ld, 2, term, a)
            prelines = PL_get_integer(ld, a)
            if prelines !== nothing && PL_get_arg(ld, 3, term, a)
                postlines = PL_get_integer(ld, a)
                if postlines !== nothing
                    t.type = TEX_TOK_CMD
                    t.string = s
                    t.prelines = prelines
                    t.postlines = postlines
                end
            end
        end
    elseif PL_is_functor(ld, term, mk_sym(T, :html), 1)
        _tex_html_form!(t, _tex_html_text(ld, term, a), TEX_TOK_CMD)
    elseif PL_is_functor(ld, term, mk_sym(T, :verbatim), 1)
        _tex_html_form!(t, _tex_html_text(ld, term, a), TEX_TOK_VERBATIM)
    elseif PL_is_functor(ld, term, mk_sym(T, :verb), 1)
        _tex_html_form!(t, _tex_html_text(ld, term, a), TEX_TOK_VERB)
    elseif PL_is_functor(ld, term, mk_sym(T, :pre), 1)
        _tex_html_form!(t, _tex_html_text(ld, term, a), TEX_TOK_PRE)
    elseif PL_is_functor(ld, term, mk_sym(T, :nospace), 1)
        _tex_html_form!(t, _tex_html_text(ld, term, a), TEX_TOK_NOSPACEWORD)
    else
        atom = PL_get_atom(ld, term)
        if atom !== nothing
            if _sym_is(atom, Symbol(" "))
                t.type = TEX_TOK_SPACE
                t.string = " "
            elseif _sym_is(atom, Symbol("\n"))
                t.type = TEX_TOK_LINE
                t.string = "\n"
            else
                s = _tex_get_string(ld, term, CVT_ATOM | REP_UTF8)
                s === nothing || _tex_html_word!(st, t, s)
            end
        else
            s = _tex_get_string(ld, term, CVT_ALL | REP_UTF8)
            s === nothing || _tex_html_word!(st, t, s)
        end
    end

    t.type != TEX_TOK_WORD && (st.put_html_last_is_word = false)

    if t.type >= 0
        _tex_put_html_token(t, st.ppctx)
        return FTRUE
    end

    PL_warning(gd, ld, "put_html_token/1: instantiation error")
    return FFALSE
end
# (PL_register_foreign("put_html_token", 1, pl_put_html_token, 0))

# ORIGINAL (S13TEX3): the token of a one-argument form, when its text was read.
function _tex_html_form!(t::tex_token, s::Union{Nothing, String}, type::Int)::Nothing
    s === nothing && return nothing
    t.type = type
    t.string = s
    return nothing
end
