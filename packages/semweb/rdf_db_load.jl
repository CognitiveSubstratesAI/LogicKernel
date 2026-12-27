# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ b8907abd09d8
# CLASS: code
# COPYRIGHT: Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13RDF22: of rdf_db.c the loading of a saved database (load_int to rdf_load_db).

#=******************************
                 *             LOAD             *
                 ******************************=#

# PORT: rdf_db.c load_int
# DIVERGES: a negative shift of a corrupt file shifts the other way, where C's is undefined.
"Read an integer written by `save_int` (rdf_db.c)."
function load_int(fd::IOSTREAM)::Int64
    first = Int64(Sgetc(fd))

    if (first & 0xc0) == 0                        # 99% of them: speed up a bit
        first <<= (64 - 6)
        first >>= (64 - 6)

        return first
    end

    bytes = Int((first >> 6) & 0x3)
    first &= 0x3f

    if bytes <= 2
        for _ in 1:bytes
            first <<= 8
            first |= Sgetc(fd) & 0xff
        end

        shift = (sizeof(first) - 1 - bytes) * 8 + 2
    else
        bytes = Int(first)
        if bytes > sizeof(first)
            Sseterr(fd, SIO_FERR, "Illegal integer in RDF triple file")
            return Int64(0)
        end
        first = Int64(0)

        for _ in 1:bytes
            first <<= 8
            first |= Sgetc(fd) & 0xff
        end
        shift = (sizeof(first) - bytes) * 8
    end

    first = ((first % UInt64) << shift) % Int64
    first >>= shift

    return first
end

# PORT: rdf_db.c load_double
# DIVERGES: the bytes make the bits, lowest first, where C indexes memory through `double_byte_order`; the value is
# answered, `nothing` where C answers FALSE.
"Read the 8 bytes of a float; `nothing` at the end of the file (rdf_db.c)."
function load_double(fd::IOSTREAM)::Union{Nothing, Float64}
    bits = UInt64(0)
    for i in 0:7
        c = Sgetc(fd)

        c == -1 && return nothing
        bits |= UInt64(c & 0xff) << (8 * i)
    end

    return reinterpret(Float64, bits)
end

# PORT: rdf_db.c ld_array
# DIVERGES: a vector of one type, whose length is `loaded_id`, where C grows an array of `void*` itself.
"The things read so far, by the number they were given (rdf_db.c)."
struct ld_array{E}
    loaded_objects::Vector{E}
end

# PORT: rdf_db.c ld_context
# DIVERGES: `graph_name` and `graph_source` are atom words, 0 as in C for none.
"The state of a load (rdf_db.c)."
mutable struct ld_context
    const atoms::ld_array{word}
    const predicates::ld_array{predicate}
    const literals::ld_array{literal}
    graph_name::word                              # for single-graph files
    graph::Union{Nothing, graph}
    graph_source::word
    modified::Float64
    has_digest::Bool
    version::Int
    const digest::Vector{UInt8}                   # [16]
    const graph_table::atomset                    # multi-graph file
    const triples::triple_buffer
end

# ORIGINAL: C's `ld_context ctx;` on the stack and its memset().
ld_context() = ld_context(
    ld_array(word[]), ld_array(predicate[]), ld_array(literal[]), word(0), nothing,
    word(0),
    0.0, false, 0, zeros(UInt8, 16),
    atomset(Union{Nothing, atom_cell}[], 0, 0), triple_buffer()
)

# PORT: rdf_db.c add_object
# DIVERGES: no database (the allocator is Julia's, which does not answer NULL).
"Give `obj` the next number of `ar` (rdf_db.c)."
function add_object(obj::E, ar::ld_array{E})::Bool where {E}
    push!(ar.loaded_objects, obj)
    return true
end

# PORT: rdf_db.c add_atom
add_atom(a::word, ctx::ld_context)::Bool = add_object(a, ctx.atoms)

# PORT: rdf_db.c fetch_atom
"The atom numbered `idx`, 0 if there is none (rdf_db.c)."
function fetch_atom(ctx::ld_context, idx::Int)::word
    if 0 <= idx < length(ctx.atoms.loaded_objects)
        return ctx.atoms.loaded_objects[idx + 1]
    end

    return word(0)
end

# PORT: rdf_db.c load_error
"""
`load_error` flags the input as corrupt. The caller returns failure and the error is raised by `PL_release_stream`
(rdf_db.c).
"""
function load_error(in_::IOSTREAM, msg::String)::Bool
    Sferror(in_) != 0 || Sseterr(in_, SIO_FERR, msg)
    return false
end

# PORT: rdf_db.c load_length
"Read a length whose units of `unit` bytes fit the memory; -1 if it does not (rdf_db.c)."
function load_length(in_::IOSTREAM, unit::Int)::Int64
    len = load_int(in_)

    if len < 0 || len % UInt64 > typemax(UInt64) ÷ (unit % UInt64)
        load_error(in_, "Illegal length in RDF triple file")
        return Int64(-1)
    end

    return len
end

# ORIGINAL: C's `rdf_malloc` of a length that was read: `nothing` where C gets NULL.
function load_malloc(::Type{E}, len::Int)::Union{Nothing, Vector{E}} where {E}
    try
        return Vector{E}(undef, len)
    catch e
        e isa OutOfMemoryError || e isa ArgumentError || rethrow()
        return nothing
    end
end

# PORT: rdf_db.c load_atom
# DIVERGES: the engine is an argument, the database is not. PL_register_atom takes the reference PL_new_atom answers with, which
# destroy_load_context gives up. One buffer of the length read, where C uses one on the stack for a short atom; add_atom
# does not fail.
"Read an atom: by its number, or its text; 0 if there is none (rdf_db.c)."
function load_atom(ld::PL_local_data, in_::IOSTREAM, ctx::ld_context)::word
    c = Sgetc(in_)
    if c == Int('X')
        idx = Int(load_int(in_))
        a = fetch_atom(ctx, idx)

        a == 0 && load_error(in_, "Illegal atom reference in RDF triple file")
        return a
    elseif c == Int('A')
        len = load_length(in_, 1)
        len < 0 && return word(0)
        buf = load_malloc(UInt8, len)
        if buf === nothing
            load_error(in_, "Not enough memory")
            return word(0)
        end

        if Sfread(buf, 1, len, in_) != len
            load_error(in_, "Premature end of RDF triple file")
            return word(0)
        end
        a = _atom_word!(ld, PL_new_atom_nchars(ld, len, buf))
        PL_register_atom(ld.atoms, a)

        add_atom(a, ctx)
        return a
    elseif c == Int('W')
        len = load_length(in_, sizeof(UInt32))
        enc = in_.encoding

        len < 0 && return word(0)
        w = load_malloc(UInt32, len)
        if w === nothing
            load_error(in_, "Not enough memory")
            return word(0)
        end

        in_.encoding = ENC_UTF8
        i = 0
        while i < len
            ch = Sgetcode(in_)

            (ch < 0 || ch > 0x10ffff) && break
            i += 1
            w[i] = ch % UInt32
        end
        in_.encoding = enc

        t = i == len ? PL_new_atom_wchars(ld, len, w) : nothing
        if t === nothing
            load_error(in_, "Illegal text in RDF triple file")
            return word(0)
        end
        a = _atom_word!(ld, t)
        PL_register_atom(ld.atoms, a)

        add_atom(a, ctx)
        return a
    end
    load_error(in_, "Illegal atom in RDF triple file")
    return word(0)
end

# PORT: rdf_db.c add_predicate
add_predicate(p::predicate, ctx::ld_context)::Bool = add_object(p, ctx.predicates)

# PORT: rdf_db.c fetch_predicate
"The predicate numbered `idx`, `nothing` if there is none (rdf_db.c)."
function fetch_predicate(ctx::ld_context, idx::Int)::Union{Nothing, predicate}
    if 0 <= idx < length(ctx.predicates.loaded_objects)
        return ctx.predicates.loaded_objects[idx + 1]
    end

    return nothing
end

# PORT: rdf_db.c load_predicate
# DIVERGES: the engine is an argument.
"Read a predicate; `nothing` if there is none (rdf_db.c)."
function load_predicate(
    ld::PL_local_data, db::rdf_db, in_::IOSTREAM, ctx::ld_context
)::Union{Nothing, predicate}
    c = Sgetc(in_)
    if c == Int('X')
        idx = Int(load_int(in_))
        p = fetch_predicate(ctx, idx)

        p === nothing && load_error(in_, "Illegal predicate reference in RDF triple file")
        return p
    elseif c == Int('P')
        a = load_atom(ld, in_, ctx)
        if a != 0
            p = lookup_predicate(ld, db, a)
            add_predicate(p, ctx) && return p
            load_error(in_, "Not enough memory")
        end
        return nothing
    end
    load_error(in_, "Illegal predicate in RDF triple file")
    return nothing
end

# PORT: rdf_db.c add_literal
add_literal(lit::literal, ctx::ld_context)::Bool = add_object(lit, ctx.literals)

# PORT: rdf_db.c fetch_literal
"The literal numbered `idx`, `nothing` if there is none (rdf_db.c)."
function fetch_literal(ctx::ld_context, idx::Int)::Union{Nothing, literal}
    if 0 <= idx < length(ctx.literals.loaded_objects)
        return ctx.literals.loaded_objects[idx + 1]
    end

    return nothing
end

# PORT: rdf_db.c valid_term_record
# DIVERGES: the engine is an argument; the predicate is looked up at each call.
"""
`valid_term_record` verifies that the bytes form a valid external record by decoding them using fast_term_serialized/2,
which validates its input. PL_recorded_external() trusts its input (rdf_db.c).
"""
function valid_term_record(
    ld::PL_local_data{T}, rec::Vector{UInt8}, len::Int
)::Bool where {T}
    pred = PL_predicate(ld, "fast_term_serialized", 2, "system")
    rc = false

    fid = PL_open_foreign_frame(ld)
    if fid != 0
        av = PL_new_term_refs(ld, 2)

        rc =
            av != 0 &&
            PL_put_chars(ld, av + 1, Int(PL_STRING) | Int(REP_ISO_LATIN_1), len, rec) &&
            PL_call_predicate(
                _query_gd(ld), ld, nothing, PL_Q_NODEBUG | PL_Q_CATCH_EXCEPTION, pred, av
            )
        PL_discard_foreign_frame(ld, fid)
    end

    return rc
end

# ORIGINAL: the `switch(c)` of `load_literal`, C's `goto value` after a qualifier being the loop: false is its `goto error`.
"Read the value of `lit`, which starts with `c`."
function load_literal_value(
    ld::PL_local_data, in_::IOSTREAM, ctx::ld_context, lit::literal, c::Int
)::Bool
    while true
        if c == Int('L')
            a = load_atom(ld, in_, ctx)
            a == 0 && return false
            lit.objtype = OBJ_STRING
            lit.string = a
        elseif c == Int('I')
            lit.objtype = OBJ_INTEGER
            lit.integer = load_int(in_)
        elseif c == Int('F')
            lit.objtype = OBJ_DOUBLE
            f = load_double(in_)
            f === nothing && return load_error(in_, "Premature end of RDF triple file")
            lit.real = f
        elseif c == Int('T')
            len = load_length(in_, 1)
            len < 0 && return false
            s = load_malloc(UInt8, len)
            s === nothing && return load_error(in_, "Not enough memory")
            lit.objtype = OBJ_TERM
            lit.record = s
            lit.term_loaded = true                # see free_literal()

            if Sfread(s, 1, len, in_) != len || !valid_term_record(ld, s, len)
                return load_error(in_, "Illegal term in RDF triple file")
            end
        elseif c == Int('l') || c == Int('t')
            a = load_atom(ld, in_, ctx)
            a == 0 && return false
            lit.qualifier = c == Int('l') ? Q_LANG : Q_TYPE
            lit.type_or_lang = ATOM_ID(a)
            c = Sgetc(in_)
            continue
        else
            return load_error(in_, "Illegal literal in RDF triple file")
        end
        return true
    end
end

# PORT: rdf_db.c load_literal
# DIVERGES: the engine is an argument.
"Read the literal that starts with `c`; `nothing` if there is none (rdf_db.c)."
function load_literal(
    ld::PL_local_data, db::rdf_db, in_::IOSTREAM, ctx::ld_context, c::Int
)::Union{Nothing, literal}
    if c == Int('X') && ctx.version >= 3
        idx = Int(load_int(in_))
        found = fetch_literal(ctx, idx)

        if found === nothing
            load_error(in_, "Illegal literal reference in RDF triple file")
            return nothing
        end
        lock(db.lock_literal)
        try
            found.references += UInt32(1)
            @assert found.references != 0
        finally
            unlock(db.lock_literal)
        end
        return found
    end

    lit = new_literal(db)
    if !load_literal_value(ld, in_, ctx, lit, c)
        free_literal(ld, db, lit)                 # error:
        return nothing
    end

    if ctx.version >= 3
        lock_atoms_literal(ld, lit)
        lit = share_literal(ld, db, lit)

        add_literal(lit, ctx)
    end

    return lit
end

# ORIGINAL: `load_triple` between the allocation of `t` and the label `error:`; false is its `goto error`.
"Read what the triple `t` holds."
function load_triple_fields(
    ld::PL_local_data, db::rdf_db, in_::IOSTREAM, ctx::ld_context, t::triple
)::Bool
    a = load_atom(ld, in_, ctx)
    a == 0 && return false
    t.subject_id = ATOM_ID(a)
    if ctx.version < 3
        t.resolve_pred = true
        t.predicate_u = load_atom(ld, in_, ctx)
        t.predicate_u == 0 && return false
    else
        t.predicate_r = load_predicate(ld, db, in_, ctx)
        t.predicate_r === nothing && return false
    end
    c = Sgetc(in_)
    if c == Int('R')
        t.object_resource = load_atom(ld, in_, ctx)
        t.object_resource == 0 && return false
    else
        t.object_literal = load_literal(ld, db, in_, ctx, c)
        t.object_literal === nothing && return false
        t.object_is_literal = true
    end
    a = load_atom(ld, in_, ctx)
    a == 0 && return false
    t.graph_id = ATOM_ID(a)
    t.line = load_int(in_) % UInt32
    Sferror(in_) != 0 && return false
    ctx.graph === nothing && add_atomset(ctx.graph_table, ID_ATOM(t.graph_id))

    return true
end

# PORT: rdf_db.c load_triple
# DIVERGES: the engine is an argument; the unions are the fields predicate_r/predicate_u and
# object_literal/object_resource.
"Read one triple; `nothing` if there is none (rdf_db.c)."
function load_triple(
    ld::PL_local_data, db::rdf_db, in_::IOSTREAM, ctx::ld_context
)::Union{Nothing, triple}
    t = new_triple(db)

    load_triple_fields(ld, db, in_, ctx, t) && return t

    free_triple(ld, db, t, false)                 # error:
    return nothing
end

# PORT: rdf_db.c load_magic
"Whether the stream starts with SAVE_MAGIC (rdf_db.c)."
function load_magic(in_::IOSTREAM)::Bool
    for s in codeunits(SAVE_MAGIC)
        Sgetc(in_) != Int(s) && return false
    end

    return true
end

# Note that we have two types of saved states. One holding many named graphs and one holding the content of exactly one
# named graph.

# PORT: rdf_db.c load_db
# DIVERGES: the engine is an argument.
"Read a saved database into `ctx` (rdf_db.c)."
function load_db(
    ld::PL_local_data{T}, db::rdf_db, in_::IOSTREAM, ctx::ld_context
)::Bool where {T}
    load_magic(in_) || return false
    ctx.version = load_int(in_) % Int32
    if ctx.version < 2 || ctx.version > 3
        v = PL_new_term_ref(ld)

        if v != 0 && PL_put_integer(ld, v, ctx.version)
            return PL_domain_error(ld, "rdf_db_save_version", v)
        else
            return false
        end
    end

    while true
        c = Sgetc(in_)
        c == -1 && break                          # EOF
        if c == Int('T')
            t = load_triple(ld, db, in_, ctx)
            t === nothing && return false
            t.loaded = true
            buffer_triple(ctx.triples, t)
        elseif c == Int('S')                      # file holding exactly one graph: name of the graph
            ctx.graph_name = load_atom(ld, in_, ctx)
            ctx.graph_name == 0 && return false
        elseif c == Int('M')                      # MD5 of the graph
            for i in 1:16
                ctx.digest[i] = Sgetc(in_) % UInt8
            end
            ctx.has_digest = true
        elseif c == Int('F')                      # file of the graph
            ctx.graph_source = load_atom(ld, in_, ctx)
            ctx.graph_source == 0 && return false
        elseif c == Int('t')                      # end of one-graph handling
            f = load_double(in_)
            f === nothing && return load_error(in_, "Premature end of RDF triple file")
            ctx.modified = f
        elseif c == Int('E')                      # end of file
            return Sferror(in_) == 0
        end
        Sferror(in_) != 0 && return false
    end

    return load_error(in_, "Premature end of RDF triple file")
end

# PORT: rdf_db.c prepare_loaded_triples
# DIVERGES: the engine is an argument.
"Find the graph of a one-graph file and count the atoms of the triples read (rdf_db.c)."
function prepare_loaded_triples(ld::PL_local_data, db::rdf_db, ctx::ld_context)::Bool
    if ctx.graph_name != 0                        # lookup named graph
        g = lookup_graph(ld, db, ctx.graph_name)
        ctx.graph = g
        if ctx.graph_source != 0 && g.source != ctx.graph_source
            g.source != 0 && PL_unregister_atom(ld.atoms, g.source, ld)
            g.source = ctx.graph_source
            PL_register_atom(ld.atoms, g.source)
            g.modified = ctx.modified
        end

        if ctx.has_digest
            if g.md5
                g.md5 = false                     # kill repetitive MD5 update
            else
                ctx.has_digest = false
            end
        end
    else
        ctx.graph = nothing
    end

    for t in ctx.triples.items
        lock_atoms(ld, db, t)
    end

    return true
end

# PORT: rdf_db.c destroy_load_context
# DIVERGES: the engine is an argument; the arrays are the collector's.
"Give up what the load holds, and the triples if `delete_triples` (rdf_db.c)."
function destroy_load_context(
    ld::PL_local_data, db::rdf_db, ctx::ld_context, delete_triples::Bool
)::Nothing
    if delete_triples
        for t in ctx.triples.items
            free_triple(ld, db, t, false)
        end
    end

    free_triple_buffer(ctx.triples)

    for a in ctx.atoms.loaded_objects
        PL_unregister_atom(ld.atoms, a, ld)
    end
    return nothing
end

# PORT: rdf_db.c add_graph_context
"The list of graphs being unified (rdf_db.c)."
struct add_graph_context
    tail::term_t
    head::term_t
end

# PORT: rdf_db.c append_graph_to_list
# DIVERGES: the engine is an argument.
"Add `graph_` to the list of `ctx` (rdf_db.c)."
function append_graph_to_list(
    ld::PL_local_data, graph_::word, ctx::add_graph_context
)::Bool
    return PL_unify_list(ld, ctx.tail, ctx.head, ctx.tail) &&
           PL_unify_atom(ld, ctx.head, _atom_value(ld, graph_))
end

# PORT: rdf_db.c rdf_load_db
# (PL_register_foreign("rdf_load_db_", 3, rdf_load_db, 0))
# DIVERGES: there is no destroy_atomset: the set is dropped.
"`rdf_load_db_(+Stream, +Id, -Graphs)` (rdf_db.c)."
function rdf_load_db(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    stream = PL__t0
    id = PL__t0 + 1
    graphs = PL__t0 + 2
    db = rdf_current_db(ld)

    ba_arg2 = PL_new_term_ref(ld)
    ba_arg2 == 0 && return FFALSE

    in_ = PL_get_stream_handle(ld, stream)
    if in_ === nothing
        PL_type_error(ld, "stream", stream)
        return FFALSE
    end

    ctx = ld_context()
    init_atomset(ctx.graph_table)
    init_triple_buffer(ctx.triples)
    rc = load_db(ld, db, in_, ctx)
    PL_release_stream(ld, in_)

    if !rc ||
        !PL_put_atom(ld, ba_arg2, mk_sym(T, :begin)) ||
        !rdf_broadcast(ld, db, EV_LOAD, id, ba_arg2)
        destroy_load_context(ld, db, ctx, true)
        return FFALSE
    end

    rc = prepare_loaded_triples(ld, db, ctx)
    if rc
        gctx = add_graph_context(PL_copy_term_ref(ld, graphs), PL_new_term_ref(ld))

        rc =
            for_atomset(a -> append_graph_to_list(ld, a, gctx), ctx.graph_table) &&
            PL_unify_nil(ld, gctx.tail)
    end

    if rc
        q = open_query(ld, db)
        if q !== nothing
            add_triples(ld, db, q, ctx.triples.items, length(ctx.triples.items))
            close_query(ld, db, q)

            g = ctx.graph
            if g !== nothing
                if ctx.has_digest
                    sum_digest(g.digest, ctx.digest)
                    g.md5 = true
                end
                clear_modified(g)
            end
            rc = PL_cons_functor(
                ld, ba_arg2, PL_new_functor(ld, mk_sym(T, :end), 1), graphs
            )
            if rc
                rc = rdf_broadcast(ld, db, EV_LOAD, id, ba_arg2)
            end
            destroy_load_context(ld, db, ctx, false)

            return rc ? FTRUE : FFALSE
        end
    end

    err = PL_new_term_ref(ld)                     # error:
    if err != 0
        PL_put_atom(ld, err, mk_sym(T, :error))
        rdf_broadcast(ld, db, EV_LOAD, id, err)
    end
    destroy_load_context(ld, db, ctx, true)
    return FFALSE
end
