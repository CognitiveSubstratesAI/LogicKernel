# UPSTREAM: swipl-devel packages/ltx2htm/tex.c @ b98007b75290
# CLASS: code
# COPYRIGHT: Copyright (c)  1997-2023, University of Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/ltx2htm/tex.c C port (Phase 1), the term builder: the file is at the pin, ported in pieces
#
# S13TEX2B: tex.c 2061-2420, the tokens of the parser as a Prolog list (tex_tokens/2, tex_atom_to_tokens/2) and the
# `\prolog` command. The parser (tex.c 851-1513: parseTeX, parseTeXFile, cmd_normal) is tex_parse.jl's.
#
# DIVERGES (file-wide):
#   1. A `CallBack` is a Julia function called as `func(ld, t, ctx)`; the database is `_query_gd(ld)`.
#   2. The FUNCTOR_* and ATOM_* statics that `install_tex` fills are made at the call (`_tex_functor`, `mk_sym`).

# ORIGINAL (S13TEX2B): a FUNCTOR_* static of tex.c (file header, 2).
function _tex_functor(ld::PL_local_data{T}, name::String, arity::Int)::word where {T}
    return PL_new_functor(ld, mk_sym(T, Symbol(name)), arity)
end

# ORIGINAL (S13TEX2B): the five assignments of tex.c `tex2pl_from_string` and `pl_tex_tokens`.
function _tex_pl_context(ld::PL_local_data, tokens::term_t)::pl_context
    list = PL_copy_term_ref(ld, tokens)
    head = PL_new_term_ref(ld)
    return pl_context(
        list, head, 0, TEX_TOK_EOF, TEX_TOK_EOF, zeros(term_t, TEX_MAXENVNESTING)
    )
end

# PORT: tex.c tex2pl_from_string as _tex_tex2pl_from_string
function _tex_tex2pl_from_string(ld::PL_local_data, str::String, tokens::term_t)::Nothing
    ctx = _tex_pl_context(ld, tokens)
    fd = _tex_openInputString(ld, str)
    _tex_parseTeX(ld, fd, _tex_build_list, ctx)
    _tex_closeInput(ld, fd)
    return nothing
end

# PORT: tex.c pl_tex_atom_to_tokens as pl_tex_atom_to_tokens2_va
"`tex_atom_to_tokens(+Text, ?Tokens)`: the tokens of the TeX source `Text`."
function pl_tex_atom_to_tokens2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    s = _tex_get_string(ld, PL__t0, CVT_ALL)
    s === nothing && return FFALSE
    _tex_tex2pl_from_string(ld, s, PL__t0 + 1)
    return FTRUE
end
# (PL_register_foreign("tex_atom_to_tokens", 2, pl_tex_atom_to_tokens, 0))

# PORT: tex.c build_arguments as _tex_build_arguments
"Unify `alist` with the list of the `nargs` arguments `args`, shaped by `argspec`."
function _tex_build_arguments(
    ld::PL_local_data{T}, alist::term_t, nargs::Int, argspec::Vector{cmd_arg},
    args::Vector{Union{Nothing, String}}
)::Bool where {T}
    gd = _query_gd(ld)
    tmp = PL_new_term_ref(ld)
    for ga in 1:nargs                                       # ga: goal argument
        PL_unify_list(ld, alist, tmp, alist) || return false
        str = args[ga]
        if (argspec[ga].flags & TEX_CA_OPTIONAL) != 0
            if str === nothing
                rc = PL_unify_atom(ld, tmp, mk_nil(T))
            elseif (argspec[ga].flags & TEX_CA_TEXT) != 0
                arg = PL_new_term_ref(ld)
                _tex_tex2pl_from_string(ld, str, arg)
                rc = PL_unify_term(                         # [text]
                    gd, ld, tmp,
                    PL_FUNCTOR, ld.functor_dot2,
                    PL_TERM, arg,
                    PL_ATOM, mk_nil(T)
                )
            else
                rc = PL_unify_term(                         # [text]
                    gd, ld, tmp,
                    PL_FUNCTOR, ld.functor_dot2,
                    PL_CHARS, Vector{UInt8}(str),
                    PL_ATOM, mk_nil(T)
                )
            end
        else
            if (argspec[ga].flags & TEX_CA_TEXT) != 0
                arg = PL_new_term_ref(ld)
                _tex_tex2pl_from_string(ld, str::String, arg)
                rc = PL_unify_term(                         # {text}
                    gd, ld, tmp,
                    PL_FUNCTOR, _tex_functor(ld, "{}", 1),
                    PL_TERM, arg
                )
            else
                rc = PL_unify_term(                         # {text}
                    gd, ld, tmp,
                    PL_FUNCTOR, _tex_functor(ld, "{}", 1),
                    PL_CHARS, Vector{UInt8}(str::String)
                )
            end
        end
        rc || return false
    end
    return PL_unify_nil(ld, alist)
end

# PORT: tex.c popStack as _tex_popStack
function _tex_popStack(ld::PL_local_data, ctx::pl_context)::Nothing
    if ctx.envnesting > 0
        ctx.list = ctx.stack[ctx.envnesting]
        ctx.envnesting -= 1
    else
        _tex_error(ld, TEX_ERR_ENV_UNDERFLOW, _tex_texfile(ld), _tex_texline(ld))
    end
    return nothing
end

# PORT: tex.c build_list as _tex_build_list
# DIVERGES: `error` throws `tex_exit` (tex_types.jl).
"The parser's callback that adds the token `t` to the list of `ctx`."
function _tex_build_list(
    ld::PL_local_data{T}, t::tex_token, ctx::pl_context
)::Bool where {T}
    gd = _query_gd(ld)
    st = _tex(ld)
    if st.debuglevel >= 1
        _tex_put_token(ld, t, st.ppctx)
    end

    if t.type == TEX_TOK_EOF
        return PL_unify_nil(ld, ctx.list)
    elseif t.type == TEX_TOK_SPACE || t.type == TEX_TOK_LINE
        st.emit_space == 0 && @goto out
    end

    if st.emit_space == 0
        if (ctx.prev_type0 == TEX_TOK_SPACE || ctx.prev_type0 == TEX_TOK_LINE) &&
            (ctx.prev_type1 != TEX_TOK_WORD || t.type != TEX_TOK_WORD)
            a = mk_sym(T, Symbol(ctx.prev_type0 == TEX_TOK_SPACE ? " " : "\n"))
            (
                PL_unify_list(ld, ctx.list, ctx.head, ctx.list) &&
                PL_unify_atom(ld, ctx.head, a)
            ) || return false
        end
    end

    if t.type == TEX_TOK_END_GROUP || t.type == TEX_TOK_END_ENV
        PL_unify_nil(ld, ctx.list) || return false
        _tex_popStack(ld, ctx)
        @goto out
    end

    PL_unify_list(ld, ctx.list, ctx.head, ctx.list) || return false

    if t.type == TEX_TOK_BEGIN_ENV
        e = t.env::environment
        modified = mk_sym(T, Symbol((e.flags & TEX_CMD_MODIFY) != 0 ? "*" : "-"))
        clist = PL_new_term_ref(ld)
        alist = PL_new_term_ref(ld)
        name = Vector{UInt8}(e.environment.name)
        if (e.environment.flags & TEX_CMD_MODIFY) != 0
            rc = PL_unify_term(
                gd, ld, ctx.head,
                PL_FUNCTOR, _tex_functor(ld, "env", 4),
                PL_CHARS, name,
                PL_ATOM, modified,
                PL_TERM, alist,
                PL_TERM, clist
            )
        else
            rc = PL_unify_term(
                gd, ld, ctx.head,
                PL_FUNCTOR, _tex_functor(ld, "env", 3),
                PL_CHARS, name,
                PL_TERM, alist,
                PL_TERM, clist
            )
        end
        if rc                                               # environment arguments
            rc = _tex_build_arguments(
                ld, alist, e.environment.arg_count, e.environment.arguments, e.arguments
            )
        end
        rc || return false
        PL_reset_term_refs(ld, alist)
        # contents of the environment
        if ctx.envnesting >= TEX_MAXENVNESTING
            _tex_error(ld, TEX_ERR_ENV_NESTING, _tex_texfile(ld), _tex_texline(ld))
        end
        ctx.envnesting += 1
        ctx.stack[ctx.envnesting] = ctx.list
        ctx.list = clist                                    # no need to copy
    elseif t.type == TEX_TOK_CMD
        g = t.cmd::tex_command
        alist = PL_new_term_ref(ld)
        modified = mk_sym(T, Symbol((g.flags & TEX_CMD_MODIFY) != 0 ? "*" : "-"))
        name = Vector{UInt8}(g.command.name)
        if (g.command.flags & TEX_CMD_MODIFY) != 0
            rc = PL_unify_term(
                gd, ld, ctx.head,
                PL_FUNCTOR, _tex_functor(ld, "\\", 3),
                PL_CHARS, name,
                PL_ATOM, modified,
                PL_TERM, alist
            )
        elseif g.command.arg_count == 0
            rc = PL_unify_term(
                gd, ld, ctx.head,
                PL_FUNCTOR, _tex_functor(ld, "\\", 1),
                PL_CHARS, name
            )
            PL_reset_term_refs(ld, alist)
            @goto out
        else
            rc = PL_unify_term(
                gd, ld, ctx.head,
                PL_FUNCTOR, _tex_functor(ld, "\\", 2),
                PL_CHARS, name,
                PL_TERM, alist
            )
        end
        if rc                                               # upstream drops `rc` here
            _tex_build_arguments(
                ld, alist, g.command.arg_count, g.command.arguments, g.arguments
            )
        end
        PL_reset_term_refs(ld, alist)
    elseif t.type == TEX_TOK_BEGIN_GROUP
        if ctx.envnesting >= TEX_MAXENVNESTING
            _tex_error(ld, TEX_ERR_ENV_NESTING, _tex_texfile(ld), _tex_texline(ld))
        end
        ctx.envnesting += 1
        ctx.stack[ctx.envnesting] = ctx.list
        ctx.list = PL_copy_term_ref(ld, ctx.head)
    elseif t.type == TEX_TOK_MATH || t.type == TEX_TOK_MATH_ENV
        f = _tex_functor(ld, t.type == TEX_TOK_MATH ? "\$" : "\$\$", 1)
        PL_unify_term(
            gd, ld, ctx.head,
            PL_FUNCTOR, f,
            PL_STRING, Vector{UInt8}(t.string::String)
        ) || return false
    elseif t.type == TEX_TOK_VERB || t.type == TEX_TOK_VERBATIM
        f = _tex_functor(ld, t.type == TEX_TOK_VERB ? "verb" : "verbatim", 2)
        PL_unify_term(
            gd, ld, ctx.head,
            PL_FUNCTOR, f,
            PL_UTF8_CHARS, Vector{UInt8}(t.context::String),
            PL_UTF8_STRING, Vector{UInt8}(t.string::String)
        ) || return false
    elseif t.type == TEX_TOK_PAR
        PL_unify_term(
            gd, ld, ctx.head,
            PL_FUNCTOR, _tex_functor(ld, "\\", 1),
            PL_ATOM, mk_sym(T, Symbol("par"))
        ) || return false
    elseif t.type == TEX_TOK_WORD || t.type == TEX_TOK_NOSPACEWORD
        PL_unify_chars(
            ld, ctx.head, PL_ATOM | Int(REP_UTF8), -1, Vector{UInt8}(t.string::String)
        ) || return false
    elseif t.type == TEX_TOK_SPACE || t.type == TEX_TOK_LINE
        PL_unify_atom(ld, ctx.head, mk_sym(T, Symbol(" "))) || return false
    end

    @label out
    ctx.prev_type1 = ctx.prev_type0
    ctx.prev_type0 = t.type

    return true
end

# PORT: tex.c cmd_prolog as _tex_cmd_prolog
"Call `tex:prolog_function/1` with the command `g`, then handle it as a normal command."
function _tex_cmd_prolog(
    ld::PL_local_data{T}, g::tex_command, fd::input, func::F, ctx::C
)::Nothing where {T, F, C}
    gd = _query_gd(ld)
    f = PL_open_foreign_frame(ld)
    t0 = PL_new_term_ref(ld)
    alist = PL_new_term_ref(ld)
    modified = mk_sym(T, Symbol((g.flags & TEX_CMD_MODIFY) != 0 ? "*" : "-"))
    p = PL_predicate(ld, "prolog_function", 1, "tex")
    name = Vector{UInt8}(g.command.name)

    if (g.command.flags & TEX_CMD_MODIFY) != 0
        rc = PL_unify_term(
            gd, ld, t0,
            PL_FUNCTOR, _tex_functor(ld, "\\", 3),
            PL_CHARS, name,
            PL_ATOM, modified,
            PL_TERM, alist
        )
    elseif g.command.arg_count == 0
        rc = PL_unify_term(
            gd, ld, t0,
            PL_FUNCTOR, _tex_functor(ld, "\\", 1),
            PL_CHARS, name
        )
    else
        rc = PL_unify_term(
            gd, ld, t0,
            PL_FUNCTOR, _tex_functor(ld, "\\", 2),
            PL_CHARS, name,
            PL_TERM, alist
        )
    end

    if rc
        rc = _tex_build_arguments(
            ld, alist, g.command.arg_count, g.command.arguments, g.arguments
        )
    end

    if !rc
        PL_fatal_error(gd, ld, "cmd_prolog() failed")
        return nothing
    end

    PL_call_predicate(gd, ld, nothing, PL_Q_DEBUG, p, t0)
    PL_discard_foreign_frame(ld, f)

    _tex_cmd_normal(ld, g, fd, func, ctx)
    return nothing
end

# PORT: tex.c pl_tex_tokens as pl_tex_tokens2_va
"`tex_tokens(+File, ?Tokens)`: the tokens of the TeX file `File`; true also where it cannot be opened."
function pl_tex_tokens2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    fname = _tex_get_string(ld, PL__t0, CVT_ALL)
    fname === nothing && return FFALSE
    ctx = _tex_pl_context(ld, PL__t0 + 1)
    _tex_parseTeXFile(ld, fname, _tex_build_list, ctx)
    return FTRUE
end
# (PL_register_foreign("tex_tokens", 2, pl_tex_tokens, 0))
