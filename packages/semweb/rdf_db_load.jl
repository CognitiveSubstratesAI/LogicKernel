# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13RDF22: of rdf_db.c the loading of a saved database (load_int to rdf_load_db).
# NOT PORTED: add_triples_consequences and the rest of rdf_db.c, which other files hold.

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
# answered, `nothing` where C answers FALSE (and sets 0.0, which the caller here does).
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

# PORT: rdf_db.c load_atom
# DIVERGES: the engine is an argument, the database is not. PL_register_atom takes the reference PL_new_atom answers with, which
# destroy_load_context gives up. One buffer of the length read, where C uses one on the stack for a short atom.
"Read an atom: by its number, or its text (rdf_db.c)."
function load_atom(ld::PL_local_data, in_::IOSTREAM, ctx::ld_context)::word
    c = Sgetc(in_)
    if c == Int('X')
        idx = Int(load_int(in_))
        return fetch_atom(ctx, idx)
    elseif c == Int('A')
        len = Int(load_int(in_))

        buf = Vector{UInt8}(undef, len)
        Sfread(buf, 1, len, in_)
        a = _atom_word!(ld, PL_new_atom_nchars(ld, len, buf))
        PL_register_atom(ld.atoms, a)

        add_atom(a, ctx)
        return a
    elseif c == Int('W')
        len = Int(load_int(in_))
        enc = in_.encoding
        w = Vector{UInt32}(undef, len)

        in_.encoding = ENC_UTF8
        for i in 1:len
            w[i] = Sgetcode(in_) % UInt32
        end
        in_.encoding = enc

        t = PL_new_atom_wchars(ld, len, w)
        t === nothing && return word(0)
        a = _atom_word!(ld, t)
        PL_register_atom(ld.atoms, a)

        add_atom(a, ctx)
        return a
    end
    throw(AssertionError("load_atom"))            # assert(0)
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
"Read a predicate (rdf_db.c)."
function load_predicate(
    ld::PL_local_data, db::rdf_db, in_::IOSTREAM, ctx::ld_context
)::Union{Nothing, predicate}
    c = Sgetc(in_)
    if c == Int('X')
        idx = Int(load_int(in_))
        return fetch_predicate(ctx, idx)
    elseif c == Int('P')
        a = load_atom(ld, in_, ctx)
        if a != 0
            p = lookup_predicate(ld, db, a)
            add_predicate(p, ctx) && return p
        end
        return nothing                            # no memory
    end
    throw(AssertionError("load_predicate"))       # assert(0)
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

# PORT: rdf_db.c load_literal
# DIVERGES: the engine is an argument; C's `goto value` after a qualifier is the loop. A number that names no literal
# throws, where C reads through NULL.
"Read the literal that starts with `c` (rdf_db.c)."
function load_literal(
    ld::PL_local_data, db::rdf_db, in_::IOSTREAM, ctx::ld_context, c::Int
)::literal
    if c == Int('X') && ctx.version >= 3
        idx = Int(load_int(in_))
        lit = fetch_literal(ctx, idx)::literal
        lock(db.lock_literal)
        try
            lit.references += UInt32(1)
            @assert lit.references != 0
        finally
            unlock(db.lock_literal)
        end
        return lit
    end

    lit = new_literal(db)
    while true
        if c == Int('L')
            lit.objtype = OBJ_STRING
            lit.string = load_atom(ld, in_, ctx)
        elseif c == Int('I')
            lit.objtype = OBJ_INTEGER
            lit.integer = load_int(in_)
        elseif c == Int('F')
            lit.objtype = OBJ_DOUBLE
            f = load_double(in_)
            lit.real = f === nothing ? 0.0 : f
        elseif c == Int('T')
            lit.objtype = OBJ_TERM
            len = Int(load_int(in_))
            lit.record = Vector{UInt8}(undef, len)
            lit.term_loaded = true                # see free_literal()

            for i in 1:len
                lit.record[i] = Sgetc(in_) % UInt8
            end
        elseif c == Int('l')
            lit.qualifier = Q_LANG
            lit.type_or_lang = ATOM_ID(load_atom(ld, in_, ctx))
            c = Sgetc(in_)
            continue
        elseif c == Int('t')
            lit.qualifier = Q_TYPE
            lit.type_or_lang = ATOM_ID(load_atom(ld, in_, ctx))
            c = Sgetc(in_)
            continue
        else
            throw(AssertionError("load_literal"))   # assert(0)
        end
        break
    end

    if ctx.version >= 3
        lock_atoms_literal(ld, lit)
        lit = share_literal(ld, db, lit)

        add_literal(lit, ctx)
    end

    return lit
end

# PORT: rdf_db.c load_triple
# DIVERGES: the engine is an argument; the unions are the fields predicate_r/predicate_u and
# object_literal/object_resource.
"Read one triple (rdf_db.c)."
function load_triple(
    ld::PL_local_data, db::rdf_db, in_::IOSTREAM, ctx::ld_context
)::triple
    t = new_triple(db)

    t.subject_id = ATOM_ID(load_atom(ld, in_, ctx))
    if ctx.version < 3
        t.resolve_pred = true
        t.predicate_u = load_atom(ld, in_, ctx)
    else
        t.predicate_r = load_predicate(ld, db, in_, ctx)
    end
    c = Sgetc(in_)
    if c == Int('R')
        t.object_resource = load_atom(ld, in_, ctx)
    else
        t.object_is_literal = true
        t.object_literal = load_literal(ld, db, in_, ctx, c)
    end
    t.graph_id = ATOM_ID(load_atom(ld, in_, ctx))
    t.line = load_int(in_) % UInt32
    ctx.graph === nothing && add_atomset(ctx.graph_table, ID_ATOM(t.graph_id))

    return t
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
            t.loaded = true
            buffer_triple(ctx.triples, t)
        elseif c == Int('S')                      # file holding exactly one graph: name of the graph
            ctx.graph_name = load_atom(ld, in_, ctx)
        elseif c == Int('M')                      # MD5 of the graph
            for i in 1:16
                ctx.digest[i] = Sgetc(in_) % UInt8
            end
            ctx.has_digest = true
        elseif c == Int('F')                      # file of the graph
            ctx.graph_source = load_atom(ld, in_, ctx)
        elseif c == Int('t')                      # end of one-graph handling
            f = load_double(in_)
            ctx.modified = f === nothing ? 0.0 : f
        elseif c == Int('E')                      # end of file
            return true
        end
    end

    return PL_warning(ld.GD::PL_global_data{T}, ld, "Illegal RDF triple file")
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
