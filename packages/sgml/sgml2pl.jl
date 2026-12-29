# UPSTREAM: swipl-devel packages/sgml/sgml2pl.c @ 53077a4ec574
# CLASS: code
# COPYRIGHT: Copyright (c)  2000-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# packages/sgml/sgml2pl.c: the parser record and handles, the parser and DTD predicates, the document term,
# the call-backs, the parser stream and the registration of the foreign library.

# DIVERGES (named once here, cited by the functions):
#   (1) `initConstants` and `initprops` have no counterpart: functors and atoms are made at the point of use;
#   (2) the predicates use the `PL_FA_VARARGS` convention (`t0, ac, ctx`) where upstream registers flags 0;
#   (3) a `PL_POINTER` handle is the address of a Julia object that a table keeps alive; a handle is checked by
#       looking it up, where upstream reads the magic number at the address;
#   (4) a parser and a predicate error carry the engine and the database (`ld`, `gd`), which upstream holds in globals.

# PORT: sgml2pl.c MAX_ERRORS
const MAX_ERRORS = 50
# PORT: sgml2pl.c MAX_WARNINGS
const MAX_WARNINGS = 50
# PORT: sgml2pl.c PD_MAGIC
const PD_MAGIC = 0x36472ba1             # just a number

# PORT: sgml2pl.c stopat as SA_FILE
const SA_FILE = 0                       # Stop at end-of-file
# PORT: sgml2pl.c stopat as SA_INPUT
const SA_INPUT = 1                      # Do not complete input
# PORT: sgml2pl.c stopat as SA_ELEMENT
const SA_ELEMENT = 2                    # Stop after first element
# PORT: sgml2pl.c stopat as SA_CONTENT
const SA_CONTENT = 3                    # Stop after close
# PORT: sgml2pl.c stopat as SA_DECL
const SA_DECL = 4                       # Stop after declaration

# PORT: sgml2pl.c errormode as EM_QUIET
const EM_QUIET = 0                      # Suppress messages
# PORT: sgml2pl.c errormode as EM_PRINT
const EM_PRINT = 1                      # Print message
# PORT: sgml2pl.c errormode as EM_STYLE
const EM_STYLE = 2                      # include style-messages

# PORT: sgml2pl.c URL_CACHE
const URL_CACHE = 4                     # entries cached

# PORT: sgml2pl.c env
"One level of the output term that is being built (sgml2pl.c `env`)."
mutable struct env
    tail::term_t
    parent::Union{Nothing, env}
end

# PORT: sgml2pl.c parser_data
# DIVERGES: (4) the fields `gd` and `ld`; `term_t` 0 and `nothing` are the zero of `sgml_calloc`.
"The closure of the parsers of this file (sgml2pl.c `parser_data`)."
mutable struct parser_data{T}
    magic::Int                                          # PD_MAGIC
    parser::Union{Nothing, dtd_parser{parser_data{T}}}  # parser itself

    warnings::Int                                       # #warnings seen
    errors::Int                                         # #errors seen
    max_errors::Int                                     # error limit
    max_warnings::Int                                   # warning limit
    error_mode::Int                                     # how to handle errors (EM_*)
    positions::Bool                                     # report file-positions
    exception::term_t                                   # pending exception from callback

    on_begin::Union{Nothing, Procedure{T}}              # begin element
    on_end::Union{Nothing, Procedure{T}}                # end element
    on_cdata::Union{Nothing, Procedure{T}}              # cdata
    on_entity::Union{Nothing, Procedure{T}}             # entity
    on_pi::Union{Nothing, Procedure{T}}                 # processing instruction
    on_xmlns::Union{Nothing, Procedure{T}}              # xmlns
    on_urlns::Union{Nothing, Procedure{T}}              # url --> namespace
    on_error::Union{Nothing, Procedure{T}}              # errors
    on_decl::Union{Nothing, Procedure{T}}               # declarations

    stopat::Int                                         # Where to stop (SA_*)
    stopped::Bool                                       # Environment is complete

    source::Union{Nothing, IOSTREAM}                    # Where we are reading from

    list::term_t                                        # output term (if any)
    tail::term_t                                        # tail of the list
    stack::Union{Nothing, env}                          # environment stack
    free_on_close::Bool                                 # sgml_free parser on close
    in_begin::Int                                       # Running the begin callback

    cache_url::Vector{Union{Nothing, ichars}}           # cache for put_url(): `url_cache[i].url`
    cache_canonical::Vector{Union{Nothing, T}}          # `url_cache[i].canonical`

    gd::PL_global_data{T}
    ld::PL_local_data{T}

    function parser_data{T}(gd::PL_global_data{T}, ld::PL_local_data{T}) where {T}
        return new{T}(
            0, nothing, 0, 0, 0, 0, EM_QUIET, false, 0,
            nothing, nothing, nothing, nothing, nothing, nothing, nothing, nothing, nothing,
            SA_FILE, false, nothing, 0, 0, nothing, false, 0,
            Union{Nothing, ichars}[nothing for _ in 1:URL_CACHE],
            Union{Nothing, T}[nothing for _ in 1:URL_CACHE], gd, ld
        )
    end
end

# PORT: sgml2pl.c free_env_stack
# DIVERGES: a record is collected, not freed.
"Pop the environments of `pd` down to `upto` (sgml2pl.c)."
function free_env_stack(pd::parser_data{T}, upto::Union{Nothing, env})::Nothing where {T}
    while true
        top = pd.stack
        (top === nothing || top === upto) && return nothing
        pd.stack = top.parent
    end
end

# ── handles ──────────────────────────────────────────────────────────────────

# ORIGINAL: the parsers and DTDs that a `PL_POINTER` handle names (see DIVERGES (3)). Module-level tables, guarded
# by `_SGML_HANDLE_LOCK`, as `_QQ_LIVE` of src/pl-read.jl: the parser's type is parametric in the term type.
# `_SGML_PARSERS` is `live_parsers` of sgml2pl.c: the parsers created by new_sgml_parser/2 are registered, such
# that a stale handle to a parser that has been freed is detected.
const _SGML_PARSERS = Dict{Int, dtd_parser}()
const _SGML_DTDS = Dict{Int, dtd}()
const _SGML_HANDLE_LOCK = ReentrantLock()

# ORIGINAL: the integer that stands for the address of a mutable record.
"The address of the object `x` as the integer of a `PL_POINTER` handle."
_sgml_address(x::Union{dtd_parser, dtd, dtd_symbol})::Int =
    UInt(pointer_from_objref(x)) % Int

# ORIGINAL: take `p` out of the handle table; `free_dtd_parser` calls it.
"Forget the handle of the parser `p`, and that of its DTD once the DTD is freed."
function _sgml_forget_parser(p::dtd_parser)::Nothing
    lock(_SGML_HANDLE_LOCK) do
        delete!(_SGML_PARSERS, _sgml_address(p))
    end
    d = p.dtd
    d === nothing || _sgml_forget_dtd(d)
    return nothing
end

# ORIGINAL: take `d` out of the handle table if `free_dtd` has freed it (it clears the magic number).
"Forget the handle of the DTD `d` if it is freed."
function _sgml_forget_dtd(d::dtd)::Nothing
    d.magic == SGML_DTD_MAGIC && return nothing
    lock(_SGML_HANDLE_LOCK) do
        delete!(_SGML_DTDS, _sgml_address(d))
    end
    return nothing
end

# ── access ───────────────────────────────────────────────────────────────────

# PORT: sgml2pl.c register_parser
# DIVERGES: a table by address; it cannot run out of memory with a value to return.
"Register the parser `p` as live (sgml2pl.c)."
function register_parser(p::dtd_parser)::Bool
    lock(_SGML_HANDLE_LOCK) do
        _SGML_PARSERS[_sgml_address(p)] = p
    end
    return true
end

# PORT: sgml2pl.c live_parser
"True if `p` is a live parser; `unregister` removes it from the table (sgml2pl.c)."
function live_parser(p::dtd_parser, unregister::Bool)::Bool
    return lock(_SGML_HANDLE_LOCK) do
        h = _sgml_address(p)
        rc = get(_SGML_PARSERS, h, nothing) === p
        rc && unregister && delete!(_SGML_PARSERS, h)
        rc
    end
end

# PORT: sgml2pl.c unify_parser
# DIVERGES: (3).
"Unify `t` with the handle `sgml_parser(Address)` of the parser `p` (sgml2pl.c)."
function unify_parser(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, p::dtd_parser{parser_data{T}}
)::Bool where {T}
    functor = PL_new_functor(ld, mk_sym(T, :sgml_parser), 1)
    return PL_unify_termv(gd, ld, t, (PL_FUNCTOR, functor, PL_POINTER, _sgml_address(p)))
end

# PORT: sgml2pl.c get_parser
# DIVERGES: (3); returns the parser, or `nothing` after the error.
"The parser the handle `t` names; else raise the error and `nothing` (sgml2pl.c)."
function get_parser(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, dtd_parser{parser_data{T}}} where {T}
    if PL_is_functor(ld, t, mk_sym(T, :sgml_parser), 1)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, t, a)
        ptr = PL_get_pointer(ld, a)
        if ptr !== nothing
            tmp = lock(() -> get(_SGML_PARSERS, ptr, nothing), _SGML_HANDLE_LOCK)
            if tmp isa dtd_parser{parser_data{T}} && tmp.magic == SGML_PARSER_MAGIC
                return tmp
            end
            sgml2pl_error(ld, SGML_ERR_EXISTENCE, "sgml_parser", t)
            return nothing
        end
    end

    sgml2pl_error(ld, SGML_ERR_TYPE, "sgml_parser", t)
    return nothing
end

# PORT: sgml2pl.c unify_dtd
# DIVERGES: (3).
"Unify `t` with the handle `dtd(Address, DocType)` of the DTD `d` (sgml2pl.c)."
function unify_dtd(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, d::dtd
)::Bool where {T}
    h = _sgml_address(d)
    lock(_SGML_HANDLE_LOCK) do
        _SGML_DTDS[h] = d
    end
    functor = PL_new_functor(ld, mk_sym(T, :dtd), 2)
    doctype = d.doctype
    if doctype !== nothing
        return PL_unify_termv(
            gd, ld, t, (PL_FUNCTOR, functor, PL_POINTER, h, PL_NWCHARS, -1, doctype)
        )
    else
        return PL_unify_termv(gd, ld, t, (PL_FUNCTOR, functor, PL_POINTER, h, PL_VARIABLE))
    end
end

# PORT: sgml2pl.c get_dtd
# DIVERGES: (3); returns the DTD, or `nothing` after the error.
"The DTD the handle `t` names; else raise the error and `nothing` (sgml2pl.c)."
function get_dtd(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t
)::Union{Nothing, dtd} where {T}
    if PL_is_functor(ld, t, mk_sym(T, :dtd), 2)
        a = PL_new_term_ref(ld)
        _PL_get_arg(ld, 1, t, a)
        ptr = PL_get_pointer(ld, a)
        if ptr !== nothing
            tmp = lock(() -> get(_SGML_DTDS, ptr, nothing), _SGML_HANDLE_LOCK)
            if tmp !== nothing && tmp.magic == SGML_DTD_MAGIC
                return tmp
            end
            sgml2pl_error(ld, SGML_ERR_EXISTENCE, "dtd", t)
            return nothing
        end
    end

    sgml2pl_error(ld, SGML_ERR_TYPE, "dtd", t)
    return nothing
end

# ── new / free ───────────────────────────────────────────────────────────────

# PORT: sgml2pl.c new_sgml_parser_options
const new_sgml_parser_options = (PL_option_t(:dtd, OPT_TERM),)

# PORT: sgml2pl.c pl_new_sgml_parser as pl_new_sgml_parser2_va
# DIVERGES: (2).
"`new_sgml_parser(-Parser, +Options)` (sgml2pl.c)."
function pl_new_sgml_parser2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    ref = PL__t0
    options = PL__t0 + 1
    d = nothing

    values = PL_scan_options(ld, options, 0, "sgml_parser_option", new_sgml_parser_options)
    values === nothing && return false
    dtd_opt = values[1]
    if dtd_opt isa Int
        if PL_is_variable(ld, dtd_opt)          # dtd(X)
            d = new_dtd(nothing)                # no known doctype
            d.references += 1
            unify_dtd(gd, ld, dtd_opt, d)
        else
            d = get_dtd(gd, ld, dtd_opt)
            d === nothing && return false
        end
    end

    p = new_dtd_parser(parser_data{T}, d)
    if !register_parser(p)
        free_dtd_parser(p)
        return sgml2pl_error(ld, SGML_ERR_ERRNO, Libc.ENOMEM)
    end

    return unify_parser(gd, ld, ref, p)
end

# PORT: sgml2pl.c pl_free_sgml_parser as pl_free_sgml_parser1_va
# DIVERGES: (2), (3).
"`free_sgml_parser(+Parser)` (sgml2pl.c)."
function pl_free_sgml_parser1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    p = get_parser(_query_gd(ld), ld, PL__t0)
    if p !== nothing
        if p.closure !== nothing
            return PL_permission_error(ld, "free", "sgml_parser", PL__t0)
        end
        if live_parser(p, true)
            p.magic = 0
            free_dtd_parser(p)
        end
        return true
    end

    return false
end

# PORT: sgml2pl.c pl_new_dtd as pl_new_dtd2_va
# DIVERGES: (2); `new_dtd` cannot fail.
"`new_dtd(+DocType, -DTD)` (sgml2pl.c)."
function pl_new_dtd2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    dt = PL_get_wchars(ld, PL__t0, UInt32(CVT_ATOM | CVT_EXCEPTION), false)
    dt === nothing && return false

    d = new_dtd(dt)

    d.references += 1

    return unify_dtd(_query_gd(ld), ld, PL__t0 + 1, d)
end

# PORT: sgml2pl.c pl_free_dtd as pl_free_dtd1_va
# DIVERGES: (2), (3).
"`free_dtd(+DTD)` (sgml2pl.c)."
function pl_free_dtd1_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    d = get_dtd(_query_gd(ld), ld, PL__t0)
    if d !== nothing
        free_dtd(d)
        _sgml_forget_dtd(d)
        return true
    end

    return false
end

# ── data exchange ────────────────────────────────────────────────────────────

# PORT: sgml2pl.c put_atom_wchars
"Make `t` the atom of the wide text `s` (sgml2pl.c)."
function put_atom_wchars(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, s::ichars
)::Bool where {T}
    PL_put_variable(ld, t)
    return PL_unify_wchars(ld, t, PL_ATOM, -1, s)
end

# ── properties ───────────────────────────────────────────────────────────────

# ORIGINAL: a C string is read up to its first NUL; `streq` and the names below compare that part.
"The characters of the bytes `s` up to the first NUL, one per byte (ISO Latin-1)."
function _sgml_cstr(s::Vector{UInt8})::String
    z = findfirst(iszero, s)
    n = z === nothing ? length(s) : z - 1
    return String(Char[Char(s[i]) for i in 1:n])
end

# ORIGINAL: the argument of a `PL_get_bool` case of `pl_set_sgml_parser`, with its error.
"The boolean argument of `option`, or `nothing` after `type_error(boolean, _)`."
function _sgml_bool_arg(
    ld::PL_local_data{T}, option::term_t
)::Union{Nothing, Bool} where {T}
    a = PL_new_term_ref(ld)
    _PL_get_arg(ld, 1, option, a)
    val = PL_get_bool(ld, a)
    val === nothing && sgml2pl_error(ld, SGML_ERR_TYPE, "boolean", a)
    return val
end

# ORIGINAL: the argument of a `PL_get_atom_chars` case of `pl_set_sgml_parser`, with its error.
"The argument of `option` and its text, or `nothing` after `type_error(atom, _)`."
function _sgml_atom_arg(
    ld::PL_local_data{T}, option::term_t
)::Union{Nothing, Tuple{term_t, String}} where {T}
    a = PL_new_term_ref(ld)
    _PL_get_arg(ld, 1, option, a)
    s = PL_get_atom_chars(ld, a)
    if s === nothing
        sgml2pl_error(ld, SGML_ERR_TYPE, "atom", a)
        return nothing
    end
    return (a, _sgml_cstr(s))
end

# ORIGINAL: `PL_is_functor(option, FUNCTOR_name<arity>)` (see DIVERGES (1)).
"Whether `t` is a compound `name/arity`."
_sgml_is(ld::PL_local_data{T}, t::term_t, name::Symbol, arity::Int) where {T} =
    PL_is_functor(ld, t, mk_sym(T, name), arity)

# PORT: sgml2pl.c pl_set_sgml_parser as pl_set_sgml_parser2_va
# DIVERGES: (1), (2).
"`set_sgml_parser(+Parser, +Option)` (sgml2pl.c)."
function pl_set_sgml_parser2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    option = PL__t0 + 1
    p = get_parser(_query_gd(ld), ld, PL__t0)
    p === nothing && return false

    if _sgml_is(ld, option, :file, 1)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)
        file = PL_get_wchars(ld, a, UInt32(CVT_ATOM | CVT_EXCEPTION), false)
        file === nothing && return false
        fs = dtd_add_symbol(p.dtd::dtd, file)           # symbol will be freed
        set_file_dtd_parser(p, IN_FILE, fs.name)
    elseif _sgml_is(ld, option, :line, 1)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)
        v = PL_get_integer_ex(ld, a)
        v === nothing && return false
        p.location.line = v
    elseif _sgml_is(ld, option, :linepos, 1)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)
        v = PL_get_integer_ex(ld, a)
        v === nothing && return false
        p.location.linepos = v
    elseif _sgml_is(ld, option, :charpos, 1)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)
        v = PL_get_long_ex(ld, a)
        v === nothing && return false
        p.location.charpos = v
    elseif _sgml_is(ld, option, :position, 1)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)
        if _sgml_is(ld, a, Symbol("\$stream_position"), 4)
            arg = PL_new_term_ref(ld)

            PL_get_arg(ld, 1, a, arg) || return false
            v = PL_get_long_ex(ld, arg)
            v === nothing && return false
            p.location.charpos = v
            PL_get_arg(ld, 2, a, arg) || return false
            v = PL_get_integer_ex(ld, arg)
            v === nothing && return false
            p.location.line = v
            PL_get_arg(ld, 3, a, arg) || return false
            v = PL_get_integer_ex(ld, arg)
            v === nothing && return false
            p.location.linepos = v
        else
            return PL_type_error(ld, "stream_position", a)
        end
    elseif _sgml_is(ld, option, :dialect, 1)
        av = _sgml_atom_arg(ld, option)
        av === nothing && return false
        a, s = av

        if s == "xml"
            set_dialect_dtd(p.dtd::dtd, p, DL_XML)
        elseif s == "xmlns"
            set_dialect_dtd(p.dtd::dtd, p, DL_XMLNS)
        elseif s == "sgml"
            set_dialect_dtd(p.dtd::dtd, p, DL_SGML)
        elseif s == "html" || s == "html4"
            set_dialect_dtd(p.dtd::dtd, p, DL_HTML)
        elseif s == "html5"
            set_dialect_dtd(p.dtd::dtd, p, DL_HTML5)
        elseif s == "xhtml"
            set_dialect_dtd(p.dtd::dtd, p, DL_XHTML)
        elseif s == "xhtml5"
            set_dialect_dtd(p.dtd::dtd, p, DL_XHTML5)
        else
            return sgml2pl_error(ld, SGML_ERR_DOMAIN, "sgml_dialect", a)
        end
    elseif _sgml_is(ld, option, :space, 1)
        av = _sgml_atom_arg(ld, option)
        av === nothing && return false
        a, s = av

        if s == "preserve"
            (p.dtd::dtd).space_mode = SP_PRESERVE
        elseif s == "default"
            (p.dtd::dtd).space_mode = SP_DEFAULT
        elseif s == "remove"
            (p.dtd::dtd).space_mode = SP_REMOVE
        elseif s == "sgml"
            (p.dtd::dtd).space_mode = SP_SGML
        elseif s == "strict"
            (p.dtd::dtd).space_mode = SP_STRICT
        else
            return sgml2pl_error(ld, SGML_ERR_DOMAIN, "space", a)
        end
    elseif _sgml_is(ld, option, :defaults, 1)
        val = _sgml_bool_arg(ld, option)
        val === nothing && return false

        if val
            p.flags &= ~UInt32(SGML_PARSER_NODEFS)
        else
            p.flags |= UInt32(SGML_PARSER_NODEFS)
        end
    elseif _sgml_is(ld, option, :qualify_attributes, 1)
        val = _sgml_bool_arg(ld, option)
        val === nothing && return false

        if val
            p.flags |= UInt32(SGML_PARSER_QUALIFY_ATTS)
        else
            p.flags &= ~UInt32(SGML_PARSER_QUALIFY_ATTS)
        end
    elseif _sgml_is(ld, option, :shorttag, 1)
        val = _sgml_bool_arg(ld, option)
        val === nothing && return false

        set_option_dtd(p.dtd::dtd, OPT_SHORTTAG, val)
    elseif _sgml_is(ld, option, :case_sensitive_attributes, 1)
        val = _sgml_bool_arg(ld, option)
        val === nothing && return false

        set_option_dtd(p.dtd::dtd, OPT_CASE_SENSITIVE_ATTRIBUTES, val)
    elseif _sgml_is(ld, option, :case_preserving_attributes, 1)
        val = _sgml_bool_arg(ld, option)
        val === nothing && return false

        set_option_dtd(p.dtd::dtd, OPT_CASE_PRESERVING_ATTRIBUTES, val)
    elseif _sgml_is(ld, option, :system_entities, 1)
        val = _sgml_bool_arg(ld, option)
        val === nothing && return false

        set_option_dtd(p.dtd::dtd, OPT_SYSTEM_ENTITIES, val)
    elseif _sgml_is(ld, option, :max_memory, 1)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)
        val = PL_get_integer(ld, a)
        val === nothing && return sgml2pl_error(ld, SGML_ERR_TYPE, "integer", a)

        val < 0 && (val = typemax(Int))         # the C's fields are `size_t`: a limit that no buffer reaches
        p.max_memory = val
        buffer = p.buffer
        buffer === nothing || (buffer.limit = val)
        cdata = p.cdata
        cdata === nothing || (cdata.limit = val)
    elseif _sgml_is(ld, option, :max_entity_expansion, 1)
        a = new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)
        inf = PL_get_atom(ld, a)
        if inf !== nothing && _sym_is(inf, :infinite)
            p.max_entity_expansion = 0
        else
            val = PL_get_size_ex(ld, a, UInt64)
            val === nothing && return false
            # the field is an `Int`: a size past its range is a limit that no text reaches either
            p.max_entity_expansion = Int(min(val, UInt64(typemax(Int))))
        end
    elseif _sgml_is(ld, option, :ignore_doctype, 1)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)
        val = PL_get_bool_ex(ld, a)
        val === nothing && return false

        p.ignore_doctype = val
    elseif _sgml_is(ld, option, :number, 1)
        av = _sgml_atom_arg(ld, option)
        av === nothing && return false
        a, s = av

        if s == "token"
            (p.dtd::dtd).number_mode = NU_TOKEN
        elseif s == "integer"
            (p.dtd::dtd).number_mode = NU_INTEGER
        else
            return sgml2pl_error(ld, SGML_ERR_DOMAIN, "number", a)
        end
    elseif _sgml_is(ld, option, :encoding, 1)
        av = _sgml_atom_arg(ld, option)
        av === nothing && return false
        a, val = av
        xml_set_encoding(p, val) || return sgml2pl_error(ld, SGML_ERR_DOMAIN, "encoding", a)
    elseif _sgml_is(ld, option, :doctype, 1)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)
        if PL_is_variable(ld, a)
            p.enforce_outer_element = nothing
        else
            s = PL_get_wchars(ld, a, UInt32(CVT_ATOM), false)
            s === nothing && return sgml2pl_error(ld, SGML_ERR_TYPE, "atom_or_variable", a)

            p.enforce_outer_element = dtd_add_symbol(p.dtd::dtd, s)
        end
    elseif _sgml_is(ld, option, :xmlns, 1)
        a = PL_new_term_ref(ld)
        ns = ichar[]

        _PL_get_arg(ld, 1, option, a)
        uri = PL_get_wchars(ld, a, UInt32(CVT_ATOM | CVT_EXCEPTION), false)
        uri === nothing && return false

        xmlns_push(p, ns, uri)
    elseif _sgml_is(ld, option, :xmlns, 2)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)
        ns = PL_get_wchars(ld, a, UInt32(CVT_ATOM | CVT_EXCEPTION), false)
        ns === nothing && return false
        _PL_get_arg(ld, 2, option, a)
        uri = PL_get_wchars(ld, a, UInt32(CVT_ATOM | CVT_EXCEPTION), false)
        uri === nothing && return false

        xmlns_push(p, ns, uri)
    elseif _sgml_is(ld, option, :keep_prefix, 1)
        val = _sgml_bool_arg(ld, option)
        val === nothing && return false
        set_option_dtd(p.dtd::dtd, OPT_KEEP_PREFIX, val)
    else
        return sgml2pl_error(ld, SGML_ERR_DOMAIN, "sgml_parser_option", option)
    end

    return true
end

# PORT: sgml2pl.c file_location
"The nearest location at or above `l` that is in a file, else the outermost (sgml2pl.c)."
function file_location(p::dtd_parser, l::dtd_srcloc)::dtd_srcloc
    parent = l.parent
    while parent !== nothing && l.type != IN_FILE
        l = parent
        parent = l.parent
    end

    return l
end

# PORT: sgml2pl.c pl_get_sgml_parser as pl_get_sgml_parser2_va
# DIVERGES: (1), (2).
"`get_sgml_parser(+Parser, ?Option)` (sgml2pl.c)."
function pl_get_sgml_parser2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    option = PL__t0 + 1
    p = get_parser(gd, ld, PL__t0)
    p === nothing && return false

    if _sgml_is(ld, option, :charpos, 1)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)
        return PL_unify_integer(ld, a, file_location(p, p.startloc).charpos)
    elseif _sgml_is(ld, option, :line, 1)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)
        return PL_unify_integer(ld, a, file_location(p, p.startloc).line)
    elseif _sgml_is(ld, option, :charpos, 2)
        a = PL_new_term_ref(ld)

        if PL_get_arg(ld, 1, option, a) &&
            PL_unify_integer(ld, a, file_location(p, p.startloc).charpos) &&
            PL_get_arg(ld, 2, option, a) &&
            PL_unify_integer(ld, a, file_location(p, p.location).charpos)
            return true
        else
            return false
        end
    elseif _sgml_is(ld, option, :file, 1)
        l = file_location(p, p.location)
        file = l.name_file

        if l.type == IN_FILE && file !== nothing
            a = PL_new_term_ref(ld)

            _PL_get_arg(ld, 1, option, a)
            return PL_unify_wchars(ld, a, PL_ATOM, -1, file)
        end
    elseif _sgml_is(ld, option, :source, 1)
        pd = p.closure

        if pd !== nothing && pd.magic == PD_MAGIC
            source = pd.source
            if source !== nothing
                a = PL_new_term_ref(ld)

                _PL_get_arg(ld, 1, option, a)
                return PL_unify_stream(ld, a, source)
            end
        end
    elseif _sgml_is(ld, option, :dialect, 1)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)
        dialect = (p.dtd::dtd).dialect
        if dialect == DL_SGML
            return PL_unify_atom_chars(ld, a, codeunits("sgml"))
        elseif dialect == DL_HTML
            return PL_unify_atom_chars(ld, a, codeunits("html"))
        elseif dialect == DL_HTML5
            return PL_unify_atom_chars(ld, a, codeunits("html5"))
        elseif dialect == DL_XHTML
            return PL_unify_atom_chars(ld, a, codeunits("xhtml"))
        elseif dialect == DL_XHTML5
            return PL_unify_atom_chars(ld, a, codeunits("xhtml5"))
        elseif dialect == DL_XML
            return PL_unify_atom_chars(ld, a, codeunits("xml"))
        elseif dialect == DL_XMLNS
            return PL_unify_atom_chars(ld, a, codeunits("xmlns"))
        end
    elseif _sgml_is(ld, option, :event_class, 1)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)
        event_class = p.event_class
        if event_class == EV_EXPLICIT
            return PL_unify_atom_chars(ld, a, codeunits("explicit"))
        elseif event_class == EV_OMITTED
            return PL_unify_atom_chars(ld, a, codeunits("omitted"))
        elseif event_class == EV_SHORTTAG
            return PL_unify_atom_chars(ld, a, codeunits("shorttag"))
        elseif event_class == EV_SHORTREF
            return PL_unify_atom_chars(ld, a, codeunits("shortref"))
        end
    elseif _sgml_is(ld, option, :dtd, 1)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)

        return unify_dtd(gd, ld, a, p.dtd::dtd)
    elseif _sgml_is(ld, option, :doctype, 1)
        a = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, a)
        outer = p.enforce_outer_element
        if outer !== nothing
            return PL_unify_wchars(ld, a, PL_ATOM, -1, outer.name)
        else
            return true                                 # leave variable
        end
    elseif _sgml_is(ld, option, :allowed, 1)
        env_ = p.environments

        tail = PL_new_term_ref(ld)
        head = PL_new_term_ref(ld)
        tmp = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, option, tail)

        if env_ !== nothing
            while env_ !== nothing
                buf = dtd_element_ref[]                 # MAX_VISITED!
                n = state_allows_for(env_.state, buf, 256)

                for i in 1:n
                    rc = if buf[i] === CDATA_ELEMENT
                        PL_put_atom_chars(ld, tmp, codeunits("#pcdata"))
                    else
                        put_atom_wchars(
                            gd, ld, tmp, ((buf[i]::dtd_element).name::dtd_symbol).name
                        )
                    end

                    if !rc || !PL_unify_list(ld, tail, head, tail) ||
                        !PL_unify(ld, head, tmp)
                        return false
                    end
                end

                structure = (env_.element::dtd_element).structure
                (structure === nothing || !structure.omit_close) && break
                env_ = env_.parent
            end
        else
            outer = p.enforce_outer_element
            if outer !== nothing
                put_atom_wchars(gd, ld, tmp, outer.name)

                if !PL_unify_list(ld, tail, head, tail) || !PL_unify(ld, head, tmp)
                    return false
                end
            end
        end

        return PL_unify_nil(ld, tail)
    elseif _sgml_is(ld, option, :context, 1)
        tail = PL_new_term_ref(ld)
        head = PL_new_term_ref(ld)
        tmp = PL_new_term_ref(ld)
        env_ = p.environments

        _PL_get_arg(ld, 1, option, tail)

        while env_ !== nothing
            element = env_.element::dtd_element
            put_atom_wchars(gd, ld, tmp, (element.name::dtd_symbol).name)

            if !PL_unify_list(ld, tail, head, tail) || !PL_unify(ld, head, tmp)
                return false
            end
            env_ = env_.parent
        end

        return PL_unify_nil(ld, tail)
    else
        return sgml2pl_error(ld, SGML_ERR_DOMAIN, "parser_option", option)
    end

    return false
end

# ── DTD properties ───────────────────────────────────────────────────────────

# PORT: sgml2pl.c dtd_prop_internal_subset
"`internal_subset(Bool)`: the DTD was modified by the internal subset of a document (sgml2pl.c)."
function dtd_prop_internal_subset(
    ld::PL_local_data{T}, d::dtd, prop::term_t
)::Bool where {T}
    return PL_unify_bool(ld, prop, d.internal_subset)
end

# PORT: sgml2pl.c dtd_prop_doctype
"`doctype(DocType)` (sgml2pl.c)."
function dtd_prop_doctype(
    gd::PL_global_data{T}, ld::PL_local_data{T}, d::dtd, prop::term_t
)::Bool where {T}
    doctype = d.doctype
    doctype !== nothing && return PL_unify_wchars(ld, prop, PL_ATOM, -1, doctype)
    return false
end

# PORT: sgml2pl.c make_model_list
"Make `t` the model of the group members from `m` on, joined by the functor `f` (sgml2pl.c)."
function make_model_list(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, m::dtd_model, f::word
)::Bool where {T}
    next = m.next
    if next === nothing
        return put_model(gd, ld, t, m)
    else
        av = PL_new_term_refs(ld, 2)
        if av != 0 &&
            put_model(gd, ld, av + 0, m) &&
            make_model_list(gd, ld, av + 1, next, f) &&
            PL_cons_functor_v(ld, t, f, av)
            PL_reset_term_refs(ld, av)
            return true
        end

        return false
    end
end

# PORT: sgml2pl.c put_model
# DIVERGES: an unknown type (upstream `assert(0)`) is false.
"Make `t` the content model `m` (sgml2pl.c)."
function put_model(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, m::dtd_model
)::Bool where {T}
    rc = true
    mtype = m.type

    if mtype == MT_PCDATA
        rc = PL_put_atom(ld, t, mk_sym(T, Symbol("#pcdata")))
    elseif mtype == MT_ELEMENT
        element = m.content_element::dtd_element
        rc = put_atom_wchars(gd, ld, t, (element.name::dtd_symbol).name)
    else
        if mtype == MT_AND
            name = Symbol("&")
        elseif mtype == MT_SEQ
            name = Symbol(",")
        elseif mtype == MT_OR
            name = Symbol("|")
        else
            return false
        end
        f = PL_new_functor(ld, mk_sym(T, name), 2)
        group = m.content_group
        if group === nothing
            rc = PL_put_atom(ld, t, mk_sym(T, :empty))
        else
            rc = make_model_list(gd, ld, t, group, f)
        end
    end

    rc || return false                                  # card:

    cardinality = m.cardinality
    if cardinality == MC_OPT
        rc = PL_cons_functor_v(ld, t, PL_new_functor(ld, mk_sym(T, Symbol("?")), 1), t)
    elseif cardinality == MC_REP
        rc = PL_cons_functor_v(ld, t, PL_new_functor(ld, mk_sym(T, Symbol("*")), 1), t)
    elseif cardinality == MC_PLUS
        rc = PL_cons_functor_v(ld, t, PL_new_functor(ld, mk_sym(T, Symbol("+")), 1), t)
    end

    return rc
end

# PORT: sgml2pl.c put_content
"Make `t` the content of the element definition `def` (sgml2pl.c)."
function put_content(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, def::dtd_edef
)::Bool where {T}
    dtype = def.type
    if dtype == C_EMPTY
        return PL_put_atom(ld, t, mk_sym(T, :empty))
    elseif dtype == C_CDATA
        return PL_put_atom(ld, t, mk_sym(T, :cdata))
    elseif dtype == C_RCDATA
        return PL_put_atom(ld, t, mk_sym(T, :rcdata))
    elseif dtype == C_ANY
        return PL_put_atom(ld, t, mk_sym(T, :any))
    else
        content = def.content
        content !== nothing && return put_model(gd, ld, t, content)

        return true
    end
end

# PORT: sgml2pl.c dtd_prop_elements
"`elements(ListOfNames)` (sgml2pl.c)."
function dtd_prop_elements(
    gd::PL_global_data{T}, ld::PL_local_data{T}, d::dtd, prop::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, prop)
    head = PL_new_term_ref(ld)
    et = PL_new_term_ref(ld)

    e = d.elements
    while e !== nothing
        put_atom_wchars(gd, ld, et, (e.name::dtd_symbol).name)
        if !PL_unify_list(ld, tail, head, tail) || !PL_unify(ld, head, et)
            return false
        end
        e = e.next
    end

    return PL_unify_nil(ld, tail)
end

# PORT: sgml2pl.c get_element
# DIVERGES: returns the element, or `nothing` where upstream returns false.
"The element the atom `name` names in `d`, or `nothing` (sgml2pl.c)."
function get_element(
    gd::PL_global_data{T}, ld::PL_local_data{T}, d::dtd, name::term_t
)::Union{Nothing, dtd_element} where {T}
    s = PL_get_wchars(ld, name, UInt32(CVT_ATOM | CVT_EXCEPTION), false)
    s === nothing && return nothing

    id = dtd_find_symbol(d, s)
    id === nothing && return nothing

    return id.element
end

# PORT: sgml2pl.c dtd_prop_element
"`element(Name, Omit, Model)` (sgml2pl.c)."
function dtd_prop_element(
    gd::PL_global_data{T}, ld::PL_local_data{T}, d::dtd, name::term_t, omit::term_t,
    content::term_t
)::Bool where {T}
    model = PL_new_term_ref(ld)

    e = get_element(gd, ld, d, name)
    e === nothing && return false
    def = e.structure
    def === nothing && return false

    functor = PL_new_functor(ld, mk_sym(T, :omit), 2)
    if !PL_unify_termv(
        gd, ld, omit,
        (PL_FUNCTOR, functor,
            PL_ATOM, mk_sym(T, def.omit_open ? Symbol("true") : Symbol("false")),
            PL_ATOM, mk_sym(T, def.omit_close ? Symbol("true") : Symbol("false")))
    )
        return false
    end

    return put_content(gd, ld, model, def) && PL_unify(ld, content, model)
end

# PORT: sgml2pl.c dtd_prop_attributes
"`attributes(ElementName, ListOfAttributes)` (sgml2pl.c)."
function dtd_prop_attributes(
    gd::PL_global_data{T}, ld::PL_local_data{T}, d::dtd, ename::term_t, atts::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, atts)
    head = PL_new_term_ref(ld)
    elem = PL_new_term_ref(ld)

    e = get_element(gd, ld, d, ename)
    e === nothing && return false

    al = e.attributes
    while al !== nothing
        attribute = al.attribute::dtd_attr
        put_atom_wchars(gd, ld, elem, (attribute.name::dtd_symbol).name)

        if !PL_unify_list(ld, tail, head, tail) || !PL_unify(ld, head, elem)
            return false
        end
        al = al.next
    end

    return PL_unify_nil(ld, tail)
end

# PORT: sgml2pl.c plattrs
# DIVERGES: no sentinel row and no cached atom.
"The attribute types with a fixed name: type, name, list type (sgml2pl.c)."
const plattrs = (
    (AT_CDATA, :cdata, false),
    (AT_ENTITY, :entity, false),
    (AT_ENTITIES, :entity, true),
    (AT_ID, :id, false),
    (AT_IDREF, :idref, false),
    (AT_IDREFS, :idref, true),
    (AT_NAME, :name, false),
    (AT_NAMES, :name, true),
    (AT_NMTOKEN, :nmtoken, false),
    (AT_NMTOKENS, :nmtoken, true),
    (AT_NUMBER, :number, false),
    (AT_NUMBERS, :number, true),
    (AT_NUTOKEN, :nutoken, false),
    (AT_NUTOKENS, :nutoken, true),
    (AT_NOTATION, :notation, false)
)

# PORT: sgml2pl.c unify_attribute_type
# DIVERGES: an unknown type (upstream `assert(0)`) is false.
"Unify `type` with the type of the attribute `a` (sgml2pl.c)."
function unify_attribute_type(
    gd::PL_global_data{T}, ld::PL_local_data{T}, type::term_t, a::dtd_attr
)::Bool where {T}
    for (atype, name, islist) in plattrs
        if atype == a.type
            atom = mk_sym(T, name)

            if islist
                functor = PL_new_functor(ld, mk_sym(T, :list), 1)
                return PL_unify_termv(gd, ld, type, (PL_FUNCTOR, functor, PL_ATOM, atom))
            else
                return PL_unify_atom(ld, type, atom)
            end
        end
    end

    if a.type == AT_NAMEOF || a.type == AT_NOTATION
        tail = PL_new_term_ref(ld)
        head = PL_new_term_ref(ld)
        elem = PL_new_term_ref(ld)

        PL_unify_functor(
            ld, type, mk_sym(T, a.type == AT_NAMEOF ? :nameof : :notation), 1
        ) ||
            return false

        _PL_get_arg(ld, 1, type, tail)

        nl = a.typeex_nameof
        while nl !== nothing
            if !put_atom_wchars(gd, ld, elem, (nl.value::dtd_symbol).name) ||
                !PL_unify_list(ld, tail, head, tail) ||
                !PL_unify(ld, head, elem)
                return false
            end
            nl = nl.next
        end
        return PL_unify_nil(ld, tail)
    end

    return false
end

# PORT: sgml2pl.c unify_attribute_default
# DIVERGES: an unknown case (upstream `assert(0)`) is false; an `AT_NUMBER` default that is kept as a name unifies
# the symbol's address, as the union `att_def` gives it.
"Unify `defval` with the default of the attribute `a` (sgml2pl.c)."
function unify_attribute_default(
    ld::PL_local_data{T}, defval::term_t, a::dtd_attr
)::Bool where {T}
    def = a.def
    if def == AT_REQUIRED
        return PL_unify_atom_chars(ld, defval, codeunits("required"))
    elseif def == AT_CURRENT
        return PL_unify_atom_chars(ld, defval, codeunits("current"))
    elseif def == AT_CONREF
        return PL_unify_atom_chars(ld, defval, codeunits("conref"))
    elseif def == AT_IMPLIED
        return PL_unify_atom_chars(ld, defval, codeunits("implied"))
    elseif def == AT_DEFAULT || def == AT_FIXED
        v = PL_unify_functor(
            ld, defval, mk_sym(T, def == AT_DEFAULT ? :default : :fixed), 1
        )
        v || return false                               # common:

        tmp = PL_new_term_ref(ld)

        _PL_get_arg(ld, 1, defval, tmp)
        atype = a.type
        if atype == AT_CDATA
            cdata = a.att_def_cdata
            cdata === nothing && return false
            return PL_unify_wchars(ld, tmp, PL_ATOM, -1, cdata)
        elseif atype == AT_NAME || atype == AT_NMTOKEN || atype == AT_NAMEOF ||
            atype == AT_NOTATION
            name = a.att_def_name
            name === nothing && return false
            return PL_unify_wchars(ld, tmp, PL_ATOM, -1, name.name)
        elseif atype == AT_NUMBER
            name = a.att_def_name
            number = name === nothing ? a.att_def_number : _sgml_address(name)
            return PL_unify_integer(ld, tmp, number)
        end
        return false
    else
        return false
    end
end

# PORT: sgml2pl.c dtd_prop_attribute
"`attribute(ElementName, AttributeName, Type, Default)` (sgml2pl.c)."
function dtd_prop_attribute(
    gd::PL_global_data{T}, ld::PL_local_data{T}, d::dtd, ename::term_t, aname::term_t,
    type::term_t, def_value::term_t
)::Bool where {T}
    e = get_element(gd, ld, d, ename)
    e === nothing && return false
    achars = PL_get_wchars(ld, aname, UInt32(CVT_ATOM | CVT_EXCEPTION), false)
    achars === nothing && return false
    asym = dtd_find_symbol(d, achars)
    asym === nothing && return false

    al = e.attributes
    while al !== nothing
        attribute = al.attribute::dtd_attr
        if attribute.name === asym
            if unify_attribute_type(gd, ld, type, attribute) &&
                unify_attribute_default(ld, def_value, attribute)
                return true
            end

            return false
        end
        al = al.next
    end

    return false
end

# PORT: sgml2pl.c dtd_prop_entities
"`entities(ListOfEntityNames)` (sgml2pl.c)."
function dtd_prop_entities(
    gd::PL_global_data{T}, ld::PL_local_data{T}, d::dtd, list::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, list)
    head = PL_new_term_ref(ld)
    et = PL_new_term_ref(ld)

    e = d.entities
    while e !== nothing
        put_atom_wchars(gd, ld, et, (e.name::dtd_symbol).name)
        if !PL_unify_list(ld, tail, head, tail) || !PL_unify(ld, head, et)
            return false
        end
        e = e.next
    end

    return PL_unify_nil(ld, tail)
end

# ORIGINAL: `PL_unify_term(t, PL_FUNCTOR_CHARS, wrap, 1, PL_NWCHARS, (size_t)-1, s)`.
"Unify `t` with `wrap(A)`, `A` the atom of the text `s`."
function _sgml_unify_wrapped(
    gd::PL_global_data{T}, ld::PL_local_data{T}, t::term_t, wrap::String, s::ichars
)::Bool where {T}
    return PL_unify_termv(
        gd, ld, t,
        (PL_FUNCTOR_CHARS, codeunits(wrap), 1, PL_NWCHARS, -1, s)
    )
end

# PORT: sgml2pl.c dtd_prop_entity
# DIVERGES: an unknown content type (upstream `assert(0)`) is false.
"`entity(Name, Value)` (sgml2pl.c)."
function dtd_prop_entity(
    gd::PL_global_data{T}, ld::PL_local_data{T}, d::dtd, ename::term_t, value::term_t
)::Bool where {T}
    s = PL_get_wchars(ld, ename, UInt32(CVT_ATOM | CVT_EXCEPTION), false)
    s === nothing && return false

    id = dtd_find_symbol(d, s)
    id === nothing && return false
    e = id.entity
    e === nothing && return false

    etype = e.type
    if etype == ET_SYSTEM
        exturl = e.exturl
        exturl === nothing && return false
        return _sgml_unify_wrapped(gd, ld, value, "system", exturl)
    elseif etype == ET_PUBLIC
        extid = e.extid
        extid === nothing && return false
        exturl = e.exturl
        if exturl !== nothing
            return PL_unify_termv(
                gd, ld, value,
                (PL_FUNCTOR_CHARS, codeunits("public"), 2,
                    PL_NWCHARS, -1, extid,
                    PL_NWCHARS, -1, exturl)
            )
        else
            return PL_unify_termv(
                gd, ld, value,
                (PL_FUNCTOR_CHARS, codeunits("public"), 2,
                    PL_NWCHARS, -1, extid,
                    PL_VARIABLE)
            )
        end
    else                                                # ET_LITERAL and default
        evalue = e.value
        if evalue !== nothing
            content = e.content
            if content == EC_SGML
                return _sgml_unify_wrapped(gd, ld, value, "sgml", evalue)
            elseif content == EC_STARTTAG
                return _sgml_unify_wrapped(gd, ld, value, "start_tag", evalue)
            elseif content == EC_ENDTAG
                return _sgml_unify_wrapped(gd, ld, value, "end_tag", evalue)
            elseif content == EC_CDATA
                return PL_unify_wchars(ld, value, PL_ATOM, -1, evalue)
            elseif content == EC_SDATA
                return _sgml_unify_wrapped(gd, ld, value, "sdata", evalue)
            elseif content == EC_NDATA
                return _sgml_unify_wrapped(gd, ld, value, "ndata", evalue)
            elseif content == EC_PI
                return _sgml_unify_wrapped(gd, ld, value, "pi", evalue)
            end
            return false
        end
    end

    return false
end

# PORT: sgml2pl.c dtd_prop_notations
"`notations(ListOfNotationNames)` (sgml2pl.c)."
function dtd_prop_notations(
    gd::PL_global_data{T}, ld::PL_local_data{T}, d::dtd, list::term_t
)::Bool where {T}
    tail = PL_copy_term_ref(ld, list)
    head = PL_new_term_ref(ld)

    n = d.notations
    while n !== nothing
        name = (n.name::dtd_symbol).name
        if PL_unify_list(ld, tail, head, tail) &&
            PL_unify_wchars(ld, head, PL_ATOM, -1, name)
            n = n.next
            continue
        end

        return false
    end

    return PL_unify_nil(ld, tail)
end

# PORT: sgml2pl.c dtd_prop_notation
"`notation(Name, Description)` (sgml2pl.c)."
function dtd_prop_notation(
    gd::PL_global_data{T}, ld::PL_local_data{T}, d::dtd, nname::term_t, desc::term_t
)::Bool where {T}
    s = PL_get_wchars(ld, nname, UInt32(CVT_ATOM), false)
    s === nothing && return sgml2pl_error(ld, SGML_ERR_TYPE, "atom", nname)

    id = dtd_find_symbol(d, s)
    if id !== nothing
        n = d.notations
        while n !== nothing
            if n.name === id
                tail = PL_copy_term_ref(ld, desc)
                head = PL_new_term_ref(ld)

                system = n.system
                if system !== nothing
                    if !PL_unify_list(ld, tail, head, tail) ||
                        !_sgml_unify_wrapped(gd, ld, head, "system", system)
                        return false
                    end
                end
                public_id = n.public
                if public_id !== nothing
                    if !PL_unify_list(ld, tail, head, tail) ||
                        !_sgml_unify_wrapped(gd, ld, head, "public", public_id)
                        return false
                    end
                end

                return PL_unify_nil(ld, tail)
            end
            n = n.next
        end
    end

    return false
end

# PORT: sgml2pl.c dtd_props
# DIVERGES: (1): name and arity only, no sentinel; `pl_dtd_property` calls the function by position.
"The properties of `\$dtd_property/2`: name and arity (sgml2pl.c)."
const dtd_props = (
    (:doctype, 1),
    (:internal_subset, 1),
    (:elements, 1),
    (:element, 3),
    (:attributes, 2),
    (:attribute, 4),
    (:entities, 1),
    (:entity, 2),
    (:notations, 1),
    (:notation, 2)
)

# ORIGINAL: the call through `p->func` of `pl_dtd_property`, without a table of functions of different types.
"Call the property function of row `i` of `dtd_props` with the argument references from `a` on."
function _sgml_dtd_prop(
    gd::PL_global_data{T}, ld::PL_local_data{T}, d::dtd, i::Int, a::term_t
)::Bool where {T}
    i == 1 && return dtd_prop_doctype(gd, ld, d, a + 0)
    i == 2 && return dtd_prop_internal_subset(ld, d, a + 0)
    i == 3 && return dtd_prop_elements(gd, ld, d, a + 0)
    i == 4 && return dtd_prop_element(gd, ld, d, a + 0, a + 1, a + 2)
    i == 5 && return dtd_prop_attributes(gd, ld, d, a + 0, a + 1)
    i == 6 && return dtd_prop_attribute(gd, ld, d, a + 0, a + 1, a + 2, a + 3)
    i == 7 && return dtd_prop_entities(gd, ld, d, a + 0)
    i == 8 && return dtd_prop_entity(gd, ld, d, a + 0, a + 1)
    i == 9 && return dtd_prop_notations(gd, ld, d, a + 0)
    return dtd_prop_notation(gd, ld, d, a + 0, a + 1)
end

# PORT: sgml2pl.c pl_dtd_property as pl_dtd_property2_va
# DIVERGES: (1) (no `initprops`), (2).
"`\$dtd_property(+DTD, ?Property)` (sgml2pl.c)."
function pl_dtd_property2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    gd = _query_gd(ld)
    property = PL__t0 + 1

    d = get_dtd(gd, ld, PL__t0)
    d === nothing && return false

    for (k, (name, arity)) in enumerate(dtd_props)
        if _sgml_is(ld, property, name, arity)
            a = PL_new_term_refs(ld, arity)

            for i in 0:(arity - 1)
                _PL_get_arg(ld, i + 1, property, a + i)
            end

            return _sgml_dtd_prop(gd, ld, d, k, a)
        end
    end

    return sgml2pl_error(ld, SGML_ERR_DOMAIN, "dtd_property", property)
end

# ── catalog ──────────────────────────────────────────────────────────────────

# PORT: sgml2pl.c pl_sgml_register_catalog_file as pl_sgml_register_catalog_file2_va
# DIVERGES: (2).
"`_sgml_register_catalog_file(+File, +Location)` (sgml2pl.c)."
function pl_sgml_register_catalog_file2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    where_ = PL__t0 + 1

    fn = PL_get_wchars(ld, PL__t0, UInt32(CVT_ATOM | CVT_EXCEPTION), false)
    fn === nothing && return false
    bytes = PL_get_atom_chars(ld, where_)
    bytes === nothing && return sgml2pl_error(ld, SGML_ERR_TYPE, "atom", where_)
    w = _sgml_cstr(bytes)

    if w == "start"
        loc = CTL_START
    elseif w == "end"
        loc = CTL_END
    else
        return sgml2pl_error(ld, SGML_ERR_DOMAIN, "location", where_)
    end

    return register_catalog_file(fn, loc)
end

# ── install ──────────────────────────────────────────────────────────────────

# PORT: sgml2pl.c mkfunctor as _sgml_mkfunctor
# DIVERGES: the `FUNCTOR_*` statics depend on the database here, so the functor is looked up at each use.
_sgml_mkfunctor(ld::PL_local_data{T}, name::Symbol, arity::Int) where {T} =
    PL_new_functor(ld, mk_sym(T, name), arity)

# PORT: sgml2pl.c call_prolog
function call_prolog(pd::parser_data{T}, pred::Procedure{T}, av::term_t)::Bool where {T}
    gd, ld = pd.gd, pd.ld
    qid = PL_open_query(gd, ld, nothing, PL_Q_PASS_EXCEPTION, pred, av)
    rc = PL_next_solution(gd, ld, qid) != 0

    PL_close_query(ld, qid)

    if rc
        pd.exception = 0
    else
        pd.exception = PL_exception(ld, 0)
        if pd.exception != 0
            pd.stopped = true
        end
    end

    return rc
end

# PORT: sgml2pl.c call_begin
function call_begin(pd::parser_data{T}, pred::Procedure{T}, av::term_t)::Bool where {T}
    pd.in_begin += 1
    rc = call_prolog(pd, pred, av)
    pd.in_begin -= 1

    return rc
end

# PORT: sgml2pl.c end_frame
# (`on_xmlns_` and `on_decl` do not call it here, see there)
function end_frame(ld::PL_local_data{T}, fid::Int, ex::term_t)::Nothing where {T}
    if ex != 0
        PL_close_foreign_frame(ld, fid)
    else
        PL_discard_foreign_frame(ld, fid)
    end
    return nothing
end

# PORT: sgml2pl.c reset_url_cache
# (the `url_cache` of the parser data is `cache_url` and `cache_canonical`, both of length `URL_CACHE`)
function reset_url_cache(pd::parser_data{T})::Nothing where {T}
    for i in 1:URL_CACHE
        pd.cache_url[i] = nothing
        a = pd.cache_canonical[i]
        a === nothing || PL_unregister_atom(pd.ld, a)
        pd.cache_canonical[i] = nothing
    end
    return nothing
end

# PORT: sgml2pl.c put_url as _same_url
# The `cache[i].url == url` test of the C: the same text object, not equal text.
_same_url(a::Union{Nothing, ichars}, b::ichars)::Bool =
    a !== nothing && parent(a) === parent(b) && _url_offset(a) == _url_offset(b)

# PORT: sgml2pl.c put_url as _url_offset
_url_offset(a::Vector{ichar})::Int = 0
_url_offset(a::SubArray)::Int = first(a.indices[1]) - 1

# PORT: sgml2pl.c put_url
# Store the url-part of a name-space qualifier in `t`: `xml:xmlns(-Canonical, +Full)` (the `urlns` call-back)
# resolves it to a canonical namespace, with a small cache.
function put_url(p::dtd_parser{parser_data{T}}, t::term_t, url::ichars)::Bool where {T}
    pd = p.closure::parser_data{T}
    gd, ld = pd.gd, pd.ld

    pd.on_urlns === nothing && return put_atom_wchars(gd, ld, t, url)

    for i in 1:URL_CACHE
        if _same_url(pd.cache_url[i], url)                  # cache hit
            a = pd.cache_canonical[i]
            if a !== nothing                                # and a canonical value
                return PL_put_atom(ld, t, a)
            else
                return put_atom_wchars(gd, ld, t, url)
            end
        end
    end
    # shift the cache
    old = pd.cache_canonical[URL_CACHE]
    old === nothing || PL_unregister_atom(ld, old)
    for i in URL_CACHE:-1:2
        pd.cache_url[i] = pd.cache_url[i - 1]
        pd.cache_canonical[i] = pd.cache_canonical[i - 1]
    end
    pd.cache_url[1] = url
    pd.cache_canonical[1] = nothing

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        av = PL_new_term_refs(ld, 3)

        rc = put_atom_wchars(gd, ld, av + 0, url) && unify_parser(gd, ld, av + 2, p)

        a = nothing
        if rc &&
            PL_call_predicate(gd, ld, nothing, PL_Q_NORMAL, pd.on_urlns::Procedure{T}, av)
            a = PL_get_atom(ld, av + 1)
        end
        if a !== nothing
            PL_register_atom(ld, a)
            pd.cache_canonical[1] = a
            PL_put_atom(ld, t, a)
        elseif rc
            rc = put_atom_wchars(gd, ld, t, url)
        end
        PL_discard_foreign_frame(ld, fid)

        return rc
    end

    return false
end

# PORT: sgml2pl.c put_attribute_name
function put_attribute_name(
    p::dtd_parser{parser_data{T}}, t::term_t, nm::dtd_symbol
)::Bool where {T}
    pd = p.closure::parser_data{T}
    gd, ld = pd.gd, pd.ld
    d = p.dtd::dtd
    if d.dialect == DL_XMLNS
        _, loc, url, prefix = xmlns_resolve_attribute(p, nm)
        if url !== nothing
            if d.keep_prefix
                # creates ns(prefix,url):local
                pre = prefix === nothing ? ichar[] : prefix
                PL_put_variable(ld, t)
                return PL_unify_term(gd, ld, t, PL_FUNCTOR, _sgml_mkfunctor(ld, :(:), 2),
                    PL_FUNCTOR, _sgml_mkfunctor(ld, :ns, 2),
                    PL_NWCHARS, istrlen(pre), pre,
                    PL_NWCHARS, istrlen(url), url,
                    PL_NWCHARS, istrlen(loc), loc)
            else
                av = PL_new_term_refs(ld, 2)
                return av != 0 &&
                       put_url(p, av + 0, url) &&
                       put_atom_wchars(gd, ld, av + 1, loc) &&
                       PL_cons_functor_v(ld, t, _sgml_mkfunctor(ld, :(:), 2), av)
            end
        else
            return put_atom_wchars(gd, ld, t, loc)
        end
    else
        return put_atom_wchars(gd, ld, t, nm.name)
    end
end

# PORT: sgml2pl.c put_element_name
function put_element_name(
    p::dtd_parser{parser_data{T}}, t::term_t, e::dtd_element
)::Bool where {T}
    pd = p.closure::parser_data{T}
    gd, ld = pd.gd, pd.ld
    d = p.dtd::dtd

    if d.dialect == DL_XMLNS
        @assert (p.environments::sgml_environment).element === e
        _, localname, url, prefix = xmlns_resolve_element(p)
        loc = localname::ichars                 # set: the environment is there

        if url !== nothing
            if d.keep_prefix
                # creates ns(prefix,url):local
                pre = prefix === nothing ? ichar[] : prefix
                return PL_unify_term(gd, ld, t, PL_FUNCTOR, _sgml_mkfunctor(ld, :(:), 2),
                    PL_FUNCTOR, _sgml_mkfunctor(ld, :ns, 2),
                    PL_NWCHARS, istrlen(pre), pre,
                    PL_NWCHARS, istrlen(url), url,
                    PL_NWCHARS, istrlen(loc), loc)
            else
                av = PL_new_term_refs(ld, 2)
                return av != 0 &&
                       put_url(p, av + 0, url) &&
                       put_atom_wchars(gd, ld, av + 1, loc) &&
                       PL_cons_functor_v(ld, t, _sgml_mkfunctor(ld, :(:), 2), av)
            end
        else
            return put_atom_wchars(gd, ld, t, loc)
        end
    else
        return put_atom_wchars(gd, ld, t, (e.name::dtd_symbol).name)
    end
end

# PORT: sgml2pl.c istrblank
# The text from the first white space character on, or `nothing`.
function istrblank(s::ichars)::Union{Nothing, ichars}
    i = 1
    while sgml_at(s, i) != 0
        if ccall(:iswspace, Cint, (Cuint,), sgml_at(s, i)) != 0
            return @view s[i:end]
        end
        i += 1
    end

    return nothing
end

# PORT: sgml2pl.c unify_listval
# `errno` is not cleared before `wcstol`, as in C (SIZEOF_LONG is 8: the `wcstoll` branch is not ported).
function unify_listval(
    p::dtd_parser{parser_data{T}}, t::term_t, type::Int, len::Int, text::ichars
)::Bool where {T}
    pd = p.closure::parser_data{T}
    ld = pd.ld
    if type == AT_NUMBERS && (p.dtd::dtd).number_mode == NU_INTEGER
        w = _sgml_wcs(text)
        e = Ref{Ptr{Cwchar_t}}(C_NULL)
        v = Clong(0)
        used = 0
        err = Cint(0)
        GC.@preserve w begin
            v = ccall(:wcstol, Clong, (Ptr{Cwchar_t}, Ptr{Ptr{Cwchar_t}}, Cint), w, e, 10)
            err = Libc.errno()
            used = Int(e[] - pointer(w)) >> 2
        end
        if used == len && err != Libc.ERANGE
            return PL_unify_integer(ld, t, Int(v))
        end
        # TBD: Error!?
    end

    return PL_unify_wchars(ld, t, PL_ATOM, len, text)
end

# PORT: sgml2pl.c put_att_text
function put_att_text(
    p::dtd_parser{parser_data{T}}, t::term_t, a::sgml_attribute
)::Bool where {T}
    ld = (p.closure::parser_data{T}).ld
    text = a.value_textW
    if text !== nothing
        PL_put_variable(ld, t)
        return PL_unify_wchars(ld, t, p.att_rep, a.value_number, text)
    else
        return false
    end
end

# PORT: sgml2pl.c put_attribute_value
function put_attribute_value(
    p::dtd_parser{parser_data{T}}, t::term_t, a::sgml_attribute
)::Bool where {T}
    ld = (p.closure::parser_data{T}).ld
    def = a.definition::dtd_attr
    if def.type == AT_CDATA
        return put_att_text(p, t, a)
    elseif def.type == AT_NUMBER
        if !put_att_text(p, t, a)
            return PL_put_int64(ld, t, a.value_number)
        end
        return true
    else                                                    # multi-valued attribute
        text = a.value_textW
        if def.islist && text !== nothing
            val::ichars = text

            PL_put_variable(ld, t)
            head = PL_new_term_ref(ld)
            head == 0 && return false
            tail = PL_copy_term_ref(ld, t)
            tail == 0 && return false

            e = istrblank(val)
            while e !== nothing
                n = length(val) - length(e)                 # e - val
                if n != 0                                   # else skip spaces
                    if !PL_unify_list(ld, tail, head, tail) ||
                        !unify_listval(p, head, def.type, n, val)
                        return false
                    end
                end
                val = @view e[2:end]
                e = istrblank(val)
            end

            return PL_unify_list(ld, tail, head, tail) &&
                   unify_listval(p, head, def.type, istrlen(val), val) &&
                   PL_unify_nil(ld, tail)
        else
            return put_att_text(p, t, a)
        end
    end
end

# PORT: sgml2pl.c put_tag_position
# Produce a tag-location as `file:char-char`.
function put_tag_position(p::dtd_parser{parser_data{T}}, pos::term_t)::Bool where {T}
    pd = p.closure::parser_data{T}
    gd, ld = pd.gd, pd.ld
    l = p.startloc
    file = l.name_file

    if l.type == IN_FILE && file !== nothing
        PL_put_variable(ld, pos)
        return PL_unify_term(gd, ld, pos,
            PL_FUNCTOR, _sgml_mkfunctor(ld, :(:), 2),
            PL_NWCHARS, istrlen(file), file,
            PL_FUNCTOR, _sgml_mkfunctor(ld, :-, 2),
            PL_LONG, l.charpos,
            PL_LONG, p.location.charpos)
    end

    return false
end

# PORT: sgml2pl.c unify_attribute_list
function unify_attribute_list(p::dtd_parser{parser_data{T}}, alist::term_t,
    argc::Int, argv::Vector{sgml_attribute})::Bool where {T}
    pd = p.closure::parser_data{T}
    ld = pd.ld
    tail = PL_copy_term_ref(ld, alist)
    h = PL_new_term_ref(ld)
    a = PL_new_term_refs(ld, 2)

    for i in 1:argc
        att = argv[i]
        if !put_attribute_name(p, a + 0, (att.definition::dtd_attr).name::dtd_symbol) ||
            !put_attribute_value(p, a + 1, att) ||
            !PL_cons_functor_v(ld, a, _sgml_mkfunctor(ld, :(=), 2), a) ||
            !PL_unify_list(ld, tail, h, tail) ||
            !PL_unify(ld, h, a)
            return false
        end
    end

    if pd.positions && put_tag_position(p, a + 1)
        PL_put_atom(ld, a, mk_sym(T, Symbol("#position")))

        if !PL_cons_functor_v(ld, a, _sgml_mkfunctor(ld, :(=), 2), a) ||
            !PL_unify_list(ld, tail, h, tail) ||
            !PL_unify(ld, h, a)
            return false
        end
    end

    if PL_unify_nil(ld, tail)
        PL_reset_term_refs(ld, tail)

        return true
    end

    return false
end

# The call-backs. DIVERGES (named once): `PL_STRINGS_MARK`/`PL_STRINGS_RELEASE` around them are dropped (the
# texts read here are owned values); the C function `on_x` is the method `sgml_on_x(pd, p, ...)` of parser.jl.

# PORT: sgml2pl.c on_begin_
function on_begin_(p::dtd_parser{parser_data{T}}, e::dtd_element,
    argc::Int, argv::Vector{sgml_attribute})::Bool where {T}
    pd = p.closure::parser_data{T}
    gd, ld = pd.gd, pd.ld

    pd.stopped && return true

    if pd.tail != 0
        content = PL_new_term_ref(ld)                       # element content
        alist = PL_new_term_ref(ld)                         # attribute list
        et = PL_new_term_ref(ld)                            # element structure
        h = PL_new_term_ref(ld)

        if h == 0 ||
            !put_element_name(p, h, e) ||
            !unify_attribute_list(p, alist, argc, argv) ||
            !PL_unify_term(gd, ld, et,
                PL_FUNCTOR, _sgml_mkfunctor(ld, :element, 3),
                PL_TERM, h,
                PL_TERM, alist,
                PL_TERM, content)
            pd.exception = PL_exception(ld, 0)
            return false
        end

        if PL_unify_list(ld, pd.tail, h, pd.tail) && PL_unify(ld, h, et)
            pd.stack = env(pd.tail, pd.stack)

            pd.tail = content
            PL_reset_term_refs(ld, alist)

            return true
        end

        pd.exception = PL_exception(ld, 0)
        return false
    end

    on_begin_pred = pd.on_begin
    if on_begin_pred !== nothing
        fid = PL_open_foreign_frame(ld)
        if fid != 0
            av = PL_new_term_refs(ld, 3)

            rc =
                put_element_name(p, av + 0, e) &&
                unify_attribute_list(p, av + 1, argc, argv) &&
                unify_parser(gd, ld, av + 2, p) &&
                call_begin(pd, on_begin_pred, av)

            PL_discard_foreign_frame(ld, fid)
            rc && return true
        end

        pd.exception = PL_exception(ld, 0)
        return false
    end

    return true
end

# PORT: sgml2pl.c on_end as sgml_on_end_element
function sgml_on_end_element(
    pd::parser_data{T}, p::dtd_parser{parser_data{T}}, e::dtd_element
)::Bool where {T}
    gd, ld = pd.gd, pd.ld

    pd.stopped && return true

    on_end_pred = pd.on_end
    if on_end_pred !== nothing
        fid = PL_open_foreign_frame(ld)
        if fid != 0
            av = PL_new_term_refs(ld, 2)

            rc =
                put_element_name(p, av + 0, e) &&
                unify_parser(gd, ld, av + 1, p) &&
                call_prolog(pd, on_end_pred, av)

            PL_discard_foreign_frame(ld, fid)
            rc && @goto ok
        end

        pd.exception = PL_exception(ld, 0)
        pd.exception != 0 && return false
    end

    @label ok
    if pd.tail != 0 && !pd.stopped
        PL_unify_nil(ld, pd.tail) || return false
        PL_reset_term_refs(ld, pd.tail)
        pd.tail = 0

        st = pd.stack
        if st !== nothing
            parent_env = st.parent

            pd.tail = st.tail
            pd.stack = parent_env
        else
            if pd.stopat == SA_CONTENT
                pd.stopped = true
            end
        end
    end

    if pd.stopat == SA_ELEMENT && (p.environments::sgml_environment).parent === nothing
        pd.stopped = true
    end

    return true
end

# PORT: sgml2pl.c on_entity_
function on_entity_(
    p::dtd_parser{parser_data{T}}, e::Union{Nothing, dtd_entity}, chr::Int
)::Bool where {T}
    pd = p.closure::parser_data{T}
    gd, ld = pd.gd, pd.ld

    pd.stopped && return true

    on_entity_pred = pd.on_entity
    if on_entity_pred !== nothing
        fid = PL_open_foreign_frame(ld)
        if fid != 0
            av = PL_new_term_refs(ld, 2)

            rc = if e !== nothing
                put_atom_wchars(gd, ld, av + 0, (e.name::dtd_symbol).name)
            else
                PL_put_integer(ld, av + 0, chr)
            end

            if rc
                rc =
                    unify_parser(gd, ld, av + 1, p) &&
                    call_prolog(pd, on_entity_pred, av)
            end

            PL_discard_foreign_frame(ld, fid)
            rc && return true
        end

        pd.exception = PL_exception(ld, 0)
        return false
    end

    if pd.tail != 0
        h = PL_new_term_ref(ld)

        if h == 0 || !PL_unify_list(ld, pd.tail, h, pd.tail)
            pd.exception = PL_exception(ld, 0)
            return false
        end

        rc = if e !== nothing
            PL_unify_term(gd, ld, h,
                PL_FUNCTOR, _sgml_mkfunctor(ld, :entity, 1),
                PL_NWCHARS, -1, (e.name::dtd_symbol).name)
        else
            PL_unify_term(gd, ld, h,
                PL_FUNCTOR, _sgml_mkfunctor(ld, :entity, 1),
                PL_INT, chr)
        end

        PL_reset_term_refs(ld, h)
        if !rc
            pd.exception = PL_exception(ld, 0)
        end

        return rc
    end

    return true
end

# PORT: sgml2pl.c on_data_
function on_data_(
    p::dtd_parser{parser_data{T}}, type::Int, len::Int, data::ichars
)::Bool where {T}
    pd = p.closure::parser_data{T}
    gd, ld = pd.gd, pd.ld

    on_cdata_pred = pd.on_cdata
    if on_cdata_pred !== nothing
        fid = PL_open_foreign_frame(ld)
        if fid != 0
            av = PL_new_term_refs(ld, 2)

            rc =
                PL_unify_wchars(ld, av + 0, PL_ATOM, len, data) &&
                unify_parser(gd, ld, av + 1, p) &&
                call_prolog(pd, on_cdata_pred, av)

            PL_discard_foreign_frame(ld, fid)
            rc && return true
        end

        pd.exception = PL_exception(ld, 0)
        return false
    end

    if pd.tail != 0 && !pd.stopped
        h = PL_new_term_ref(ld)

        if PL_unify_list(ld, pd.tail, h, pd.tail)
            rval = true
            a = h

            if type == EC_CDATA
                a = h
            elseif type == EC_SDATA
                a = PL_new_term_ref(ld)
                rval = PL_unify_term(
                    gd, ld, h, PL_FUNCTOR, _sgml_mkfunctor(ld, :sdata, 1), PL_TERM, a
                )
            elseif type == EC_NDATA
                a = PL_new_term_ref(ld)
                rval = PL_unify_term(
                    gd, ld, h, PL_FUNCTOR, _sgml_mkfunctor(ld, :ndata, 1), PL_TERM, a
                )
            else
                rval = false
                @assert false
            end

            if rval
                rval = PL_unify_wchars(ld, a, p.cdata_rep, len, data)
            end

            if rval
                PL_reset_term_refs(ld, h)
                return true
            else
                pd.exception = PL_exception(ld, 0)
            end
        end
    end

    return false
end

# PORT: sgml2pl.c on_cdata as sgml_on_data
sgml_on_data(
    pd::parser_data{T}, p::dtd_parser{parser_data{T}}, type::Int, len::Int, data::ichars
) where {T} =
    on_data(p, type, len, data)

# PORT: sgml2pl.c can_end_omitted
function can_end_omitted(p::dtd_parser)::Bool
    en = p.environments
    while en !== nothing
        e = en.element::dtd_element

        st = e.structure
        (st !== nothing && st.omit_close) || return false
        en = en.parent
    end

    return true
end

# ORIGINAL: `l->name.file`, read as the union it is: either member, or `nothing` for NULL.
"The name of the location `l`, a file or an entity."
_sgml_location_name(l::dtd_srcloc)::Union{Nothing, Vector{ichar}} =
    l.name_file === nothing ? l.name_entity : l.name_file

# PORT: sgml2pl.c on_error_
function on_error_(p::dtd_parser{parser_data{T}}, error::dtd_error)::Bool where {T}
    pd = p.closure::parser_data{T}
    gd, ld = pd.gd, pd.ld

    pd.stopped && return true

    if pd.stopat == SA_ELEMENT &&
        (error.minor == ERC_NOT_OPEN || error.minor == ERC_NOT_ALLOWED) &&
        can_end_omitted(p)
        end_document_dtd_parser(p)
        sgml_cplocation(p.location, p.startloc)
        pd.stopped = true
        return true
    end

    severity = "error"
    if error.severity == ERS_STYLE
        pd.error_mode != EM_STYLE && return true
        severity = "informational"
    elseif error.severity == ERS_WARNING
        pd.warnings += 1
        severity = "warning"
    else
        pd.errors += 1
        severity = "error"
    end
    severity_chars = Vector{UInt8}(codeunits(severity))

    message = error.plain_message::Vector{ichar}

    on_error_pred = pd.on_error
    if on_error_pred !== nothing                            # msg, parser
        fid = PL_open_foreign_frame(ld)
        if fid != 0
            av = PL_new_term_refs(ld, 3)

            rc =
                PL_put_atom_chars(ld, av + 0, severity_chars) &&
                PL_unify_wchars(ld, av + 1, PL_ATOM, istrlen(message), message) &&
                unify_parser(gd, ld, av + 2, p) &&
                call_prolog(pd, on_error_pred, av)
            PL_discard_foreign_frame(ld, fid)
            rc && return true
        end
        pd.exception = PL_exception(ld, 0)
        return false
    elseif pd.error_mode != EM_QUIET
        fid = PL_open_foreign_frame(ld)
        if fid != 0
            rc = true
            l = file_location(p, p.startloc)
            file = _sgml_location_name(l)

            if pd.max_errors == 0
                ex = PL_new_term_ref(ld)
                pos = PL_new_term_ref(ld)

                if file !== nothing
                    rc = PL_unify_term(gd, ld, pos,
                        PL_FUNCTOR, _sgml_mkfunctor(ld, :file, 4),
                        PL_NWCHARS, istrlen(file), file,
                        PL_INT, l.line,
                        PL_INT, l.linepos,
                        PL_INT64, l.charpos)
                end
                if rc
                    rc = PL_unify_term(gd, ld, ex,
                        PL_FUNCTOR, _sgml_mkfunctor(ld, :error, 2),
                        PL_FUNCTOR, _sgml_mkfunctor(ld, :syntax_error, 1),
                        PL_NWCHARS, istrlen(message), message,
                        PL_TERM, pos)
                end
                if rc
                    rc = PL_raise_exception(ld, ex)
                end
                PL_close_foreign_frame(ld, fid)
            else
                pred = PL_predicate(ld, "print_message", 2, "user")
                av = PL_new_term_refs(ld, 2)
                src = PL_new_term_ref(ld)
                parser = PL_new_term_ref(ld)

                rc =
                    unify_parser(gd, ld, parser, p) &&
                    PL_put_atom_chars(ld, av + 0, severity_chars)

                if rc
                    if file !== nothing
                        rc = put_atom_wchars(gd, ld, src, file)         # l->name.file or l->name.entity
                    else
                        PL_put_nil(ld, src)
                    end
                end

                if rc
                    rc = PL_unify_term(gd, ld, av + 1,
                        PL_FUNCTOR_CHARS, codeunits("sgml"), 4,
                        PL_TERM, parser,
                        PL_TERM, src,
                        PL_INT, l.line,
                        PL_NWCHARS, istrlen(message), message)
                end

                if rc
                    rc = PL_call_predicate(gd, ld, nothing, PL_Q_NODEBUG, pred, av)
                end

                PL_discard_foreign_frame(ld, fid)
            end

            rc && return true
        end

        pd.exception = PL_exception(ld, 0)
        return false
    end

    return true
end

# PORT: sgml2pl.c on_xmlns_
# DIVERGES: the C calls `end_frame` and then discards the same frame a second time; the frame is
# discarded once here.
function on_xmlns_(
    p::dtd_parser{parser_data{T}}, ns::Union{Nothing, dtd_symbol}, url::dtd_symbol
)::Bool where {T}
    pd = p.closure::parser_data{T}
    gd, ld = pd.gd, pd.ld

    pd.stopped && return true

    on_xmlns_pred = pd.on_xmlns
    if on_xmlns_pred !== nothing
        fid = PL_open_foreign_frame(ld)
        av = fid != 0 ? PL_new_term_refs(ld, 3) : 0
        if fid != 0 && av != 0
            rc = true
            if ns !== nothing
                rc = put_atom_wchars(gd, ld, av + 0, ns.name)
            else
                PL_put_nil(ld, av + 0)
            end

            if rc
                rc =
                    put_atom_wchars(gd, ld, av + 1, url.name) &&
                    unify_parser(gd, ld, av + 2, p) &&
                    call_prolog(pd, on_xmlns_pred, av)
            end
            PL_discard_foreign_frame(ld, fid)
            rc && return true
        end

        pd.exception = PL_exception(ld, 0)
        return false
    end

    return true
end

# PORT: sgml2pl.c on_pi as sgml_on_pi
function sgml_on_pi(
    pd::parser_data{T}, p::dtd_parser{parser_data{T}}, pi_::ichars
)::Bool where {T}
    gd, ld = pd.gd, pd.ld

    pd.stopped && return true

    on_pi_pred = pd.on_pi
    if on_pi_pred !== nothing
        fid = PL_open_foreign_frame(ld)
        if fid != 0
            av = PL_new_term_refs(ld, 2)

            rc =
                put_atom_wchars(gd, ld, av + 0, pi_) &&
                unify_parser(gd, ld, av + 1, p) &&
                call_prolog(pd, on_pi_pred, av)

            PL_discard_foreign_frame(ld, fid)
            rc && return true
        end

        pd.exception = PL_exception(ld, 0)
        return false
    end

    if pd.tail != 0
        h = PL_new_term_ref(ld)

        if h == 0 || !PL_unify_list(ld, pd.tail, h, pd.tail)
            pd.exception = PL_exception(ld, 0)
            return false
        end

        if !PL_unify_term(gd, ld, h,
            PL_FUNCTOR, _sgml_mkfunctor(ld, :pi, 1),
            PL_NWCHARS, istrlen(pi_), pi_)
            pd.exception = PL_exception(ld, 0)
            return false
        end

        PL_reset_term_refs(ld, h)
    end

    return true
end

# PORT: sgml2pl.c on_decl as sgml_on_decl
# DIVERGES: the frame is discarded once, as in `on_xmlns_`.
function sgml_on_decl(
    pd::parser_data{T}, p::dtd_parser{parser_data{T}}, decl::ichars
)::Bool where {T}
    gd, ld = pd.gd, pd.ld

    pd.stopped && return true

    on_decl_pred = pd.on_decl
    if on_decl_pred !== nothing
        fid = PL_open_foreign_frame(ld)
        av = fid != 0 ? PL_new_term_refs(ld, 2) : 0
        if fid != 0 && av != 0
            rc =
                put_atom_wchars(gd, ld, av + 0, decl) &&
                unify_parser(gd, ld, av + 1, p) &&
                call_prolog(pd, on_decl_pred, av)
            PL_discard_foreign_frame(ld, fid)
            rc && return true
        end

        pd.exception = PL_exception(ld, 0)
        return false
    end

    if pd.stopat == SA_DECL
        pd.stopped = true
    end

    return true
end

# PORT: sgml2pl.c on_begin as sgml_on_begin_element
sgml_on_begin_element(pd::parser_data{T}, p::dtd_parser{parser_data{T}}, e::dtd_element,
    atts::Vector{sgml_attribute}) where {T} = on_begin_(p, e, length(atts), atts)

# PORT: sgml2pl.c on_data
on_data(p::dtd_parser{parser_data{T}}, type::Int, len::Int, data::ichars) where {T} =
    on_data_(p, type, len, data)

# PORT: sgml2pl.c on_entity as sgml_on_entity
sgml_on_entity(pd::parser_data{T}, p::dtd_parser{parser_data{T}},
    e::Union{Nothing, dtd_entity},
    chr::Int) where {T} = on_entity_(p, e, chr)

# PORT: sgml2pl.c on_error as sgml_on_error
sgml_on_error(
    pd::parser_data{T}, p::dtd_parser{parser_data{T}}, error::dtd_error
) where {T} =
    on_error_(p, error)

# PORT: sgml2pl.c on_xmlns as sgml_on_xmlns
sgml_on_xmlns(pd::parser_data{T}, p::dtd_parser{parser_data{T}},
    ns::Union{Nothing, dtd_symbol},
    url::dtd_symbol) where {T} = on_xmlns_(p, ns, url)

# ── the parser as an output stream ───────────────────────────────────────────

# PORT: sgml2pl.c sgml_stream_functions
# DIVERGES: the function set is the filter record of an `Sfilterfunctions` stream; it holds the parser data
# (the C handle). No read, seek or control function (the defaults are the NULL pointers).
mutable struct sgml_stream_functions{T} <: AbstractSfilter
    pd::parser_data{T}
end

# PORT: sgml2pl.c write_parser as Sfilter_write
function Sfilter_write(
    ctx::sgml_stream_functions{T}, mem::Vector{UInt8}, from::Int, size::Int
)::Int where {T}
    pd = ctx.pd
    p = pd.parser

    if p === nothing || p.magic != SGML_PARSER_MAGIC
        Libc.errno(Libc.EINVAL)
        return -1
    end

    if (pd.errors > pd.max_errors && pd.max_errors >= 0) || pd.stopped
        Libc.errno(Libc.EIO)
        return -1
    end

    for i in from:(from + size - 1)
        putchar_dtd_parser(p, Int(mem[i]))
        pd.exception != 0 && break
    end

    return size
end

# PORT: sgml2pl.c close_parser as Sfilter_close
function Sfilter_close(ctx::sgml_stream_functions{T})::Int where {T}
    pd = ctx.pd
    p = pd.parser

    if p === nothing || p.magic != SGML_PARSER_MAGIC
        Libc.errno(Libc.EINVAL)
        return -1
    end

    if pd.tail != 0
        PL_unify_nil(pd.ld, pd.tail) || return -1           # resource error
    end

    if p.dmode == DM_DTD
        (p.dtd::dtd).implicit = false                       # assume we loaded a DTD
    end

    if pd.free_on_close
        free_dtd_parser(p)
    else
        p.closure = nothing
    end

    return 0
end

# PORT: sgml2pl.c new_parser_data
function new_parser_data(gd::PL_global_data{T}, ld::PL_local_data{T},
    p::dtd_parser{parser_data{T}})::parser_data{T} where {T}
    pd = parser_data{T}(gd, ld)
    pd.magic = PD_MAGIC
    pd.parser = p
    pd.max_errors = MAX_ERRORS
    pd.max_warnings = MAX_WARNINGS
    pd.error_mode = EM_PRINT
    pd.exception = 0
    p.closure = pd

    return pd
end

# PORT: sgml2pl.c new_parser_data as _copy_parser_data
# `*pd = *oldpd` of a recursive `sgml_parse/2`, with `in_begin` 0 and an empty `url_cache` after it.
function _copy_parser_data(o::parser_data{T})::parser_data{T} where {T}
    pd = parser_data{T}(o.gd, o.ld)
    pd.magic = o.magic
    pd.parser = o.parser
    pd.warnings = o.warnings
    pd.errors = o.errors
    pd.max_errors = o.max_errors
    pd.max_warnings = o.max_warnings
    pd.error_mode = o.error_mode
    pd.positions = o.positions
    pd.exception = o.exception
    pd.on_begin = o.on_begin
    pd.on_end = o.on_end
    pd.on_cdata = o.on_cdata
    pd.on_entity = o.on_entity
    pd.on_pi = o.on_pi
    pd.on_xmlns = o.on_xmlns
    pd.on_urlns = o.on_urlns
    pd.on_error = o.on_error
    pd.on_decl = o.on_decl
    pd.stopat = o.stopat
    pd.stopped = o.stopped
    pd.source = o.source
    pd.list = o.list
    pd.tail = o.tail
    pd.stack = o.stack
    pd.free_on_close = o.free_on_close
    return pd
end

# PORT: sgml2pl.c open_dtd_options
const open_dtd_options = (PL_option_t(:dialect, OPT_TERM),)

# PORT: sgml2pl.c pl_open_dtd as pl_open_dtd3_va
# (PL_register_foreign("open_dtd", 3, pl_open_dtd, 0))
# DIVERGES: varargs; `PL_open_stream` is `PL_unify_stream`.
"`open_dtd(+DTD, +Options, -Stream)`: a stream that reads declarations into `DTD` (sgml2pl.c)."
function pl_open_dtd3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ref, options, stream = PL__t0, PL__t0 + 1, PL__t0 + 2
    gd = _query_gd(ld)

    d = get_dtd(gd, ld, ref)
    d === nothing && return FFALSE
    dl = DL_SGML

    values = PL_scan_options(ld, options, 0, "dtd_option", open_dtd_options)
    values === nothing && return FFALSE
    dialect = values[1]
    if dialect isa Int && dialect != 0
        dia = PL_get_atom_chars(ld, dialect)
        if dia === nothing
            sgml2pl_error(ld, SGML_ERR_TYPE, "atom", dialect)
            return FFALSE
        end
        s = _sgml_cstr(dia)

        if s == "xml"
            dl = DL_XML
        elseif s == "xmlns"
            dl = DL_XMLNS
        elseif s == "sgml"
            dl = DL_SGML
        else
            sgml2pl_error(ld, SGML_ERR_DOMAIN, "sgml_dialect", dialect)
            return FFALSE
        end
    end

    p = new_dtd_parser(parser_data{T}, d)
    p.dmode = DM_DTD
    pd = new_parser_data(gd, ld, p)
    pd.free_on_close = true
    if dialect isa Int && dialect != 0
        set_dialect_dtd(d, p, dl)
    end

    s_out = Snew(sgml_stream_functions{T}(pd), SIO_OUTPUT | SIO_FBUF, Sfilterfunctions)

    return PL_unify_stream(ld, stream, s_out) ? FTRUE : FFALSE
end

# PORT: sgml2pl.c set_callback_predicates
function set_callback_predicates(pd::parser_data{T}, option::term_t)::Bool where {T}
    gd, ld = pd.gd, pd.ld
    a = PL_new_term_ref(ld)

    _PL_get_arg(ld, 2, option, a)
    ok, m = PL_strip_module(gd, ld, a, 0, a)
    ok || return false
    pname = PL_get_atom(ld, a)
    pname === nothing && return sgml2pl_error(ld, SGML_ERR_TYPE, "atom", a)
    _PL_get_arg(ld, 1, option, a)
    chars = PL_get_atom_chars(ld, a)
    chars === nothing && return sgml2pl_error(ld, SGML_ERR_TYPE, "atom", a)
    fname = _sgml_cstr(chars)

    arity = if fname == "begin"
        3                                                   # tag, attributes, parser
    elseif fname == "end"
        2                                                   # tag, parser
    elseif fname == "cdata"
        2                                                   # cdata, parser
    elseif fname == "entity"
        2                                                   # name, parser
    elseif fname == "pi"
        2                                                   # pi, parser
    elseif fname == "xmlns"
        3                                                   # ns, url, parser
    elseif fname == "urlns"
        3                                                   # url, ns, parser
    elseif fname == "error"
        3                                                   # severity, message, parser
    elseif fname == "decl"
        2                                                   # decl, parser
    else
        return sgml2pl_error(ld, SGML_ERR_DOMAIN, "sgml_callback", a)
    end

    pred = PL_pred(ld, PL_new_functor(ld, pname, arity), gd.modules[m])

    if fname == "begin"
        pd.on_begin = pred
    elseif fname == "end"
        pd.on_end = pred
    elseif fname == "cdata"
        pd.on_cdata = pred
    elseif fname == "entity"
        pd.on_entity = pred
    elseif fname == "pi"
        pd.on_pi = pred
    elseif fname == "xmlns"
        pd.on_xmlns = pred
    elseif fname == "urlns"
        pd.on_urlns = pred
    elseif fname == "error"
        pd.on_error = pred
    else
        pd.on_decl = pred
    end
    return true
end

# PORT: sgml2pl.c pl_sgml_parse as _sgml_checkerror
# The macro `CHECKERROR`: true where it jumps to `out:` with `rc = FALSE`.
function _sgml_checkerror(pd::parser_data{T})::Bool where {T}
    pd.exception != 0 && return true
    if pd.errors > pd.max_errors && pd.max_errors >= 0
        sgml2pl_error(pd.ld, SGML_ERR_LIMIT, "max_errors", pd.max_errors)
        return true
    end
    return false
end

# PORT: sgml2pl.c pl_sgml_parse as _sgml_parse_stopped
# The label `stopped:`.
function _sgml_parse_stopped(
    pd::parser_data{T}, p::dtd_parser{parser_data{T}}
)::Nothing where {T}
    pd.stopped = false
    if pd.stopat != SA_CONTENT
        reset_document_dtd_parser(p)                        # ensure a clean start
    end
    return nothing
end

# PORT: sgml2pl.c pl_sgml_parse as _sgml_parse_stream
# The read loop of `if ( in )` up to the label `out:`; the result is `rc`.
function _sgml_parse_stream(pd::parser_data{T}, p::dtd_parser{parser_data{T}},
    in_::IOSTREAM,
    recursive::Bool, has_content_length::Bool,
    content_length::Int)::Bool where {T}
    ld = pd.ld
    count = 0
    eof = false

    p.encoded = in_.encoding == ENC_OCTET                   # parser must decode, or already decoded

    pd.stopped = false

    if !recursive
        pd.source = in_
        begin_document_dtd_parser(p)
    end

    while !eof
        count += 1
        if count % 8192 == 0 && PL_handle_signals(ld) < 0
            return false
        end

        if has_content_length
            c = content_length <= 0 ? EOF : Sgetcode(in_)
            content_length -= 1
            ateof = content_length <= 0
        else
            c = Sgetcode(in_)
            ateof = Sfeof(in_) != 0
        end

        if ateof
            eof = true
            if c == LF                                      # file ends in LF
                c = CR
            elseif c != CR                                  # file ends in normal char
                pos = in_.position
                if has_content_length && pos !== nothing
                    bc0 = pos.byteno
                    putchar_dtd_parser(p, c)
                    content_length -= pos.byteno - bc0
                else
                    putchar_dtd_parser(p, c)
                end
                _sgml_checkerror(pd) && return false
                if pd.stopped
                    _sgml_parse_stopped(pd, p)
                    return true
                end
                c = CR
            end
        elseif Sferror(in_) != 0
            return false
        end

        pos = in_.position
        if has_content_length && pos !== nothing
            bc0 = pos.byteno
            putchar_dtd_parser(p, c)
            content_length -= pos.byteno - bc0
        else
            putchar_dtd_parser(p, c)
        end
        _sgml_checkerror(pd) && return false
        if pd.stopped
            _sgml_parse_stopped(pd, p)
            return true
        end
    end

    if !recursive && pd.stopat != SA_INPUT
        end_document_dtd_parser(p)
    end
    _sgml_checkerror(pd) && return false

    return true
end

# PORT: sgml2pl.c pl_sgml_parse as pl_sgml_parse2_va
# (PL_register_foreign("sgml_parse", 2, pl_sgml_parse, PL_FA_TRANSPARENT))
# DIVERGES: `sgml_free` has nothing to do (the record is collected).
"`sgml_parse(+Parser, +Options)` (sgml2pl.c)."
function pl_sgml_parse2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    parser, options = PL__t0, PL__t0 + 1
    gd = _query_gd(ld)
    head = PL_new_term_ref(ld)
    tail = PL_copy_term_ref(ld, options)
    in_::Union{Nothing, IOSTREAM} = nothing
    release::Union{Nothing, IOSTREAM} = nothing
    has_content_length = false
    content_length = 0                                      # content_length(Len)
    rc = true

    q = get_parser(gd, ld, parser)
    q === nothing && return FFALSE
    p = q::dtd_parser{parser_data{T}}

    oldpd = p.closure
    recursive = oldpd !== nothing

    if oldpd !== nothing                                    # recursive call
        if oldpd.magic != PD_MAGIC || oldpd.parser !== p
            sgml2pl_error(ld, SGML_ERR_MISC, "sgml", "Parser associated with illegal data")
            return FFALSE
        end

        if oldpd.in_begin == 0
            sgml2pl_error(ld, SGML_ERR_MISC, "sgml",
                "sgml_parse/2 can only be called recursively from the begin callback")
            return FFALSE
        end

        pd = _copy_parser_data(oldpd)
        p.closure = pd

        in_ = pd.source
    else
        set_mode_dtd_parser(p, DM_DATA)

        p.on_begin_element = true
        p.on_end_element = true
        p.on_entity = true
        p.on_pi = true
        p.on_data = true
        p.on_error = true
        p.on_xmlns = true
        p.on_decl = true
        p.cdata_rep = PL_ATOM
        p.att_rep = PL_ATOM
        pd = new_parser_data(gd, ld, p)
    end

    # Options are scanned by hand rather than through PL_scan_options() because call(Type, Goal) is an
    # arity-2 option that the generic option scanner cannot express.

    while PL_get_list(ld, tail, head, tail)
        if _sgml_is(ld, head, :document, 1)
            pd.list = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, head, pd.list)
            pd.tail = PL_copy_term_ref(ld, pd.list)
            pd.stack = nothing
        elseif _sgml_is(ld, head, :content_length, 1)
            a = PL_new_term_ref(ld)

            _PL_get_arg(ld, 1, head, a)
            len = PL_get_int64(ld, a)
            if len === nothing
                sgml2pl_error(ld, SGML_ERR_TYPE, "integer", a)
                rc = false
                @goto out
            end
            content_length = len
            has_content_length = true
        elseif _sgml_is(ld, head, :call, 2)
            if !set_callback_predicates(pd, head)
                rc = false
                @goto out
            end
        elseif _sgml_is(ld, head, :xml_no_ns, 1)
            opt = _sgml_atom_arg(ld, head)
            if opt === nothing
                rc = false
                @goto out
            end
            a, s = opt
            if s == "error"
                p.xml_no_ns = NONS_ERROR
            elseif s == "quiet"
                p.xml_no_ns = NONS_QUIET
            else
                sgml2pl_error(ld, SGML_ERR_DOMAIN, "xml_no_ns", a)
                rc = false
                @goto out
            end
        elseif _sgml_is(ld, head, :parse, 1)
            opt = _sgml_atom_arg(ld, head)
            if opt === nothing
                rc = false
                @goto out
            end
            a, s = opt
            if s == "element"
                pd.stopat = SA_ELEMENT
            elseif s == "content"
                pd.stopat = SA_CONTENT
            elseif s == "file"
                pd.stopat = SA_FILE
            elseif s == "input"
                pd.stopat = SA_INPUT
            elseif s == "declaration"
                pd.stopat = SA_DECL
            else
                sgml2pl_error(ld, SGML_ERR_DOMAIN, "parse", a)
                rc = false
                @goto out
            end
        elseif _sgml_is(ld, head, :max_errors, 1)
            a = PL_new_term_ref(ld)

            _PL_get_arg(ld, 1, head, a)
            n = PL_get_integer(ld, a)
            if n === nothing
                sgml2pl_error(ld, SGML_ERR_TYPE, "integer", a)
                rc = false
                @goto out
            end
            pd.max_errors = n
        elseif _sgml_is(ld, head, :syntax_errors, 1)
            opt = _sgml_atom_arg(ld, head)
            if opt === nothing
                rc = false
                @goto out
            end
            a, s = opt

            if s == "quiet"
                pd.error_mode = EM_QUIET
            elseif s == "print"
                pd.error_mode = EM_PRINT
            elseif s == "style"
                pd.error_mode = EM_STYLE
            else
                sgml2pl_error(ld, SGML_ERR_DOMAIN, "syntax_error", a)
                rc = false
                @goto out
            end
        elseif _sgml_is(ld, head, :positions, 1)
            opt = _sgml_atom_arg(ld, head)
            if opt === nothing
                rc = false
                @goto out
            end
            a, s = opt

            if s == "true"
                pd.positions = true
            elseif s == "false"
                pd.positions = false
            else
                sgml2pl_error(ld, SGML_ERR_DOMAIN, "positions", a)
                rc = false
                @goto out
            end
        elseif _sgml_is(ld, head, :cdata, 1)
            arg = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, head, arg)
            v = PL_get_atom_ex(ld, arg)
            if v === nothing
                rc = false
                @goto out
            end
            if _sym_is(v, :atom)
                p.cdata_rep = PL_ATOM
            elseif _sym_is(v, :string)
                p.cdata_rep = PL_STRING
            else
                sgml2pl_error(ld, SGML_ERR_DOMAIN, "representation", arg)
                rc = false
                @goto out
            end
        elseif _sgml_is(ld, head, :attribute_value, 1)
            arg = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, head, arg)
            v = PL_get_atom_ex(ld, arg)
            if v === nothing
                rc = false
                @goto out
            end
            if _sym_is(v, :atom)
                p.att_rep = PL_ATOM
            elseif _sym_is(v, :string)
                p.att_rep = PL_STRING
            else
                sgml2pl_error(ld, SGML_ERR_DOMAIN, "representation", arg)
                rc = false
                @goto out
            end
        elseif _sgml_is(ld, head, :source, 1)
            a = PL_new_term_ref(ld)

            _PL_get_arg(ld, 1, head, a)
            s_in = PL_get_stream(ld, a, SIO_INPUT)
            if s_in === nothing
                rc = false
                @goto out
            end
            in_ = s_in
            release = s_in
        end                                                 # else ignored option
    end
    if !PL_get_nil_ex(ld, tail)
        rc = false
        @goto out
    end

    # Parsing input from a stream
    if pd.stopat == SA_CONTENT && p.empty_element !== nothing
        # goto out
    elseif in_ !== nothing
        rc = _sgml_parse_stream(pd, p, in_, recursive, has_content_length, content_length)
    end

    @label out
    if release !== nothing
        rc = PL_release_stream(ld, release) && rc
    end

    reset_url_cache(pd)
    if pd.tail != 0 && rc
        rc = PL_unify_nil(ld, pd.tail)
    end

    if oldpd !== nothing                                    # recursive
        free_env_stack(pd, oldpd.stack)
        p.closure = oldpd
    else
        free_env_stack(pd, nothing)
        p.closure = nothing
    end

    pd.magic = 0                                            # invalidate

    return rc ? FTRUE : FFALSE
end

# PORT: sgml2pl.c install_sgml2pl as sgml2pl_extension
# (the registration table, in upstream's order)
# DIVERGES: (2); a table of the static-extension route, as `clib_unix_extension` (packages/clib/unix.jl).
"sgml2pl.c's registration table (`install_sgml2pl`'s `PL_register_foreign` calls)."
const sgml2pl_extension = (
    PL_extension("new_dtd", 2, pl_new_dtd2_va, PL_FA_VARARGS),
    PL_extension("free_dtd", 1, pl_free_dtd1_va, PL_FA_VARARGS),
    PL_extension("new_sgml_parser", 2, pl_new_sgml_parser2_va, PL_FA_VARARGS),
    PL_extension("free_sgml_parser", 1, pl_free_sgml_parser1_va, PL_FA_VARARGS),
    PL_extension("set_sgml_parser", 2, pl_set_sgml_parser2_va, PL_FA_VARARGS),
    PL_extension("get_sgml_parser", 2, pl_get_sgml_parser2_va, PL_FA_VARARGS),
    PL_extension("open_dtd", 3, pl_open_dtd3_va, PL_FA_VARARGS),
    PL_extension("sgml_parse", 2, pl_sgml_parse2_va, PL_FA_VARARGS | PL_FA_TRANSPARENT),
    PL_extension(
        "_sgml_register_catalog_file", 2, pl_sgml_register_catalog_file2_va, PL_FA_VARARGS
    ),
    PL_extension("\$dtd_property", 2, pl_dtd_property2_va, PL_FA_VARARGS)
)

# PORT: sgml2pl.c install_sgml2pl
# DIVERGES: (1); `init_ring` and `uninstall_sgml2pl`'s `stop_ring` have nothing to do (no ring of buffers); no
# `O_STATISTICS`. The tables of `install_sgml2pl`, `install_xml_quote` (quote.c) and `install_xsd` (xsd.c) are
# bound into `m` by `bindForeign!`, in that order, each predicate with the dispatch index its entry has in
# `_FOREIGN_VA` (`_EXT_SGML2PL_FIRST + k`), where upstream calls `PL_register_foreign`.
"Register the predicates of the foreign library `sgml2pl` in the module `m` (sgml2pl.c `install_sgml2pl`)."
function install_sgml2pl(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    k = _EXT_SGML2PL_FIRST
    for e in sgml2pl_extension
        k += 1
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, k, e.flags)
    end
    for e in sgml_quote_extension
        k += 1
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, k, e.flags)
    end
    for e in sgml_xsd_extension
        k += 1
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, k, e.flags)
    end
    return nothing
end
