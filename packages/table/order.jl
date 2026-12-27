# UPSTREAM: swipl-devel packages/table/order.c @ 7f46221b8b58
# UPSTREAM: swipl-devel packages/table/order.h @ 7f46221b8b58
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2015, University of Amsterdam
#
# S13TAB: the order tables of the table package: `new_order_table/2`, `order_table_mapping/3`, `compare_strings/4`,
# `prefix_string/3,4` and `sub_string/3`. All of order.c, in its order. The record `ordtable` is in table_types.jl.
# The differences from upstream:
# (1) a table and its strings are byte vectors and indices, not pointers; a read past the end of a string answers
#     the terminating NUL (upstream reads whatever follows);
# (2) the registry `tables` is the field `order_tables` of the database state, and the `ATOM_*` statics of
#     `init_constants` are compared as `sym_key(mk_sym(T, :x))` where they are used;
# (3) the foreign predicates are varargs with the engine as an argument.

# PORT: order.h ORD_MAGIC
"The magic number of an order table (order.h)."
const ORD_MAGIC = 372132363

# PORT: order.h ORD_IGNORE
"Ignore this character (order.h)."
const ORD_IGNORE = Int32(3)

# PORT: order.h ORD_BREAK
"Break a word (order.h)."
const ORD_BREAK = Int32(2)

# PORT: order.h ORD_TAG
"A tag, as `foo (a bar)` (order.h)."
const ORD_TAG = Int32(1)

# PORT: order.h ORD_END
"End of word (order.h)."
const ORD_END = Int32(0)

# PORT: order.h ORD
"The value of the byte `c` in the table `ot` (order.h)."
@inline ORD(ot::ordtable, c::Integer)::Int32 = @inbounds ot.ords[(Int(c) & 0xff) + 1]

# PORT: order.h ORD as ORD_set!
"Set the value of the byte `c` in the table `ot` (order.h: `ORD` as an lvalue)."
@inline function ORD_set!(ot::ordtable, c::Integer, value::Integer)::Nothing
    @inbounds ot.ords[(Int(c) & 0xff) + 1] = Int32(value)
    return nothing
end

#                    ******************************
#                    *       PROLOG CONSTANTS     *
#                    ******************************

# ORIGINAL (S13TAB): `malloc(sizeof(ordtable))`.
"A new record of zeroes; it is no table before `exact_table` fills it."
_new_ordtable(::Type{T}) where {T} = ordtable{T}(0, nothing, zeros(Int32, 256))

# PORT: order.c standard_table
# DIVERGES: (2); the name is the atom's Symbol; the allocation does not fail.
"Make the standard table `name`, the exact table changed by `func`, and register it (order.c)."
function standard_table(gd::PL_global_data{T}, name::Symbol, func::F)::Nothing where {T, F}
    t = _new_ordtable(T)
    exact_table(t)
    t.name = mk_sym(T, name)
    func === nothing || func(t)
    register_table(gd, t)
    return nothing
end

# PORT: order.c init_constants
# DIVERGES: (2).
"Make the four standard tables (order.c)."
function init_constants(gd::PL_global_data)::Nothing
    standard_table(gd, :exact, nothing)
    standard_table(gd, :case_insensitive, case_insensitive_table)
    standard_table(gd, :iso_latin_1, iso_latin_1_table)
    standard_table(gd, :iso_latin_1_case_insensitive, iso_latin_1_case_table)
    return nothing
end

#                    ******************************
#                    *         REGISTRATION       *
#                    ******************************

# PORT: order.c register_table
# DIVERGES: (2).
"Keep the table `ot`, in the place of a table of its name or in the first free one (order.c)."
function register_table(gd::PL_global_data{T}, ot::ordtable{T})::Bool where {T}
    tables = gd.order_tables
    slot = 0
    for i in 1:MAXTABLES
        t = tables[i]
        if t !== nothing && sym_key(t.name::T) == sym_key(ot.name::T)
            tables[i] = ot
            return true
        elseif slot == 0 && t === nothing
            slot = i
        end
    end

    if slot > 0
        tables[slot] = ot
        return true
    end

    return false
end

# PORT: order.c findOrdTable
# DIVERGES: (2).
"The order table named `name`, or `nothing` (order.c)."
function findOrdTable(gd::PL_global_data{T}, name::T)::Union{Nothing, ordtable{T}} where {T}
    for i in 1:MAXTABLES
        t = gd.order_tables[i]
        t !== nothing && sym_key(t.name::T) == sym_key(name) && return t
    end
    return nothing
end

#                    ******************************
#                    *          ORDER TABLE       *
#                    ******************************

# PORT: order.c get_char
# DIVERGES: returns the byte, or `nothing`.
"The byte of the integer 0..255 `t` references, or `nothing` (order.c)."
function get_char(ld::PL_local_data, t::term_t)::Union{Nothing, UInt8}
    i = PL_get_integer(ld, t)
    i !== nothing && 0 <= i <= 255 && return UInt8(i)
    return nothing
end

# PORT: order.c parse_set
"Give every character of the text `set` the class the option `name` stands for (order.c)."
function parse_set(
    ot::ordtable{T}, ld::PL_local_data{T}, name::T, set::term_t
)::Bool where {T}
    local type::Int32
    if sym_key(name) == sym_key(mk_sym(T, Symbol("break")))
        type = ORD_BREAK
    elseif sym_key(name) == sym_key(mk_sym(T, :ignore))
        type = ORD_IGNORE
    elseif sym_key(name) == sym_key(mk_sym(T, :tag))
        type = ORD_TAG
    else
        return false
    end

    r = PL_get_nchars(ld, set, CVT_STRING | CVT_LIST | CVT_EXCEPTION)
    if r !== nothing
        len, s = r
        for i in 1:len
            ORD_set!(ot, s[i], type)
        end
        return true
    end

    return false
end

# PORT: order.c copy_table
"Copy the values of the table `from` into `to` (order.c)."
function copy_table(to::ordtable, from::ordtable)::Nothing
    to.magic = ORD_MAGIC
    for i in 0:255
        ORD_set!(to, i, ORD(from, i))
    end
    return nothing
end

# PORT: order.c exact_table
"Every byte stands for itself (order.c)."
function exact_table(ot::ordtable)::Nothing
    ot.magic = ORD_MAGIC
    for i in 0:255
        ORD_set!(ot, i, i)
    end
    return nothing
end

# PORT: order.c case_insensitive_table
"Map the upper case letters of ASCII to lower case (order.c)."
function case_insensitive_table(ot::ordtable)::Nothing
    ot.magic = ORD_MAGIC
    for i in Int('A'):Int('Z')
        ORD_set!(ot, i, i + (Int('a') - Int('A')))
    end
    return nothing
end

# PORT: order.c iso_latin_1_table
"The exact table with the letters of ISO Latin 1 without their marks (order.c)."
function iso_latin_1_table(ot::ordtable)::Nothing
    exact_table(ot)

    for (c, to) in (
        (192, 'A'), (193, 'A'), (194, 'A'), (195, 'A'), (196, 'A'), (197, 'A'),
        (199, 'C'),
        (200, 'E'), (201, 'E'), (202, 'E'), (203, 'E'),
        (204, 'I'), (205, 'I'), (206, 'I'), (207, 'I'),
        (208, 'D'), (209, 'N'),
        (210, 'O'), (211, 'O'), (212, 'O'), (213, 'O'), (214, 'O'), (216, 'O'),
        (217, 'U'), (218, 'U'), (219, 'U'), (220, 'U'),
        (221, 'Y'),
        (223, 'S')                                 # german SS
    )
        ORD_set!(ot, c, Int(to))
    end

    for i in 224:253
        (i == 230 ||                                # ae
         i == 247) && continue                      # x and /
        ORD_set!(ot, i, ORD(ot, i - 32) + Int('a') - Int('A'))
    end
    return nothing
end

# PORT: order.c iso_latin_1_case_table
"`iso_latin_1_table` folded to lower case (order.c)."
function iso_latin_1_case_table(ot::ordtable)::Nothing
    iso_latin_1_table(ot)

    for i in 0:255
        o = ORD(ot, i)
        if Int('A') <= o <= Int('Z')
            ORD_set!(ot, i, o + (Int('a') - Int('A')))
        end
    end
    return nothing
end

# PORT: order.c pl_new_order_table as pl_new_order_table2_va
# DIVERGES: (3); the two `goto err1` are the helper `_new_order_table_err`.
"`new_order_table(+Name, +Options)` (order.c)."
function pl_new_order_table2_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    name = PL__t0
    options = PL__t0 + 1
    t = _new_ordtable(T)                                    # OrdTable t = malloc(sizeof(ordtable))
    tail = PL_copy_term_ref(ld, options)
    head = PL_new_term_ref(ld)

    exact_table(t)

    tname = PL_get_atom(ld, name)
    if tname === nothing
        error_func(ld, TABLE_ERR_INSTANTIATION, "new_order_table/2", 1, name)
        return FFALSE
    end
    t.name = tname

    while PL_get_list(ld, tail, head, tail)
        na = PL_get_name_arity(ld, head)
        na === nothing && return _new_order_table_err(ld, options)
        oname, arity = na
        key = sym_key(oname)
        if key == sym_key(mk_sym(T, :case_insensitive))
            case_insensitive_table(t)
        elseif key == sym_key(mk_sym(T, :iso_latin_1))
            iso_latin_1_table(t)
        elseif key == sym_key(mk_sym(T, :iso_latin_1_case_insensitive))
            iso_latin_1_case_table(t)
        elseif key == sym_key(mk_sym(T, :copy)) && arity == 1
            a = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, head, a)
            from = get_order_table(ld, a)
            from === nothing && return FFALSE
            copy_table(t, from)
        elseif arity == 1
            fid = PL_open_foreign_frame(ld)
            a = PL_new_term_ref(ld)
            _PL_get_arg(ld, 1, head, a)
            parse_set(t, ld, oname, a) || return _new_order_table_err(ld, options)
            PL_close_foreign_frame(ld, fid)
        elseif key == sym_key(mk_sym(T, Symbol("="))) && arity == 2
            fid = PL_open_foreign_frame(ld)
            c = PL_new_term_ref(ld)
            PL_get_arg(ld, 1, head, c) || return FFALSE
            from_c = get_char(ld, c)
            from_c === nothing && return FFALSE
            PL_get_arg(ld, 2, head, c) || return FFALSE
            to_c = get_char(ld, c)
            to_c === nothing && return FFALSE
            ORD_set!(t, from_c, to_c)
            PL_close_foreign_frame(ld, fid)
        else
            return _new_order_table_err(ld, options)
        end
    end
    PL_get_nil(ld, tail) || return _new_order_table_err(ld, options)

    register_table(_query_gd(ld), t)

    return FTRUE
end

# ORIGINAL (S13TAB): the label `err1` of `pl_new_order_table`.
"Report the options of `new_order_table/2` and fail."
function _new_order_table_err(ld::PL_local_data, options::term_t)::foreign_t
    error_func(ld, TABLE_ERR_INSTANTIATION, "new_order_table/2", 2, options)
    return FFALSE
end

# PORT: order.c unify_mapped_code
"Unify `to` with the class name or the value `ti` (order.c)."
function unify_mapped_code(ld::PL_local_data{T}, to::term_t, ti::Int32)::Bool where {T}
    if ti == ORD_BREAK
        return PL_unify_atom(ld, to, mk_sym(T, Symbol("break")))
    elseif ti == ORD_IGNORE
        return PL_unify_atom(ld, to, mk_sym(T, :ignore))
    elseif ti == ORD_TAG
        return PL_unify_atom(ld, to, mk_sym(T, :tag))
    end
    return PL_unify_integer(ld, to, Int(ti))
end

# PORT: order.c pl_order_table_mapping as pl_order_table_mapping3_va
# DIVERGES: (3); a pruned call answers true before it reads an argument (upstream reads the handle first; the result
# of a pruned call is not used).
"`order_table_mapping(+Table, ?From, ?To)`, nondeterministic (order.c)."
function pl_order_table_mapping3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ctl = PL_foreign_control(PL__ctx)
    ctl == FRG_CUTTED && return FTRUE
    handle = PL__t0
    from = PL__t0 + 1
    to = PL__t0 + 2

    t = get_order_table(ld, handle)
    t === nothing && return FFALSE

    n = PL_get_integer(ld, from)
    n !== nothing && 0 <= n <= 255 &&
        return unify_mapped_code(ld, to, ORD(t, n)) ? FTRUE : FFALSE

    if PL_is_variable(ld, from)
        f = ctl == FRG_FIRST_CALL ? 0 : Int(PL_foreign_context(PL__ctx))
        while f <= 255 && !unify_mapped_code(ld, to, ORD(t, f))
            f += 1
        end
        if f <= 255
            PL_unify_integer(ld, from, f) || return FFALSE
            return PL_retry(f + 1)
        end
        return FFALSE
    end

    return FFALSE
end

#                    ******************************
#                    *        DEFAULT TABLES      *
#                    ******************************

# PORT: order.c get_order_table
# DIVERGES: returns the table, or `nothing`.
"The order table the atom `handle` names, or `nothing` (order.c)."
function get_order_table(
    ld::PL_local_data{T}, handle::term_t
)::Union{Nothing, ordtable{T}} where {T}
    name = PL_get_atom(ld, handle)
    name === nothing && return nothing
    return findOrdTable(_query_gd(ld), name)
end

# ORIGINAL (S13TAB): `*s` of a NUL-terminated string; see (1).
"The byte `i` of `s`, or the terminating NUL."
@inline _ord_byte(s::Vector{UInt8}, i::Int)::UInt8 = i <= length(s) ? @inbounds(s[i]) : 0x00

# PORT: order.c compare_strings_
# DIVERGES: (1); takes the index of `s2`'s start and returns the answer with the index where `s2` stopped (upstream:
# `*S2`, which it leaves alone when the answer is not 0).
"Compare the `n` bytes of `s1` from `i1` with `s2` from `i2` by the order table `ot` (order.c)."
function compare_strings_(
    s1::Vector{UInt8}, s2::Vector{UInt8}, i2::Int, n::Int, ot::ordtable
)::Tuple{Int, Int}
    i1 = 1
    start2 = i2

    while true
        i1 > n && return (0, i2)                            # equal

        o1 = ORD(ot, _ord_byte(s1, i1))
        o2 = ORD(ot, _ord_byte(s2, i2))

        if o1 == o2
            o1 == ORD_END && return (0, i2)                 # equal

            if o1 == ORD_BREAK                              # a break, loop on both
                while i1 <= length(s1) && ORD(ot, _ord_byte(s1, i1)) == ORD_BREAK
                    i1 += 1
                end
                while i2 <= length(s2) && ORD(ot, _ord_byte(s2, i2)) == ORD_BREAK
                    i2 += 1
                end
                continue
            end

            i1 += 1
            i2 += 1
            continue
        end

        # ignore stuff
        if o1 == ORD_IGNORE
            i1 += 1
            continue
        end
        if o2 == ORD_IGNORE
            i2 += 1
            continue
        end

        return (o1 < o2 ? -1 : 1, start2)
    end
end

# PORT: order.c compare_strings
"Compare the `n` bytes of `s1` with `s2`, from its byte `i2`, by the order table `ot` (order.c)."
function compare_strings(
    s1::Vector{UInt8}, s2::Vector{UInt8}, n::Int, ot::ordtable, i2::Int=1
)::Int
    return compare_strings_(s1, s2, i2, n, ot)[1]
end

# ORIGINAL (S13TAB): the `flags` of the four string predicates.
"The conversion flags of the string predicates of order.c."
const _ORD_CVT = CVT_ATOM | CVT_STRING | CVT_LIST | CVT_EXCEPTION

# PORT: order.c pl_compare_strings as pl_compare_strings4_va
# DIVERGES: (3); no `BUF_RING`: the bytes are owned by the caller. As upstream, both texts are read into one length: the comparison runs over the length of the
# SECOND text.
"`compare_strings(+Table, +S1, +S2, -Result)` (order.c)."
function pl_compare_strings4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ord = PL__t0
    ot = get_order_table(ld, ord)
    if ot === nothing
        error_func(ld, TABLE_ERR_INSTANTIATION, "compare_strings/4", 1, ord)
        return FFALSE
    end
    r1 = PL_get_nchars(ld, PL__t0 + 1, _ORD_CVT)
    r1 === nothing && return FFALSE
    s1 = r1[2]
    r2 = PL_get_nchars(ld, PL__t0 + 2, _ORD_CVT)
    r2 === nothing && return FFALSE
    len, s2 = r2

    rval = compare_strings(s1, s2, len, ot)

    a = if rval == 0
        mk_sym(T, Symbol("="))
    elseif rval < 0
        mk_sym(T, Symbol("<"))
    else
        mk_sym(T, Symbol(">"))
    end
    return PL_unify_atom(ld, PL__t0 + 3, a) ? FTRUE : FFALSE
end

# PORT: order.c pl_prefix_string as pl_prefix_string3_va
# DIVERGES: (3).
"`prefix_string(+Table, +Prefix, +String)` (order.c)."
function pl_prefix_string3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ord = PL__t0
    ot = get_order_table(ld, ord)
    if ot === nothing
        error_func(ld, TABLE_ERR_INSTANTIATION, "prefix_string/3", 1, ord)
        return FFALSE
    end
    r1 = PL_get_nchars(ld, PL__t0 + 1, _ORD_CVT)
    r1 === nothing && return FFALSE
    l1, s1 = r1
    r2 = PL_get_nchars(ld, PL__t0 + 2, _ORD_CVT)
    r2 === nothing && return FFALSE
    l2, s2 = r2

    l1 <= l2 && compare_strings(s1, s2, l1, ot) == 0 && return FTRUE

    return FFALSE
end

# PORT: order.c pl_prefix_string4 as pl_prefix_string4_va
# DIVERGES: (3).
"`prefix_string(+Table, +Prefix, -Rest, +String)` (order.c)."
function pl_prefix_string4_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ord = PL__t0
    ot = get_order_table(ld, ord)
    if ot === nothing
        error_func(ld, TABLE_ERR_INSTANTIATION, "prefix_string/4", 1, ord)
        return FFALSE
    end
    r1 = PL_get_nchars(ld, PL__t0 + 1, _ORD_CVT)
    r1 === nothing && return FFALSE
    l1, s1 = r1
    r2 = PL_get_nchars(ld, PL__t0 + 3, _ORD_CVT)
    r2 === nothing && return FFALSE
    l2, s2 = r2

    if l1 <= l2
        rval, rest = compare_strings_(s1, s2, 1, l1, ot)
        if rval == 0
            return PL_unify_atom_chars(ld, PL__t0 + 2, s2[rest:end]) ? FTRUE : FFALSE
        end
    end

    return FFALSE
end

# PORT: order.c pl_sub_string as pl_sub_string3_va
# DIVERGES: (3).
"`sub_string(+Table, +Sub, +String)` (order.c)."
function pl_sub_string3_va(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    ord = PL__t0
    ot = get_order_table(ld, ord)
    if ot === nothing
        error_func(ld, TABLE_ERR_INSTANTIATION, "sub_string/3", 1, ord)
        return FFALSE
    end
    r1 = PL_get_nchars(ld, PL__t0 + 1, _ORD_CVT)
    r1 === nothing && return FFALSE
    l1, s1 = r1
    r2 = PL_get_nchars(ld, PL__t0 + 2, _ORD_CVT)
    r2 === nothing && return FFALSE
    l2, s2 = r2

    offset = 0
    while l1 + offset <= l2
        compare_strings(s1, s2, l1, ot, offset + 1) == 0 && return FTRUE
        offset += 1
    end

    return FFALSE
end

#                    ******************************
#                    *            INSTALL         *
#                    ******************************

# PORT: order.c install_order as order_extension
"order.c's registration table."
const order_extension = (
    PL_extension("new_order_table", 2, pl_new_order_table2_va, PL_FA_VARARGS),
    PL_extension(
        "order_table_mapping", 3, pl_order_table_mapping3_va,
        PL_FA_NONDETERMINISTIC | PL_FA_VARARGS
    ),
    PL_extension("compare_strings", 4, pl_compare_strings4_va, PL_FA_VARARGS),
    PL_extension("prefix_string", 3, pl_prefix_string3_va, PL_FA_VARARGS),
    PL_extension("prefix_string", 4, pl_prefix_string4_va, PL_FA_VARARGS),
    PL_extension("sub_string", 3, pl_sub_string3_va, PL_FA_VARARGS)
)

# PORT: order.c install_order
# DIVERGES: binds each predicate into `m` at `_EXT_ORDER_FIRST + k` (src/pl-ext.jl).
"Make the standard tables and register the predicates of order.c in the module `m` (order.c `install_order`)."
function install_order(
    gd::PL_global_data{T}, ld::PL_local_data{T}, m::module_t{T}
)::Nothing where {T}
    init_constants(gd)

    for (k, e) in enumerate(order_extension)
        bindForeign!(gd, ld, m, e.predicate_name, e.arity, _EXT_ORDER_FIRST + k, e.flags)
    end
    return nothing
end
