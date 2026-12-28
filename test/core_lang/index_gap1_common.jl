# ORIGINAL: the shared fixtures of the INDEXGAP2 white-box rows (a library, not run on its own: only test_*.jl run); no swipl-devel counterpart.
# test/core_lang/index_gap1_common.jl — included by test_index_gap1.jl and test_index_gap1_deps.jl after `term_under_test.jl`,
# `rules_common.jl` and `const LK = LogicKernel`. Indexes are built BY HAND over the clauses of a dynamic predicate `ig/1`.

const _IG_ARGS = (0x01, 0x00, 0x00, 0x00)                 # an index on argument 1
const _IG_K = (LK.consInt(Int64(7)), LK.consInt(Int64(8)), LK.consInt(Int64(9)))
const _IG_FUNCTOR_KEY = LK.MK_FUNCTOR(UInt64(5), UInt64(1))   # a key `isFunctor` accepts (the key of a list cell with `args`)

"A fresh booted database with the dynamic predicate `ig/1` and its three clauses: `(db, definition, [c1, c2, c3])`."
function _ig_db()
    db = _RDB()
    pr = _rproc(db, _rf("ig", _rg(0)))
    LK.setDynamicDefinition!(pr.definition, true)
    return db, pr.definition, [_radd!(db, _rf("ig", _rg(i))) for i in 1:3]
end

"A new `buckets`-bucket hash index on argument 1 (a list index when `is_list`), buckets realised unless `realise` is false."
function _ig_new(is_list::Bool; buckets::Int=2, realise::Bool=true)
    ci = LK.ClauseIndex{_R}(
        UInt32(buckets), UInt32(0), UInt32(0), UInt32(0), UInt32(0), is_list, false, false,
        false, false,
        _IG_ARGS, LK._TOP_POSITION, 2.0f0, LK.gen_t(0), LK.GOOD_NEVER, nothing
    )
    realise && LK.realize_clause_index!(ci)
    return ci
end

"Append `cell` to the chain of bucket `b`; the cell."
function _ig_link!(b, cell)
    if b.head === nothing
        b.head = cell
    else
        b.tail.next = cell
    end
    b.tail = cell
    return cell
end

"A cell of a plain index: key `key`, clause `c`."
_ig_cell(key::UInt64, c) = LK.ClauseRef{_R}(nothing, key, c, nothing)

"A list cell of a list index: key `key`, a clause list of `cs` (erased clauses counted in `erased_clauses`, the others in `number_of_clauses`)."
function _ig_list_cell(key::UInt64, cs)
    cl = LK.ClauseList{_R}()
    for c in cs
        cr = _ig_cell(UInt64(0), c)
        if cl.first_clause === nothing
            cl.first_clause = cr
        else
            cl.last_clause.next = cr
        end
        cl.last_clause = cr
        if (c.flags & LK.CL_ERASED) != 0
            cl.erased_clauses += 1
        else
            cl.number_of_clauses += 1
        end
    end
    return LK.ClauseRef{_R}(nothing, key, nothing, cl)
end

"A CONSISTENT plain index over `cs`: bucket 1 holds `c1` (key 7) and `c2` (key 8), bucket 2 holds `c3` (key 9); size 3."
function _ig_plain(cs)
    ci = _ig_new(false)
    _ig_link!(ci.entries[1], _ig_cell(_IG_K[1], cs[1]))
    _ig_link!(ci.entries[1], _ig_cell(_IG_K[2], cs[2]))
    _ig_link!(ci.entries[2], _ig_cell(_IG_K[3], cs[3]))
    ci.size = 3
    return ci
end

"A CONSISTENT list index over `cs`: bucket 1 holds the list of key 7 = [c1, c2], bucket 2 the list of key 8 = [c3]; size 2."
function _ig_listidx(cs)
    ci = _ig_new(true)
    _ig_link!(ci.entries[1], _ig_list_cell(_IG_K[1], cs[1:2]))
    _ig_link!(ci.entries[2], _ig_list_cell(_IG_K[2], cs[3:3]))
    ci.size = 2
    return ci
end

"The cells of bucket chains of `ci`, in order."
function _ig_cells(ci)
    out = Any[]
    for b in ci.entries
        c = b.head
        while c !== nothing
            push!(out, c)
            c = c.next
        end
    end
    return out
end

"Give every list cell of `ci` a sub-index and a `args` (what a list index holding a compound key carries)."
function _ig_decorate!(ci)
    for cell in _ig_cells(ci)
        cell.clauses.clause_indexes = Union{Nothing, LK.ClauseIndex{_R}}[_ig_new(false)]
        @atomic cell.clauses.args = [LK.arg_info()]
    end
    return nothing
end

"Install `cis` (indexes or `nothing` for a dead slot) as the index array of `def`."
function _ig_install!(def, cis...)
    def.impl_clauses.clause_indexes = Union{Nothing, LK.ClauseIndex{_R}}[cis...]
    return nothing
end

"The texts of the messages `ld` collected after the first `n0`."
_ig_texts(ld, n0::Int) = String[String(lk_name(m[2])) for m in ld.messages[(n0 + 1):end]]

"Erase `c` as `retract` marks it: the flag (the clause stays in its lists)."
function _ig_erase!(c)
    c.flags |= LK.CL_ERASED
    return nothing
end
