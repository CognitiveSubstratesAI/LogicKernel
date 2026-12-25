# UPSTREAM: swipl-devel packages/semweb/debug.c @ 273ae2b588c1
# UPSTREAM: swipl-devel packages/semweb/debug.h @ 273ae2b588c1
# UPSTREAM: swipl-devel packages/semweb/rdf_db.c @ 273ae2b588c1
# CLASS: code
# COPYRIGHT: Copyright (c)  2010-2015, VU University Amsterdam
# Also (rdf_db.c): Copyright (c)  2003-2025, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
#
# S13DIVSEM: the debug support of the RDF database. debug.h defines O_DEBUG without a condition, so the released
# library has it: the level of rdf_debug/1 and the printing of literals and triples (rdf_db.c DEBUG SUPPORT).
# `DEBUG(n, g)` (debug.h) is `rdf_debuglevel(db) >= n && g` at each place.
# NOT PORTED: aliasedFree (free() for a pointer that has aliases) and SECURE() (O_SECURE is not defined).

# PORT: debug.c rdf_debuglevel
# DIVERGES: C's static `dbg_level` is a field of the database, which is one per PL_global_data.
"The level of the debug messages, 0 for none (debug.c)."
@inline rdf_debuglevel(db::rdf_db)::Int = db.dbg_level

# ORIGINAL: the level for a function that has the engine and not the database (0 before there is one).
"The level of the debug messages of the database of `ld`."
@inline function rdf_debuglevel(ld::PL_local_data)::Int
    dbs = _query_gd(ld).rdf_dbs
    return isempty(dbs) ? 0 : (dbs[1]::rdf_db).dbg_level
end

# PORT: debug.c rdf_debug
# DIVERGES: keeps the caller's error stream, C's `Serror` of the process, for the messages of functions without an engine.
# (PL_register_foreign("rdf_debug", 1, rdf_debug, 0))
"`rdf_debug(+Level)`: set the level of the debug messages; fails if `Level` is not an integer (debug.c)."
function rdf_debug(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    level = PL_get_integer(ld, PL__t0)
    level === nothing && return FFALSE
    db = rdf_current_db(ld)
    db.dbg_serror = Serror(ld)::IOSTREAM
    db.dbg_level = level
    return FTRUE
end

# ORIGINAL: `Sdprintf` of a function that has the engine.
"Write a message to the error stream of `ld`."
function _rdf_dprintf(ld::PL_local_data, fm::String, args::SvaArg...)::Nothing
    Sdprintf(Serror(ld)::IOSTREAM, fm, args...)
    return nothing
end

# ORIGINAL: `Sdprintf` of a function that has no engine: the stream of the caller of rdf_debug/1.
"Write a message to the error stream that rdf_debug/1 kept."
function _rdf_dprintf(db::rdf_db, fm::String, args::SvaArg...)::Nothing
    s = db.dbg_serror
    s === nothing || Sdprintf(s, fm, args...)
    return nothing
end

# ORIGINAL: C's `%s` of PL_atom_chars(): the bytes of the atom's record up to a zero, also of a wide text.
"The bytes C prints for the atom `a`."
function _rdf_atom_chars(ld::PL_local_data, a::word)::Vector{UInt8}
    x = atomValue(ld.atoms, a)
    n = 0
    while n < x.length && x.name[n + 1] != 0x00
        n += 1
    end
    return x.name[1:n]
end

# ORIGINAL: C's `%p`: a Julia object has no fixed address, so its identity is shown.
"The number shown for the record `x`."
_rdf_address(x::Union{triple, literal, predicate_cloud{predicate}, agenda})::UInt64 =
    UInt64(objectid(x))

                 #=******************************
                 *          DEBUG SUPPORT       *
                 ******************************=#

# PORT: rdf_db.c PRT_SRC
const PRT_SRC = 0x1                               # print source
# PORT: rdf_db.c PRT_NL
const PRT_NL = 0x2                                # add newline
# PORT: rdf_db.c PRT_GEN
const PRT_GEN = 0x4                               # print generation info
# PORT: rdf_db.c PRT_ADR
const PRT_ADR = 0x8                               # print address

# PORT: rdf_db.c print_literal
# DIVERGES: takes the engine; a violated `assert(0)` throws.
"Print the literal `lit` (rdf_db.c)."
function print_literal(ld::PL_local_data{T}, lit::literal)::Nothing where {T}
    if lit.objtype == OBJ_STRING
        if lit.qualifier == Q_TYPE
            _rdf_dprintf(
                ld, "%s^^\"%s\"", _rdf_atom_chars(ld, lit.string),
                _rdf_atom_chars(ld, ID_ATOM(lit.type_or_lang)),
            )
        elseif lit.qualifier == Q_LANG
            _rdf_dprintf(
                ld, "%s@\"%s\"", _rdf_atom_chars(ld, lit.string),
                _rdf_atom_chars(ld, ID_ATOM(lit.type_or_lang)),
            )
        else
            text = fetch_atom_text(ld, lit.string)
            if !text.wide
                s = _rdf_atom_chars(ld, lit.string)
                if length(s) == text.length
                    _rdf_dprintf(ld, "\"%s\"", s)
                else
                    _rdf_dprintf(ld, "\"%s\" (len=%zd)", s, text.length)
                end
            else
                _rdf_dprintf(ld, "L\"")
                for i in 0:(text.length - 1)
                    c = Int(rdf_fetch(text, i))
                    if c < 0x7f
                        _rdf_dprintf(ld, "%c", c)
                    else
                        _rdf_dprintf(ld, "\\\\u%04x", c)
                    end
                end
                _rdf_dprintf(ld, "\"")
            end
        end
    elseif lit.objtype == OBJ_INTEGER
        _rdf_dprintf(ld, "%ld", lit.integer)
    elseif lit.objtype == OBJ_DOUBLE
        _rdf_dprintf(ld, "%f", lit.real)
    elseif lit.objtype == OBJ_TERM
        fid = PL_open_foreign_frame(ld)
        term = PL_new_term_ref(ld)

        PL_recorded_external(ld, lit.record, term)
        PL_write_term(
            _query_gd(ld), ld, Serror(ld)::IOSTREAM, term, 1200,
            PL_WRT_QUOTED | PL_WRT_NUMBERVARS | PL_WRT_PORTRAY
        )
        PL_discard_foreign_frame(ld, fid)
    else
        throw(ErrorException("print_literal: a literal without a type"))
    end
    return nothing
end

# PORT: rdf_db.c print_object
# DIVERGES: takes the engine.
"Print the object of `t` (rdf_db.c)."
function print_object(ld::PL_local_data, t::triple)::Nothing
    if t.object_is_literal
        print_literal(ld, t.object_literal::literal)
    elseif t.object_resource != 0
        _rdf_dprintf(ld, "%s", _rdf_atom_chars(ld, t.object_resource))
    else
        _rdf_dprintf(ld, "?o")
    end
    return nothing
end

# PORT: rdf_db.c print_src
# DIVERGES: takes the engine.
"Print the graph and the line of `t` (rdf_db.c)."
function print_src(ld::PL_local_data, t::triple)::Nothing
    if t.graph_id != 0
        g = _rdf_atom_chars(ld, ID_ATOM(t.graph_id))
        if t.line == NO_LINE
            _rdf_dprintf(ld, " [%s]", g)
        else
            _rdf_dprintf(ld, " [%s:%u]", g, Int(t.line))
        end
    else
        _rdf_dprintf(ld, " ?g")
    end
    return nothing
end

# PORT: rdf_db.c triple_status_flags
# DIVERGES: answers a new string, where C writes into `buf`.
"The flags of `t` as text: L atoms locked, D duplicate (rdf_db.c)."
function triple_status_flags(t::triple)::String
    t.atoms_locked && return t.is_duplicate ? " LD" : " L"
    return t.is_duplicate ? " D" : ""
end

# PORT: rdf_db.c print_gen
# DIVERGES: takes the engine.
"Print the lifespan of `t` (rdf_db.c)."
function print_gen(ld::PL_local_data, t::triple)::Nothing
    _rdf_dprintf(
        ld, " (%s..%s%s)", gen_name(t.lifespan.born), gen_name(t.lifespan.died),
        triple_status_flags(t),
    )
    return nothing
end

# PORT: rdf_db.c print_triple
# DIVERGES: takes the engine; `&` is followed by the identity of the record, where C prints its address.
"Print the triple `t` and what the `PRT_*` `flags` ask for (rdf_db.c)."
function print_triple(ld::PL_local_data, t::triple, flags::UInt8)::Nothing
    name = (t.predicate_r::predicate).name
    _rdf_dprintf(ld, "<%s %s ",
        t.subject_id != 0 ? _rdf_atom_chars(ld, ID_ATOM(t.subject_id)) : "?s",
        name != 0 ? _rdf_atom_chars(ld, name) : "?p")
    print_object(ld, t)
    (flags & PRT_SRC) != 0 && print_src(ld, t)
    (flags & PRT_GEN) != 0 && print_gen(ld, t)
    (flags & PRT_ADR) != 0 && _rdf_dprintf(ld, " &%p", _rdf_address(t))
    _rdf_dprintf(ld, (flags & PRT_NL) != 0 ? ">\n" : ">")
    return nothing
end

# PORT: rdf_db.c print_triple_hash
# DIVERGES: takes the engine. Nothing calls it, in C too: it is for a debugger.
"Print the buckets of the hash of index `index`, about `sample` of them if that is positive (rdf_db.c)."
function print_triple_hash(
    ld::PL_local_data, db::rdf_db, index::Int, sample::Int
)::Nothing
    hash = db.hash[index + 1]
    bucket_count = @atomic hash.bucket_count
    step = sample > 0 ? (bucket_count + sample) ÷ sample : 1     # step >= 1

    for i in 0:step:(bucket_count - 1)
        tb = triple_hash_bucket(hash, i)
        different, count = count_different(ld, db, tb, col_index[index + 1])

        if count != 0
            _rdf_dprintf(ld, "%d: c=%zd; d=%d", i, count, different)
            t = fetch_triple(db.triple_array, @atomic tb.head)
            while t !== nothing
                _rdf_dprintf(ld, "\n\t")
                print_triple(ld, t, 0x00)
                t = triple_follow_hash(db.triple_array, t, index)
            end
        end
    end
    return nothing
end

# PORT: rdf_db.c print_reachability_cloud
# DIVERGES: takes the engine.
"Print the members of the cloud of `p` and its reachability matrices, the dead ones too if `all` (rdf_db.c)."
function print_reachability_cloud(
    ld::PL_local_data, db::rdf_db, p::predicate, all::Bool
)::Nothing
    cloud = p.cloud::predicate_cloud{predicate}

    _rdf_dprintf(
        ld, "Cloud has %zd members, hash = 0x%x\n", cloud.size, Int(cloud.hash))
    check_predicate_cloud(ld, cloud)

    q = open_query(ld, db)
    if q === nothing
        _rdf_dprintf(ld, "No more open queries\n")
        return nothing
    end

    rm = cloud.reachable
    while rm !== nothing
        alive = alive_lifespan(db, q, rm.lifespan)
        if all || alive
            m = rm.matrix
            _rdf_dprintf(ld, "\nReachability matrix: %s..%s (%s)\n  ",
                gen_name(rm.lifespan.born), gen_name(rm.lifespan.died),
                alive ? "alive" : "dead")

            for x in 0:(m.width - 1)
                _rdf_dprintf(ld, "%d", x % 10)
            end
            _rdf_dprintf(ld, "\n  ")
            for y in 0:(m.heigth - 1)
                yp = cloud.members[y + 1]

                for x in 0:(m.width - 1)
                    _rdf_dprintf(ld, testbit(m, x, y) ? "X" : ".")
                end

                h = predicate_hash(yp)
                if h == cloud.hash
                    _rdf_dprintf(ld, " %2d %s\n  ", y, pname(ld, yp))
                else
                    _rdf_dprintf(ld, " %2d %s (hash=0x%zx)\n  ", y, pname(ld, yp), Int(h))
                end
                @assert yp.label == y
            end
        end
        rm = rm.older
    end
    close_query(ld, db, q)
    return nothing
end

# PORT: rdf_db.c rdf_print_predicate_cloud
# DIVERGES: a term that names no predicate raises its type error; C takes the error for a found predicate and reads
# a pointer it did not set (test/library/test_s13divsem_debug_swipl.jl).
# (PL_register_foreign("rdf_print_predicate_cloud", 2, rdf_print_predicate_cloud, 0))
"`rdf_print_predicate_cloud(+Predicate, +All)`: print the cloud of `Predicate` (rdf_db.c)."
function rdf_print_predicate_cloud(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    db = rdf_current_db(ld)
    rc, p = get_existing_predicate(ld, db, PL__t0)
    (rc != 1 || p === nothing) && return FFALSE   # error or no predicate
    print_all = PL_get_bool_ex(ld, PL__t0 + 1)
    print_all === nothing && return FFALSE

    print_reachability_cloud(ld, db, p, print_all)

    return FTRUE
end

# PORT: rdf_db.c rdf_checks_literal_references
# (PL_register_foreign("rdf_checks_literal_references", 1, rdf_checks_literal_references, 0))
"`rdf_checks_literal_references(+Literal)`: true if as many triples hold the literal as it counts (rdf_db.c)."
function rdf_checks_literal_references(
    ld::PL_local_data{T}, PL__t0::term_t, PL__ac::Int, PL__ctx::control_t{T}
)::foreign_t where {T}
    p = triple()
    count = 0
    refs = -1
    var = PL_new_term_ref(ld)
    db = rdf_current_db(ld)

    get_partial_triple(ld, db, var, var, PL__t0, term_t(0), p) == 1 || return FFALSE
    @assert p.object_is_literal

    tw = triple_walker(0, 0, 0, nothing, nothing, nothing)
    init_triple_walker(ld, tw, db, p, BY_O)
    while true
        t = next_triple(tw)
        t === nothing && break
        if match_object(ld, t, p, MATCH_QUAL)
            count == 0 && (refs = Int((t.object_literal::literal).references))
            count += 1
        end
    end
    destroy_triple_walker(db, tw)

    if count != refs
        if refs == -1
            _rdf_dprintf(ld, "Not found in triples\n")
        else
            _rdf_dprintf(ld, "Refs: %ld; counted: %ld; lit=", refs, count)
            print_literal(ld, p.object_literal::literal)
            _rdf_dprintf(ld, "\n")
        end

        return FFALSE
    end

    return FTRUE
end
