# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ b8907abd09d8
# CLASS: code
# COPYRIGHT: Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13RDF18: of rdf_db.c the saving of a database, the MD5 digests of the triples and the locking of their atoms.
# NOT PORTED: the temporary store of the saved entries (tmp_store is an allocator, which Julia's is).

#=******************************
                 *             SAVE             *
                 ******************************=#

# PORT: rdf_db.c SAVE_MAGIC
const SAVE_MAGIC = "RDF-dump\n"
# PORT: rdf_db.c SAVE_VERSION
const SAVE_VERSION = 2

# PORT: rdf_db.c saved
# DIVERGES: the union `value` holds the atom word, the predicate or the literal; `as` is `as_`.
"A thing already written to the file and the number it was given (rdf_db.c)."
mutable struct saved
    const value::Union{word, predicate, literal}
    const as_::Int
    next::Union{Nothing, saved}
end

# PORT: rdf_db.c saved_table
# DIVERGES: `saved_size` is the length of the vector; there is no `store`.
"A chained hash table of saved things (rdf_db.c)."
mutable struct saved_table
    saved_table::Vector{Union{Nothing, saved}}
    saved_id::Int
end

# ORIGINAL: C's unused table of a save_context of an old version.
saved_table() = saved_table(Union{Nothing, saved}[], 0)

# PORT: rdf_db.c saved_hash
# DIVERGES: an object is hashed by its identity, C by its pointer; the order of a chain is not written to the file.
"The hash of `value` from `seed` (rdf_db.c)."
function saved_hash(value::Union{word, predicate, literal}, seed::UInt32)::UInt32
    key = value isa word ? value : UInt64(objectid(value))
    return rdf_murmer_hash((key,), 8, seed)
end

# PORT: rdf_db.c init_saved_table
# DIVERGES: no database and no store (the allocator is Julia's).
"Make `tab` an empty table (rdf_db.c)."
function init_saved_table(tab::saved_table)::Nothing
    tab.saved_table = Vector{Union{Nothing, saved}}(nothing, 64)
    tab.saved_id = 0
    return nothing
end

# PORT: rdf_db.c resize_saved
# DIVERGES: no database (the allocator is Julia's).
"Double the number of chains of `tab` (rdf_db.c)."
function resize_saved(tab::saved_table)::Nothing
    newsize = length(tab.saved_table) * 2
    newt = Vector{Union{Nothing, saved}}(nothing, newsize)

    for head in tab.saved_table
        c = head
        while c !== nothing
            hash = Int(saved_hash(c.value, UInt32(MURMUR_SEED)) % newsize)

            n = c.next
            c.next = newt[hash + 1]
            newt[hash + 1] = c
            c = n
        end
    end

    tab.saved_table = newt
    return nothing
end

# PORT: rdf_db.c lookup_saved
"The entry of `value` in `tab`, or `nothing` (rdf_db.c)."
function lookup_saved(
    tab::saved_table, value::Union{word, predicate, literal}
)::Union{Nothing, saved}
    hash = Int(saved_hash(value, UInt32(MURMUR_SEED)) % length(tab.saved_table))
    s = tab.saved_table[hash + 1]
    while s !== nothing
        s.value === value && return s
        s = s.next
    end
    return nothing
end

# PORT: rdf_db.c add_saved
# DIVERGES: no database; the allocation does not answer NULL.
"Give `value` the next number of `tab` (rdf_db.c)."
function add_saved(tab::saved_table, value::Union{word, predicate, literal})::saved
    tab.saved_id ÷ 4 > length(tab.saved_table) && resize_saved(tab)

    hash = Int(saved_hash(value, UInt32(MURMUR_SEED)) % length(tab.saved_table))
    s = saved(value, tab.saved_id, tab.saved_table[hash + 1])
    tab.saved_id += 1
    tab.saved_table[hash + 1] = s
    return s
end

# PORT: rdf_db.c save_context as rdf_save_context
# DIVERGES: no `store`; the name `save_context` is pl-trace.c's function in this module.
"The tables of one save (rdf_db.c)."
mutable struct rdf_save_context
    const atoms::saved_table
    const literals::saved_table
    const predicates::saved_table
    version::Int                                  # current save version
end

# ORIGINAL: C's `save_context ctx;` on the stack.
rdf_save_context() = rdf_save_context(saved_table(), saved_table(), saved_table(), 0)

# PORT: rdf_db.c init_saved
# DIVERGES: no database (the allocator is Julia's). There is no destroy_saved and no destroy_saved_table: the collector
# does it.
"Prepare `ctx` for a save of `version` (rdf_db.c)."
function init_saved(ctx::rdf_save_context, version::Int)::Nothing
    init_saved_table(ctx.atoms)
    if version > 2
        init_saved_table(ctx.literals)
        init_saved_table(ctx.predicates)
    end
    ctx.version = version
    return nothing
end

# PORT: rdf_db.c lookup_saved_atom
lookup_saved_atom(ctx::rdf_save_context, a::word) = lookup_saved(ctx.atoms, a)

# PORT: rdf_db.c add_saved_atom
add_saved_atom(ctx::rdf_save_context, a::word) = add_saved(ctx.atoms, a)

# PORT: rdf_db.c lookup_saved_literal
lookup_saved_literal(ctx::rdf_save_context, l::literal) = lookup_saved(ctx.literals, l)

# PORT: rdf_db.c add_saved_literal
add_saved_literal(ctx::rdf_save_context, l::literal) = add_saved(ctx.literals, l)

# PORT: rdf_db.c lookup_saved_predicate
lookup_saved_predicate(ctx::rdf_save_context, p::predicate) =
    lookup_saved(ctx.predicates, p)

# PORT: rdf_db.c add_saved_predicate
add_saved_predicate(ctx::rdf_save_context, p::predicate) = add_saved(ctx.predicates, p)

# PORT: rdf_db.c PLMINLONG
const PLMINLONG = typemin(Int64)

# PORT: rdf_db.c save_int
"Write `n` in the variable length format: the top two bits of the first byte give the length (rdf_db.c)."
function save_int(fd::IOSTREAM, n::Int64)::Nothing
    absn = n >= 0 ? n : -n

    if n != PLMINLONG
        if absn < (1 << 5)
            Sputc(Int(n & 0x3f), fd)
            return nothing
        elseif absn < (1 << 13)
            Sputc(Int(((n >> 8) & 0x3f) | (1 << 6)), fd)
            Sputc(Int(n & 0xff), fd)
            return nothing
        elseif absn < (1 << 21)
            Sputc(Int(((n >> 16) & 0x3f) | (2 << 6)), fd)
            Sputc(Int((n >> 8) & 0xff), fd)
            Sputc(Int(n & 0xff), fd)
            return nothing
        end
    end

    m = sizeof(n)
    while ((absn >> (((m - 1) * 8) - 1)) & 0x1ff) == 0
        m -= 1
    end

    Sputc(m | (3 << 6), fd)

    while m > 0
        Sputc(Int((n >> ((m - 1) * 8)) & 0xff), fd)
        m -= 1
    end
    return nothing
end

# PORT: rdf_db.c save_double
# DIVERGES: the bytes are taken from the bits, lowest first, where C indexes memory through `double_byte_order`.
"Write the 8 bytes of `f`, lowest first (rdf_db.c)."
function save_double(fd::IOSTREAM, f::Float64)::Bool
    bits = reinterpret(UInt64, f)
    for i in 0:7
        Sputc(Int((bits >> (8 * i)) & 0xff), fd)
    end
    return true
end

# PORT: rdf_db.c save_atom
# DIVERGES: the engine is an argument, the database is not.
"Write the atom `a`: its number if it was written before, else its text (rdf_db.c)."
function save_atom(ld::PL_local_data, out::IOSTREAM, a::word, ctx::rdf_save_context)::Bool
    s = lookup_saved_atom(ctx, a)
    if s !== nothing
        Sputc(Int('X'), out)
        save_int(out, Int64(s.as_))
        return true
    end
    add_saved_atom(ctx, a)

    x = atomValue(ld.atoms, a)
    if x.type !== ucs_atom
        Sputc(Int('A'), out)
        save_int(out, Int64(x.length))
        for i in 1:(x.length)
            Sputc(Int(x.name[i]), out)
        end
    else
        wchars = reinterpret(UInt32, x.name[1:(x.length)])
        enc = out.encoding

        Sputc(Int('W'), out)
        save_int(out, Int64(length(wchars)))
        out.encoding = ENC_UTF8
        for c in wchars
            Sputcode(Int(c), out)
        end
        out.encoding = enc
    end
    return true
end

# PORT: rdf_db.c save_predicate
# DIVERGES: the engine is an argument, the database is not.
"Write the predicate `p` (rdf_db.c)."
function save_predicate(
    ld::PL_local_data, out::IOSTREAM, p::predicate, ctx::rdf_save_context
)::Bool
    if ctx.version > 2
        s = lookup_saved_predicate(ctx, p)
        if s !== nothing
            Sputc(Int('X'), out)
            save_int(out, Int64(s.as_))
            return true
        end
        add_saved_predicate(ctx, p)
        Sputc(Int('P'), out)
    end

    return save_atom(ld, out, p.name, ctx)
end

# PORT: rdf_db.c save_literal
# DIVERGES: the engine is an argument, the database is not.
"Write the literal `lit` (rdf_db.c)."
function save_literal(
    ld::PL_local_data, out::IOSTREAM, lit::literal, ctx::rdf_save_context
)::Bool
    if ctx.version > 2
        s = lookup_saved_literal(ctx, lit)
        if s !== nothing
            Sputc(Int('X'), out)
            save_int(out, Int64(s.as_))
            return true
        end
        add_saved_literal(ctx, lit)
    end

    if lit.qualifier != Q_NONE
        @assert lit.type_or_lang != 0
        Sputc(Int(lit.qualifier == Q_LANG ? 'l' : 't'), out)
        save_atom(ld, out, ID_ATOM(lit.type_or_lang), ctx)
    end

    if lit.objtype == OBJ_STRING
        Sputc(Int('L'), out)
        save_atom(ld, out, lit.string, ctx)
    elseif lit.objtype == OBJ_INTEGER
        Sputc(Int('I'), out)
        save_int(out, lit.integer)
    elseif lit.objtype == OBJ_DOUBLE
        Sputc(Int('F'), out)
        save_double(out, lit.real)
    elseif lit.objtype == OBJ_TERM
        Sputc(Int('T'), out)
        save_int(out, Int64(length(lit.record)))
        for b in lit.record
            Sputc(Int(b), out)
        end
    else
        throw(ErrorException("save_literal: illegal object type"))
    end
    return true
end

# PORT: rdf_db.c write_triple
# DIVERGES: the engine is an argument, the database is not.
"Write the triple `t` (rdf_db.c)."
function write_triple(
    ld::PL_local_data, out::IOSTREAM, t::triple, ctx::rdf_save_context
)::Nothing
    Sputc(Int('T'), out)

    save_atom(ld, out, ID_ATOM(t.subject_id), ctx)
    save_predicate(ld, out, t.predicate_r::predicate, ctx)

    if t.object_is_literal
        save_literal(ld, out, t.object_literal::literal, ctx)
    else
        Sputc(Int('R'), out)
        save_atom(ld, out, t.object_resource, ctx)
    end

    save_atom(ld, out, ID_ATOM(t.graph_id), ctx)
    save_int(out, Int64(t.line))
    return nothing
end

# PORT: rdf_db.c write_source
# DIVERGES: the engine is an argument.
"Write the source file of the graph `src` and its time, if it has one (rdf_db.c)."
function write_source(
    ld::PL_local_data, db::rdf_db, out::IOSTREAM, src::word, ctx::rdf_save_context
)::Nothing
    s = existing_graph(db, src)

    if s !== nothing && s.source != 0
        Sputc(Int('F'), out)
        save_atom(ld, out, s.source, ctx)
        Sputc(Int('t'), out)
        save_double(out, s.modified)
    end
    return nothing
end

# PORT: rdf_db.c write_md5
"Write the digest of the graph `src`, if there is one (rdf_db.c)."
function write_md5(db::rdf_db, out::IOSTREAM, src::word)::Nothing
    s = existing_graph(db, src)

    if s !== nothing
        Sputc(Int('M'), out)
        for i in 1:16
            Sputc(Int(s.digest[i]), out)
        end
    end
    return nothing
end

# PORT: rdf_db.c save_db
# DIVERGES: the engine and the database are arguments (a query does not hold its database).
"Write the triples the query `q` sees, of the graph `src` or of all (`src` 0), to `out` (rdf_db.c)."
function save_db(
    ld::PL_local_data,
    db::rdf_db,
    q::rdf_query,
    out::IOSTREAM,
    src::word,
    version::Int
)::Bool
    p = triple()
    ctx = rdf_save_context()
    tw = triple_walker(0, 0, 0, nothing, nothing, nothing)

    init_saved(ctx, version)

    Sfprintf(out, SAVE_MAGIC)
    save_int(out, Int64(version))
    if src != 0
        Sputc(Int('S'), out)                      # start of graph header
        save_atom(ld, out, src, ctx)
        write_source(ld, db, out, src, ctx)
        write_md5(db, out, src)
        p.graph_id = src
        p.indexed = BY_G
    else
        p.indexed = BY_NONE
    end
    Sferror(out) != 0 && return false

    init_triple_walker(ld, tw, db, p, Int(p.indexed))
    while true
        t = next_triple(tw)
        t === nothing && break

        t2 = alive_triple(db, q, t)
        if t2 !== nothing && (src == 0 || ID_ATOM(t2.graph_id) == src)
            write_triple(ld, out, t2, ctx)
            Sferror(out) != 0 && return false
        end
    end
    Sputc(Int('E'), out)
    Sferror(out) != 0 && return false

    return true
end

# PORT: rdf_db.c rdf_save_db
# (PL_register_foreign("rdf_save_db_", 3, rdf_save_db, 0))
"`rdf_save_db_(+Stream, ?Graph, +Version)` (rdf_db.c)."
function rdf_save_db(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)

    out = PL_get_stream_handle(ld, PL__t0)
    if out === nothing
        PL_type_error(ld, "stream", PL__t0)
        return FFALSE
    end
    src = get_atom_or_var_ex(ld, PL__t0 + 1)
    src === nothing && return FFALSE
    v = PL_get_integer(ld, PL__t0 + 2)
    v === nothing && return FFALSE
    if v < 2 || v > 3
        PL_domain_error(ld, "rdf_db_save_version", PL__t0 + 2)
        return FFALSE
    end

    q = open_query(ld, db)
    q === nothing && return FFALSE
    rc = save_db(ld, db, q, out, src, Int(v))
    close_query(ld, db, q)
    return rc ? FTRUE : FFALSE
end

#=******************************
                 *          MD5 SUPPORT         *
                 ******************************=#

# PORT: rdf_db.c md5_type
# md5_type is used to keep the MD5 independent from the internal numbers; indexed by OBJ_* + 1.
const md5_type = (0x00, 0x03, 0x04, 0x02, 0x05)

# semweb's md5.c is clib's with `int` lengths where clib's has `size_t`: its `md5_init`, `md5_append`, `md5_finish` and `md5_process` are
# those of packages/clib/md5.jl.
# ORIGINAL: C passes a pointer and a length to md5_append; the port of md5_append takes the bytes as a vector.
"Append the bytes `s` to the message of `state`."
_md5_add(state::md5_state_t, s::Vector{UInt8})::Nothing = md5_append(state, s, length(s))

# ORIGINAL: C's PL_blob_data(a, &len, NULL) of an atom that is alive.
"The bytes of the atom word `a`."
function _rdf_blob(ld::PL_local_data, a::word)::Vector{UInt8}
    s, len, _ = PL_blob_data(ld, a)
    s === nothing && throw(ErrorException("_rdf_blob: not an atom"))
    return len == length(s) ? s : s[1:len]
end

# PORT: rdf_db.c md5_triple
# DIVERGES: the engine is an argument. The predicate is the resolved one, as C reads `t->predicate.r`.
"Put the MD5 of the triple `t` in `digest` (rdf_db.c)."
function md5_triple(ld::PL_local_data, t::triple, digest::Vector{UInt8})::Nothing
    state = md5_state_t()
    md5_init(state)
    _md5_add(state, _rdf_blob(ld, ID_ATOM(t.subject_id)))
    _md5_add(state, UInt8[UInt8('P')])
    _md5_add(state, _rdf_blob(ld, (t.predicate_r::predicate).name))
    tmp = UInt8[UInt8('O'), 0x00]
    lit = t.object_is_literal ? t.object_literal : nothing
    local s::Vector{UInt8}
    if lit !== nothing
        tmp[2] = md5_type[lit.objtype + 1]
        if lit.objtype == OBJ_STRING
            s = _rdf_blob(ld, lit.string)
        elseif lit.objtype == OBJ_INTEGER            # TBD: byte order issues
            s = collect(reinterpret(UInt8, Int64[lit.integer]))
        elseif lit.objtype == OBJ_DOUBLE
            s = collect(reinterpret(UInt8, Float64[lit.real]))
        elseif lit.objtype == OBJ_TERM
            s = lit.record
        else
            throw(ErrorException("md5_triple: illegal object type"))
        end
    else
        s = _rdf_blob(ld, t.object_resource)
        tmp[2] = 0x01                                # old OBJ_RESOURCE
    end
    md5_append(state, tmp, 2)
    _md5_add(state, s)
    if lit !== nothing && lit.qualifier != Q_NONE
        @assert lit.type_or_lang != 0
        _md5_add(state, UInt8[lit.qualifier == Q_LANG ? UInt8('l') : UInt8('t')])
        _md5_add(state, _rdf_blob(ld, ID_ATOM(lit.type_or_lang)))
    end
    if t.graph_id != 0
        _md5_add(state, UInt8[UInt8('S')])
        _md5_add(state, _rdf_blob(ld, ID_ATOM(t.graph_id)))
    end

    copyto!(digest, md5_finish(state))
    return nothing
end

# PORT: rdf_db.c sum_digest
"Add `add` to `digest`, byte by byte (rdf_db.c)."
function sum_digest(digest::Vector{UInt8}, add::Vector{UInt8})::Nothing
    for i in 1:16
        digest[i] += add[i]
    end
    return nothing
end

# PORT: rdf_db.c dec_digest
"Subtract `add` from `digest`, byte by byte (rdf_db.c)."
function dec_digest(digest::Vector{UInt8}, add::Vector{UInt8})::Nothing
    for i in 1:16
        digest[i] -= add[i]
    end
    return nothing
end

# PORT: rdf_db.c md5_unify_digest as rdf_md5_unify_digest
# DIVERGES: the engine is an argument.
"Unify `t` with the atom of the 32 hexadecimal digits of `digest` (rdf_db.c)."
function rdf_md5_unify_digest(ld::PL_local_data, t::term_t, digest::Vector{UInt8})::Bool
    hex_output = Vector{UInt8}(undef, 16 * 2)
    hexd = codeunits("0123456789abcdef")
    pi = 1
    for di in 1:16
        hex_output[pi] = hexd[((digest[di] >> 4) & 0x0f) + 1]
        hex_output[pi + 1] = hexd[(digest[di] & 0x0f) + 1]
        pi += 2
    end

    return PL_unify_atom_nchars(ld, t, 16 * 2, hex_output)
end

# PORT: rdf_db.c rdf_md5
# (PL_register_foreign("rdf_md5", 2, rdf_md5, 0))
"`rdf_md5(?Graph, -MD5)` (rdf_db.c)."
function rdf_md5(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)

    src = get_atom_or_var_ex(ld, PL__t0)
    src === nothing && return FFALSE

    if src != 0
        s = existing_graph(db, src)
        digest = s !== nothing && !s.erased ? s.digest : zeros(UInt8, 16)
        return rdf_md5_unify_digest(ld, PL__t0 + 1, digest) ? FTRUE : FFALSE
    end

    digest = zeros(UInt8, 16)
    for i in 0:((@atomic db.graphs.bucket_count) - 1)
        block, k = _graph_bucket(db, i)
        g = block[k]
        while g !== nothing
            sum_digest(digest, g.digest)
            g = @atomic g.next
        end
    end

    return rdf_md5_unify_digest(ld, PL__t0 + 1, digest) ? FTRUE : FFALSE
end

# PORT: rdf_db.c rdf_atom_md5
# (PL_register_foreign("rdf_atom_md5", 3, rdf_atom_md5, 0))
"`rdf_atom_md5(+Text, +Times, -MD5)` (rdf_db.c)."
function rdf_atom_md5(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    text = PL_get_nchars(ld, PL__t0, CVT_ALL | REP_UTF8 | CVT_EXCEPTION)
    text === nothing && return FFALSE
    len, s = text
    n = PL_get_integer_ex(ld, PL__t0 + 1)
    n === nothing && return FFALSE
    if n < 1
        PL_domain_error(ld, "positive_integer", PL__t0 + 1)
        return FFALSE
    end

    digest = zeros(UInt8, 16)
    for i in 1:n
        state = md5_state_t()
        md5_init(state)
        md5_append(state, s, len)
        copyto!(digest, md5_finish(state))
        s = digest
        len = 16
    end

    return rdf_md5_unify_digest(ld, PL__t0 + 2, digest) ? FTRUE : FFALSE
end

#=******************************
                 *             ATOMS            *
                 ******************************=#

# Lock atoms in triple against AGC. Note that the predicate name is locked in the predicate structure.

# PORT: rdf_db.c lock_atoms
# DIVERGES: the engine is an argument.
"Count the atoms of the triple `t` as used, once (rdf_db.c)."
function lock_atoms(ld::PL_local_data, db::rdf_db, t::triple)::Nothing
    if !t.atoms_locked
        t.atoms_locked = true

        register_resource(ld, db.resources, ID_ATOM(t.subject_id))
        if t.object_is_literal
            lock_atoms_literal(ld, t.object_literal::literal)
        else
            register_resource(ld, db.resources, t.object_resource)
        end
    end
    return nothing
end

# PORT: rdf_db.c unlock_atoms
# DIVERGES: the engine is an argument.
"Give up the atoms of the triple `t` (rdf_db.c)."
function unlock_atoms(ld::PL_local_data, db::rdf_db, t::triple)::Nothing
    if t.atoms_locked
        t.atoms_locked = false

        unregister_resource(db.resources, ID_ATOM(t.subject_id))
        if t.object_is_literal
            lit = t.object_literal::literal
            lit.shared || unlock_atoms_literal(ld, lit)
        else
            unregister_resource(db.resources, t.object_resource)
        end
    end
    return nothing
end
