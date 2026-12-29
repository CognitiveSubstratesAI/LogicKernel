# UPSTREAM: swipl-devel packages/protobufs/protobufs.c @ 7ac0bc3a1865
# CLASS: code
# COPYRIGHT: Copyright (c)  2010-2015, Jeffrey Rosenwald; 2021-2024, SWI-Prolog Solutions b.v.
#
# S13PROTO: the foreign half of library(protobufs), the eleven conversion predicates and `utf8_codes_strict/2`, all of protobufs.c in its order;
# packages/protobufs/protobufs.pl is upstream's file. A C `union` of a number and its bytes is the two functions
# `union_codes` (the bytes of a number, in the order of the host) and `union_value` (the number of such bytes).
#
# DIVERGES (the file): (1) each predicate is registered with `PL_FA_VARARGS` (upstream's flags are 0): the arguments are the term
# references `PL__t0` and `PL__t0 + 1`.

# No upstream twin: the reading of the `asCodes` member of protobufs.c's unions.
"The bytes of `x` as they lie in memory."
function union_codes(
    x::N
)::Vector{UInt8} where {N <: Union{UInt32, Int32, UInt64, Int64, Float32, Float64}}
    return collect(reinterpret(UInt8, N[x]))
end

# ORIGINAL: the reading of the number member of protobufs.c's unions.
"The number of type `N` whose bytes in memory are `codes`."
function union_value(
    ::Type{N}, codes::Vector{UInt8}
)::N where {N <: Union{UInt32, Int32, UInt64, Int64, Float32, Float64}}
    return reinterpret(N, codes)[1]
end

# PORT: protobufs.c cp_net_order
"""
Copy `size` bytes (a power of 2) from `from` to `to`, putting them in the byte order of protobufs, little-endian
(protobufs.c).
"""
function cp_net_order(to::Vector{UInt8}, from::Vector{UInt8}, size::Int)::Nothing
    j = 0

    if ENDIAN_BOM == 0x01020304                             # WORDS_BIGENDIAN
        j = size - 1
    end

    for i in 0:(size - 1)
        to[i + 1] = from[(i ⊻ j) + 1]
    end
    return nothing
end

# PORT: protobufs.c int64_zigzag as pl_int64_zigzag2_va
"`int64_zigzag(?Integer, ?ZigZag)` (protobufs.c)."
function pl_int64_zigzag2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Integer_ = PL__t0
    ZigZag = PL__t0 + 1
    if PL_is_variable(ld, Integer_)
        if PL_is_variable(ld, ZigZag)
            PL_instantiation_error(ld, Integer_)            # Integer,ZigZag uninstantiated
            return FFALSE
        else
            v_ZigZag = PL_get_uint64_ex(ld, ZigZag)
            v_ZigZag === nothing && return FFALSE
            v_Integer = ((v_ZigZag >> 1) ⊻ (-(v_ZigZag & UInt64(1)))) % Int64
            return PL_unify_int64(ld, Integer_, v_Integer) ? FTRUE : FFALSE
        end
    else
        v_Integer = PL_get_int64_ex(ld, Integer_)
        v_Integer === nothing && return FFALSE
        v_ZigZag = ((v_Integer % UInt64) << 1) ⊻ ((v_Integer >> 63) % UInt64)
        return PL_unify_uint64(ld, ZigZag, v_ZigZag) ? FTRUE : FFALSE
    end
end

# PORT: protobufs.c uint32_codes as pl_uint32_codes2_va
"`uint32_codes(?Number, ?Codes)`: an unsigned 32 bit integer and its four bytes (protobufs.c)."
function pl_uint32_codes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Number_ = PL__t0
    Codes = PL__t0 + 1
    val1 = Vector{UInt8}(undef, sizeof(UInt32))

    if PL_is_variable(ld, Number_)
        if PL_is_variable(ld, Codes)
            PL_instantiation_error(ld, Number_)             # Codes also is uninstantiated
            return FFALSE
        end
        data = PL_get_list_nchars(ld, Codes)
        if data !== nothing && length(data) == sizeof(UInt32)
            cp_net_order(val1, data, sizeof(UInt32))
            return if PL_unify_uint64(ld, Number_, UInt64(union_value(UInt32, val1)))
                FTRUE
            else
                FFALSE
            end
        else
            PL_type_error(ld, "list", Codes)
            return FFALSE
        end
    else
        u = PL_cvt_i_uint(ld, Number_)
        u === nothing && return FFALSE
        cp_net_order(val1, union_codes(u % UInt32), sizeof(UInt32))
        return PL_unify_list_ncodes(ld, Codes, sizeof(UInt32), val1) ? FTRUE : FFALSE
    end
end

# PORT: protobufs.c int32_codes as pl_int32_codes2_va
"`int32_codes(?Number, ?Codes)`: a signed 32 bit integer and its four bytes (protobufs.c)."
function pl_int32_codes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Number_ = PL__t0
    Codes = PL__t0 + 1
    val1 = Vector{UInt8}(undef, sizeof(Int32))

    if PL_is_variable(ld, Number_)
        if PL_is_variable(ld, Codes)
            PL_instantiation_error(ld, Number_)             # Codes also is uninstantiated
            return FFALSE
        end
        data = PL_get_list_nchars(ld, Codes)
        if data !== nothing && length(data) == sizeof(Int32)
            cp_net_order(val1, data, sizeof(Int32))
            return if PL_unify_integer(ld, Number_, Int(union_value(Int32, val1)))
                FTRUE
            else
                FFALSE
            end
        else
            PL_type_error(ld, "list", Codes)
            return FFALSE
        end
    else
        i = PL_cvt_i_int(ld, Number_)
        i === nothing && return FFALSE
        cp_net_order(val1, union_codes(i % Int32), sizeof(Int32))
        return PL_unify_list_ncodes(ld, Codes, sizeof(Int32), val1) ? FTRUE : FFALSE
    end
end

# PORT: protobufs.c uint64_codes as pl_uint64_codes2_va
"`uint64_codes(?Number, ?Codes)`: an unsigned 64 bit integer and its eight bytes (protobufs.c)."
function pl_uint64_codes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Number_ = PL__t0
    Codes = PL__t0 + 1
    val1 = Vector{UInt8}(undef, sizeof(UInt64))

    if PL_is_variable(ld, Number_)
        if PL_is_variable(ld, Codes)
            PL_instantiation_error(ld, Number_)             # Codes also is uninstantiated
            return FFALSE
        end
        data = PL_get_list_nchars(ld, Codes)
        if data !== nothing && length(data) == sizeof(UInt64)
            cp_net_order(val1, data, sizeof(UInt64))
            return PL_unify_uint64(ld, Number_, union_value(UInt64, val1)) ? FTRUE : FFALSE
        else
            PL_type_error(ld, "list", Codes)
            return FFALSE
        end
    else
        v_Number = PL_get_uint64_ex(ld, Number_)
        v_Number === nothing && return FFALSE
        cp_net_order(val1, union_codes(v_Number), sizeof(UInt64))
        return PL_unify_list_ncodes(ld, Codes, sizeof(UInt64), val1) ? FTRUE : FFALSE
    end
end

# PORT: protobufs.c int64_codes as pl_int64_codes2_va
"`int64_codes(?Number, ?Codes)`: a signed 64 bit integer and its eight bytes (protobufs.c)."
function pl_int64_codes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Number_ = PL__t0
    Codes = PL__t0 + 1
    val1 = Vector{UInt8}(undef, sizeof(Int64))

    if PL_is_variable(ld, Number_)
        if PL_is_variable(ld, Codes)
            PL_instantiation_error(ld, Number_)             # Codes also is uninstantiated
            return FFALSE
        end
        data = PL_get_list_nchars(ld, Codes)
        if data !== nothing && length(data) == sizeof(Int64)
            cp_net_order(val1, data, sizeof(Int64))
            return PL_unify_int64(ld, Number_, union_value(Int64, val1)) ? FTRUE : FFALSE
        else
            PL_type_error(ld, "list", Codes)
            return FFALSE
        end
    else
        v_Number = PL_get_int64_ex(ld, Number_)
        v_Number === nothing && return FFALSE
        cp_net_order(val1, union_codes(v_Number), sizeof(Int64))
        return PL_unify_list_ncodes(ld, Codes, sizeof(Int64), val1) ? FTRUE : FFALSE
    end
end

# PORT: protobufs.c float32_codes as pl_float32_codes2_va
"`float32_codes(?Number, ?Codes)`: a float and the four bytes of its single precision form (protobufs.c)."
function pl_float32_codes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Number_ = PL__t0
    Codes = PL__t0 + 1
    val1 = Vector{UInt8}(undef, sizeof(Float32))

    tmp = PL_get_float(ld, Number_)
    if tmp !== nothing
        cp_net_order(val1, union_codes(Float32(tmp)), sizeof(Float32))
        return PL_unify_list_ncodes(ld, Codes, sizeof(Float32), val1) ? FTRUE : FFALSE
    end
    data = PL_get_list_nchars(ld, Codes)
    if data !== nothing && length(data) == sizeof(Float32)
        cp_net_order(val1, data, sizeof(Float32))
        return if PL_unify_float(ld, Number_, Float64(union_value(Float32, val1)))
            FTRUE
        else
            FFALSE
        end
    end
    # TODO (upstream): Change logic to be similar to uint32_codes, for better error messages.
    PL_instantiation_error(ld, Number_)
    return FFALSE
end

# PORT: protobufs.c float64_codes as pl_float64_codes2_va
"`float64_codes(?Number, ?Codes)`: a float and its eight bytes (protobufs.c)."
function pl_float64_codes2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Number_ = PL__t0
    Codes = PL__t0 + 1
    val1 = Vector{UInt8}(undef, sizeof(Float64))

    asNumber = PL_get_float(ld, Number_)
    if asNumber !== nothing
        cp_net_order(val1, union_codes(asNumber), sizeof(Float64))
        return PL_unify_list_ncodes(ld, Codes, sizeof(Float64), val1) ? FTRUE : FFALSE
    end
    data = PL_get_list_nchars(ld, Codes)
    if data !== nothing && length(data) == sizeof(Float64)
        cp_net_order(val1, data, sizeof(Float64))
        return PL_unify_float(ld, Number_, union_value(Float64, val1)) ? FTRUE : FFALSE
    end
    # TODO (upstream): Change logic to be similar to uint32_codes, for better error messages.
    PL_instantiation_error(ld, Number_)
    return FFALSE
end

# PORT: protobufs.c uint32_int32 as pl_uint32_int322_va
"`uint32_int32(?Uint32, ?Int32)`: the unsigned and the signed reading of the same 32 bits (protobufs.c)."
function pl_uint32_int322_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Uint32 = PL__t0
    Int32_ = PL__t0 + 1

    if PL_is_variable(ld, Uint32)
        if PL_is_variable(ld, Int32_)
            PL_instantiation_error(ld, Uint32)              # Int32 also is uninstantiated
            return FFALSE
        else
            asSigned = PL_cvt_i_int(ld, Int32_)
            asSigned === nothing && return FFALSE
            return PL_unify_uint64(ld, Uint32, UInt64(asSigned % UInt32)) ? FTRUE : FFALSE
        end
    else
        # Can't use PL_cvt_i_uint because it disallows the 64-bit version of -1. Instead, get the value as uint64,
        # then range-check it and mask.
        uint64 = PL_get_uint64_ex(ld, Uint32)
        uint64 === nothing && return FFALSE
        if uint64 > 0x00000000ffffffff &&
            (uint64 & 0xffffffff00000000) != 0xffffffff00000000
            PL_domain_error(ld, "32_bit_integer", Uint32)
            return FFALSE
        end
        asUnsigned = uint64 % UInt32
        return PL_unify_int64(ld, Int32_, Int(asUnsigned % Int32)) ? FTRUE : FFALSE
    end
end

# PORT: protobufs.c uint64_int64 as pl_uint64_int642_va
"`uint64_int64(?Uint64, ?Int64)`: the unsigned and the signed reading of the same 64 bits (protobufs.c)."
function pl_uint64_int642_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Uint64 = PL__t0
    Int64_ = PL__t0 + 1

    if PL_is_variable(ld, Uint64)
        if PL_is_variable(ld, Int64_)
            PL_instantiation_error(ld, Uint64)              # Int64 also is uninstantiated
            return FFALSE
        else
            asSigned = PL_get_int64_ex(ld, Int64_)
            asSigned === nothing && return FFALSE
            return PL_unify_uint64(ld, Uint64, asSigned % UInt64) ? FTRUE : FFALSE
        end
    else
        asUnsigned = PL_get_uint64_ex(ld, Uint64)
        asUnsigned === nothing && return FFALSE
        return PL_unify_int64(ld, Int64_, asUnsigned % Int64) ? FTRUE : FFALSE
    end
end

# PORT: protobufs.c int64_float64 as pl_int64_float642_va
"`int64_float64(?Int64, ?Float64)`: a signed integer and the float of the same 64 bits (protobufs.c)."
function pl_int64_float642_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Int64_ = PL__t0
    Float64_ = PL__t0 + 1

    if PL_is_variable(ld, Int64_)
        if PL_is_variable(ld, Float64_)
            PL_instantiation_error(ld, Int64_)              # Float64 also is uninstantiated
            return FFALSE
        else
            asFloat = PL_get_float_ex(ld, Float64_)
            asFloat === nothing && return FFALSE
            return PL_unify_int64(ld, Int64_, reinterpret(Int64, asFloat)) ? FTRUE : FFALSE
        end
    else
        asInt = PL_get_int64_ex(ld, Int64_)
        asInt === nothing && return FFALSE
        return PL_unify_float(ld, Float64_, reinterpret(Float64, asInt)) ? FTRUE : FFALSE
    end
end

# PORT: protobufs.c int32_float32 as pl_int32_float322_va
"`int32_float32(?Int32, ?Float32)`: a signed integer and the float of the same 32 bits (protobufs.c)."
function pl_int32_float322_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Int32_ = PL__t0
    Float32_ = PL__t0 + 1

    if PL_is_variable(ld, Int32_)
        if PL_is_variable(ld, Float32_)
            PL_instantiation_error(ld, Int32_)              # Float32 also is uninstantiated
            return FFALSE
        else
            float64 = PL_get_float_ex(ld, Float32_)
            float64 === nothing && return FFALSE
            asInt = reinterpret(Int32, Float32(float64))
            return PL_unify_int64(ld, Int32_, Int(asInt)) ? FTRUE : FFALSE
        end
    else
        asInt_ = PL_get_integer_ex(ld, Int32_)
        asInt_ === nothing && return FFALSE
        asFloat = reinterpret(Float32, asInt_ % Int32)
        return PL_unify_float(ld, Float32_, Float64(asFloat)) ? FTRUE : FFALSE
    end
end

# PORT: protobufs.c utf8_valid
# SYNC: 10.1.21 37f6ae2
# (`s[i]`, `s[i + 1]`, ... are upstream's `s[0]`, `s[1]`, ...; `e - i` is its `e-s`)
"Strict UTF-8 validation (Unicode Table 3-7) of the first `len` bytes of `s`: no overlong forms, surrogates or code points above 0x10FFFF (protobufs.c)."
function utf8_valid(s::Vector{UInt8}, len::Int)::Bool
    i = 1
    e = len + 1

    while i < e
        c = s[i]

        if c < 0x80
            i += 1
            continue
        end
        if c >= 0xC2 && c <= 0xDF
            (e - i < 2 || (s[i + 1] & 0xC0) != 0x80) && return false
            i += 2
        elseif c >= 0xE0 && c <= 0xEF
            lo = c == 0xE0 ? 0xA0 : 0x80
            hi = c == 0xED ? 0x9F : 0xBF

            (e - i < 3 || s[i + 1] < lo || s[i + 1] > hi || (s[i + 2] & 0xC0) != 0x80) &&
                return false
            i += 3
        elseif c >= 0xF0 && c <= 0xF4
            lo = c == 0xF0 ? 0x90 : 0x80
            hi = c == 0xF4 ? 0x8F : 0xBF

            (
                e - i < 4 || s[i + 1] < lo || s[i + 1] > hi ||
                (s[i + 2] & 0xC0) != 0x80 || (s[i + 3] & 0xC0) != 0x80
            ) && return false
            i += 4
        else
            return false
        end
    end

    return true
end

# PORT: protobufs.c utf8_codes_strict as pl_utf8_codes_strict2_va
# (PL_register_foreign("utf8_codes_strict", 2, utf8_codes_strict, 0))
# SYNC: 10.1.21 37f6ae2
# DIVERGES: the buffer grows, so there is no `resource_error(memory)`.
"`utf8_codes_strict(?Codes, ?Bytes)`: the code list `Codes` and the list of its UTF-8 bytes; fails for bytes that are not valid UTF-8 (protobufs.c)."
function pl_utf8_codes_strict2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    Codes = PL__t0
    Bytes = PL__t0 + 1

    if !PL_is_variable(ld, Bytes)
        data = PL_get_list_nchars(ld, Bytes)

        if data !== nothing && utf8_valid(data, length(data))
            flags = Int(PL_CODE_LIST) | Int(REP_UTF8)
            return PL_unify_chars(ld, Codes, flags, length(data), data) ? FTRUE : FFALSE
        end

        return FFALSE
    end

    tail = PL_copy_term_ref(ld, Codes)
    head = PL_new_term_ref(ld)

    type, len = PL_skip_list(ld, Codes)
    if type == PL_PARTIAL_LIST
        return PL_instantiation_error(ld, Codes) ? FTRUE : FFALSE
    elseif type != PL_LIST
        return PL_type_error(ld, "list", Codes) ? FTRUE : FFALSE
    end
    buf = sizehint!(UInt8[], len)
    while PL_get_list(ld, tail, head, tail)
        c = PL_get_char_ex(ld, head, false)
        c === nothing && return FFALSE
        if c < 0x80
            push!(buf, c % UInt8)
        elseif c < 0x800
            push!(buf, (0xC0 | (c >> 6)) % UInt8)
            push!(buf, (0x80 | (c & 0x3F)) % UInt8)
        elseif c < 0x10000
            if c >= 0xD800 && c <= 0xDFFF
                PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :code_point))
                return FFALSE
            end
            push!(buf, (0xE0 | (c >> 12)) % UInt8)
            push!(buf, (0x80 | ((c >> 6) & 0x3F)) % UInt8)
            push!(buf, (0x80 | (c & 0x3F)) % UInt8)
        elseif c <= 0x10FFFF
            push!(buf, (0xF0 | (c >> 18)) % UInt8)
            push!(buf, (0x80 | ((c >> 12) & 0x3F)) % UInt8)
            push!(buf, (0x80 | ((c >> 6) & 0x3F)) % UInt8)
            push!(buf, (0x80 | (c & 0x3F)) % UInt8)
        else
            PL_error(ld, ERR_REPRESENTATION, mk_sym(T, :code_point))
            return FFALSE
        end
    end
    return PL_unify_chars(ld, Bytes, Int(PL_CODE_LIST), length(buf), buf) ? FTRUE : FFALSE
end

# PORT: protobufs.c install_protobufs as protobufs_extension
# (PL_register_foreign of the twelve predicates below)
# SYNC: 10.1.21 37f6ae2
"protobufs.c's registration table (`install_protobufs`'s `PL_register_foreign` calls)."
const protobufs_extension = (
    PL_extension("uint32_codes", 2, pl_uint32_codes2_va, PL_FA_VARARGS),
    PL_extension("int32_codes", 2, pl_int32_codes2_va, PL_FA_VARARGS),
    PL_extension("float32_codes", 2, pl_float32_codes2_va, PL_FA_VARARGS),
    PL_extension("uint64_codes", 2, pl_uint64_codes2_va, PL_FA_VARARGS),
    PL_extension("int64_codes", 2, pl_int64_codes2_va, PL_FA_VARARGS),
    PL_extension("float64_codes", 2, pl_float64_codes2_va, PL_FA_VARARGS),
    PL_extension("int64_zigzag", 2, pl_int64_zigzag2_va, PL_FA_VARARGS),
    PL_extension("uint32_int32", 2, pl_uint32_int322_va, PL_FA_VARARGS),
    PL_extension("uint64_int64", 2, pl_uint64_int642_va, PL_FA_VARARGS),
    PL_extension("int64_float64", 2, pl_int64_float642_va, PL_FA_VARARGS),
    PL_extension("int32_float32", 2, pl_int32_float322_va, PL_FA_VARARGS),
    PL_extension("utf8_codes_strict", 2, pl_utf8_codes_strict2_va, PL_FA_VARARGS)
)

# PORT: protobufs.c install_protobufs
# DIVERGES: (1); binds each predicate into `m` at `_EXT_PROTOBUFS_FIRST + k` (src/pl-ext.jl).
"Register the predicates of protobufs.c in the module `m` (protobufs.c `install_protobufs`)."
function install_protobufs(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    for (k, e) in enumerate(protobufs_extension)
        bindForeign!(
            gd, ld, m, e.predicate_name, e.arity, _EXT_PROTOBUFS_FIRST + k, e.flags
        )
    end
    return nothing
end
