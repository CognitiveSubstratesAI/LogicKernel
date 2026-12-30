# UPSTREAM: swipl-devel packages/json/json.c @ 8be86c195c4a
# CLASS: code
# COPYRIGHT: Copyright (c)  2007-2018, University of Amsterdam
# allow-new-artifact: packages/json C port (Phase 1)
#
# S13JSON: the foreign library `json`: the four predicates library(json) uses for speed, `json_read_number/3`,
# `json_skip_ws/3`, `json_write_string/2`, `json_write_indent/3`. `install_json` registers them in the module that
# loads the library (`use_foreign_library(foreign(json))`).
#
# DIVERGES (named once here, cited by the functions):
#   (1) varargs registration on the static-extension route (see packages/clib/files.jl (2), (5));
#   (2) none (taken out by S13DIVHTTP3: `json_write_string/2` reads the text as json.c does);
#   (3) no text buffer: `json_read_number/3` collects the characters in a `Vector{UInt8}` where upstream's `text` is a
#       growing C buffer (`init_text` and `free_text` have nothing to do), so there is no `PL_resource_error("memory")`.
#       `wchar_t` is 4 bytes (`utf16_decode` is under `SIZEOF_WCHAR_T == 2`);
#   (4) `json_write_indent/3` with tab 0, or INT_MIN and -1: json.c's int division is a processor fault, which swipl
#       11.1.0 raises as `error(signal(fpe,8), context(json_write_indent/3, _))` after the newline; the port tests for
#       the two cases and raises that term, and releases the stream (the C is left by a long jump over the release).
#       A negative tab or indent follows C's truncating `/` and `%` (`÷`, `rem`).

# PORT: json.c put_byte
# DIVERGES: (3), so never -1.
"Add the byte `(char)c` to the text `t`: 0 (json.c)."
function put_byte(t::Vector{UInt8}, c::Int)::Int
    push!(t, c % UInt8)
    return 0
end

# PORT: json.c get_wchar
# DIVERGES: the text is a vector and `i` the place in it; answers the place after the code, and the code.
"The code at `i` of the wide text `in_` (json.c)."
get_wchar(in_::AbstractVector{UInt32}, i::Int)::Tuple{Int, Int} = (i + 1, Int(in_[i]))

# PORT: json.c json_put_code
# SYNC: 10.1.21 (packages-json 8be86c1)
# DIVERGES: the `escape` table is a chain of the seven characters upstream names, in the same arms.
"Write the code `c` of a JSON string to `out`, `pc` being the previous code; 0, or -1 on a write error (json.c)."
function json_put_code(out::IOSTREAM, pc::Int, c::Int)::Int
    if c < 128
        esc = if c == Int('"')
            Int('"')
        elseif c == Int('\\')
            Int('\\')
        elseif c == 8                               # '\b'
            Int('b')
        elseif c == 12                              # '\f'
            Int('f')
        elseif c == 10                              # '\n'
            Int('n')
        elseif c == 13                              # '\r'
            Int('r')
        elseif c == 9                               # '\t'
            Int('t')
        else
            0
        end
        if esc != 0
            Sputcode(Int('\\'), out) < 0 && return -1
            Sputcode(esc, out) < 0 && return -1
        elseif c < Int(' ')                         # control characters *must* be escaped
            Sputcode(Int('\\'), out) < 0 && return -1
            Sfprintf(out, "u%04x", Int64(c)) < 0 && return -1
        elseif pc == Int('<') && c == Int('/')      # Emit </ inside a string as <\/ to allow safe embedding in html
            Sputcode(Int('\\'), out) < 0 && return -1
            Sputcode(Int('/'), out) < 0 && return -1
        elseif pc == Int('<') && c == Int('!')      # Similar for <!, avoiding <!--
            Sputcode(Int('\\'), out) < 0 && return -1
            Sfprintf(out, "u%04x", Int64(c)) < 0 && return -1
        else
            Sputcode(c, out) < 0 && return -1
        end
    elseif (c >= 0xD800 && c <= 0xDFFF) || c == 0x2028 || c == 0x2029
        # IS_UTF16_SURROGATE: cannot be represented in UTF-8. Emit the escape ourselves rather than relying on the
        # representation error handling of the stream. U+2028 and U+2029 are line terminators in JavaScript before
        # ES2019, so escape them for embedding in HTML.
        Sputcode(Int('\\'), out) < 0 && return -1
        Sfprintf(out, "u%04x", Int64(c)) < 0 && return -1
    else
        Sputcode(c, out) < 0 && return -1
    end
    return 0
end

# PORT: json.c json_read_number as pl_json_read_number3_va
# (PL_register_foreign("json_read_number", 3, json_read_number, 0))
# DIVERGES: (3).
# The characters are those `0-9 . - + e E`, peeked and read one by one; `PL_put_term_from_chars` then reads the
# number (`1.` reads as 1, `-` reads as the atom `-`: `PL_is_number` fails the second, the syntax error follows).
"`json_read_number(+Stream, +C0, -Number)`: read the JSON number that starts with the code `C0` (json.c)."
function pl_json_read_number3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    inp = PL_get_stream(ld, A1, SIO_INPUT)
    inp === nothing && return FFALSE
    c = PL_get_char_ex(ld, A2, false)
    c === nothing && return FFALSE

    buf = UInt8[]
    put_byte(buf, c)
    rc = false
    while true
        c = Speekcode(inp)
        if (c >= Int('0') && c <= Int('9')) ||
            c == Int('.') || c == Int('-') || c == Int('+') || c == Int('e') ||
            c == Int('E')
            put_byte(buf, c)
            Sgetcode(inp)
            continue
        end
        tmp = PL_new_term_ref(ld)
        rc =
            PL_put_term_from_chars(
                ld, tmp, REP_ISO_LATIN_1 | CVT_EXCEPTION, length(buf), buf
            ) &&
            PL_is_number(ld, tmp) &&
            PL_unify(ld, tmp, A3)
        break
    end

    if !rc && PL_exception(ld, 0) == 0
        rc = PL_syntax_error(ld, "illegal_number", inp)
    end

    PL_release_stream(ld, inp)                      # its value is ignored

    return rc ? FTRUE : FFALSE
end

# PORT: json.c is_ws
"Whether the code `c` is JSON white space (json.c)."
is_ws(c::Int)::Bool = c == Int(' ') || c == Int('\t') || c == Int('\n') || c == Int('\r')

# PORT: json.c json_skip_ws as pl_json_skip_ws3_va
# (PL_register_foreign("json_skip_ws", 3, json_skip_ws, 0))
"`json_skip_ws(+Stream, +C0, -Next)`: skip white space after the code `C0`; `Next` is the first other code, -1 at end of file (json.c)."
function pl_json_skip_ws3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    c = PL_get_char_ex(ld, A2, true)
    c === nothing && return FFALSE

    if is_ws(c)
        inp = PL_get_stream(ld, A1, SIO_INPUT)
        inp === nothing && return FFALSE

        while true
            c = Sgetcode(inp)
            is_ws(c) || break
        end

        PL_release_stream(ld, inp) || return FFALSE
    end

    return PL_unify_integer(ld, A3, c) ? FTRUE : FFALSE
end

# PORT: json.c json_write_string as pl_json_write_string2_va
# (PL_register_foreign("json_write_string", 2, json_write_string, 0))
"`json_write_string(+Stream, +Text)`: write the text as a JSON string, quoted and escaped (json.c)."
function pl_json_write_string2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2 = PL__t0, PL__t0 + 1
    out = PL_get_stream(ld, A1, SIO_OUTPUT)
    out === nothing && return FFALSE

    rc = true
    # CVT_INTEGER: integer keys, as may appear in dicts
    a = PL_get_nchars(ld, A2, CVT_ATOM | CVT_STRING | CVT_LIST | CVT_INTEGER)
    if a !== nothing                                     # ISO Latin-1 text
        pc = 0
        if Sputcode(Int('"'), out) < 0                   # TRYPUTC('"', out)
            rc = false
            @goto out
        end
        for b in a[2]
            c = Int(b)                                   # c = *ap&0xff
            if json_put_code(out, pc, c) < 0
                rc = false
                @goto out
            end
            pc = c                                       # the bytes
        end
        if Sputcode(Int('"'), out) < 0                   # TRYPUTC: after the bytes
            rc = false
            @goto out
        end
    else
        w = PL_get_wchars(
            ld, A2, CVT_ATOM | CVT_STRING | CVT_LIST | CVT_INTEGER | CVT_EXCEPTION
        )
        if w !== nothing
            pc = 0
            if Sputcode(Int('"'), out) < 0               # TRYPUTC('"', out)
                rc = false
                @goto out
            end
            wp = 1
            while wp <= length(w)
                wp, c = get_wchar(w, wp)
                if json_put_code(out, pc, c) < 0
                    rc = false
                    @goto out
                end
                pc = c                                   # the wide characters
            end
            if Sputcode(Int('"'), out) < 0               # TRYPUTC: after the wide characters
                rc = false
                @goto out
            end
        else
            rc = false
        end
    end

    @label out
    PL_release_stream(ld, out)                           # PL_release_stream(out): its value is ignored
    return rc ? FTRUE : FFALSE
end

# PORT: json.c json_write_indent as pl_json_write_indent3_va
# (PL_register_foreign("json_write_indent", 3, json_write_indent, 0)) 
# DIVERGES: (4).
"`json_write_indent(+Stream, +Indent, +Tab)`: a newline (unless at the line start), then `Indent` columns as tabs and spaces (json.c)."
function pl_json_write_indent3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    A1, A2, A3 = PL__t0, PL__t0 + 1, PL__t0 + 2
    i = PL_get_integer(ld, A2)
    i === nothing && return FFALSE
    t = PL_get_integer(ld, A3)
    t === nothing && return FFALSE

    out = PL_get_stream(ld, A1, SIO_OUTPUT)
    out === nothing && return FFALSE

    rc = true
    pos = out.position
    if pos === nothing || pos.linepos > 0
        Sputcode(Int('\n'), out) < 0 && (rc = false)
    end
    if rc && (t == 0 || (t == -1 && i == typemin(Int32)))   # i/t: the processor's SIGFPE (4)
        PL_error(ld, "json_write_indent", 3, "", ERR_SIGNALLED, 8, signal_name(8))
        rc = false
    end
    if rc
        n = i ÷ t                                   # C's truncating `/`
        for _ in 1:max(n, 0)
            if Sputcode(Int('\t'), out) < 0
                rc = false
                break
            end
        end
    end
    if rc
        n = rem(i, t)                               # C's `%`
        for _ in 1:max(n, 0)
            if Sputcode(Int(' '), out) < 0
                rc = false
                break
            end
        end
    end

    PL_release_stream(ld, out)                           # PL_release_stream(out): its value is ignored
    return rc ? FTRUE : FFALSE
end

# PORT: json.c install_json as json_extension
# DIVERGES: (1).
"json.c's registration table."
const json_extension = (
    PL_extension("json_read_number", 3, pl_json_read_number3_va, PL_FA_VARARGS),
    PL_extension("json_skip_ws", 3, pl_json_skip_ws3_va, PL_FA_VARARGS),
    PL_extension("json_write_string", 2, pl_json_write_string2_va, PL_FA_VARARGS),
    PL_extension("json_write_indent", 3, pl_json_write_indent3_va, PL_FA_VARARGS)
)

# PORT: json.c install_json
# DIVERGES: (1) binds each predicate into `m` at `_EXT_JSON_FIRST + k` (src/pl-ext.jl).
"Register the predicates of json.c in the module `m`."
function install_json(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(json_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_JSON_FIRST + k, e.flags
        )
    end
    return nothing
end
