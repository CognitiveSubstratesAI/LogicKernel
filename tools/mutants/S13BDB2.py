# ORIGINAL: the mutant list S13BDB2 left open: blobs, data types, transactions, cursors and environments of
# packages/bdb/bdb4pl.jl; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the row of test_s13bdb_swipl.pl expected to kill it.
S = "test/library/test_s13bdb_swipl.jl"
P = "test/library/test_s13plt_bdb.jl"
TARGETS = [S, P]
F = "packages/bdb/bdb4pl.jl"


def m(n, what, old, new):
    return dict(id="BDB2-%d %s" % (n, what), file=F, old=old, new=new, targets=TARGETS)


MUTANTS = [
    m(1, "environments are ordered from the last (KILL w14)",
      "function compare_dbenvs(ld::PL_local_data{T}, a::word, b::word)::Int where {T}\n    return cmp(_bdb_hook_number(ld, a), _bdb_hook_number(ld, b))\n",
      "function compare_dbenvs(ld::PL_local_data{T}, a::word, b::word)::Int where {T}\n    return cmp(_bdb_hook_number(ld, b), _bdb_hook_number(ld, a))\n"),
    m(2, "databases are ordered from the last (KILL w04)",
      "function compare_dbs(ld::PL_local_data{T}, a::word, b::word)::Int where {T}\n    return cmp(_bdb_hook_number(ld, a), _bdb_hook_number(ld, b))\n",
      "function compare_dbs(ld::PL_local_data{T}, a::word, b::word)::Int where {T}\n    return cmp(_bdb_hook_number(ld, b), _bdb_hook_number(ld, a))\n"),
    m(3, "an environment is written as a database (KILL w14)", '"<bdb_env>(%p)"', '"<bdb>(%p)"'),
    m(4, "a database is written with no tag (KILL w05)", '"<bdb>(%p)"', '"(%p)"'),
    m(5, "the default environment has no name (KILL t57)",
      "    a !== nothing && _sym_is(a, :default) && return st.default_env\n", ""),
    m(6, "an atom is stored as Latin-1 (KILL w15)",
      "        CVT_ATOM | CVT_EXCEPTION | REP_UTF8\n", "        CVT_ATOM | CVT_EXCEPTION | REP_ISO_LATIN_1\n"),
    m(7, "a C string is stored without its NUL (KILL t18)",
      "    type == D_CSTRING && push!(buf, 0x00) ", "    type == D_CSTRING && push!(buf, 0x21) "),
    m(8, "a C long is stored in four bytes (KILL t19)",
      "        return _bdb_dbt(collect(reinterpret(UInt8, Int64[v])))\n", "        return _bdb_dbt(collect(reinterpret(UInt8, Int32[v])))\n"),
    m(9, "a blob comes back as an atom (KILL t22)",
      "Int(PL_STRING) | Int(REP_ISO_LATIN_1)", "Int(PL_ATOM) | Int(REP_ISO_LATIN_1)"),
    m(10, "every type of database is a B-tree (KILL t30)",
      '                PL_domain_error(ld, "db_type", a0)\n                return nothing\n', "                type = DB_BTREE\n"),
    m(11, "the environment option is not read (KILL w01, t44)", "            db_env = e\n", ""),
    m(12, "an unknown data type is a term (KILL t29)",
      '    PL_domain_error(ld, "type", t)\n    return nothing\n', "    return D_TERM\n"),
    m(13, "any mode is update (KILL t27)",
      '        PL_domain_error(ld, "io_mode", mode)\n        return FFALSE\n', "        flags = DB_CREATE\n"),
    m(14, "a file opened for reading is created (KILL t26)", "        flags = DB_RDONLY\n", "        flags = DB_CREATE\n"),
    m(15, "a closed database stays open for bdb_is_open/1 (KILL w06, t38)",
      "p !== nothing && p.db != C_NULL && p.symbol != 0 ? FTRUE : FFALSE", "p !== nothing ? FTRUE : FFALSE"),
    m(16, "bdb_is_open/1 fails on another term (KILL w07)", '    PL_type_error(ld, "db", t)\n    return FFALSE\n', "    return FFALSE\n"),
    m(17, "a database is closed twice (KILL w17)",
      "    if db.db == C_NULL || db.symbol == 0\n        PL_existence_error(ld, \"db\", handle)\n        return FFALSE\n    end\n",
      "    (db.db == C_NULL || db.symbol == 0) && return FTRUE\n"),
    m(18, "a transaction starts in any environment (KILL w02)",
      '    unify_dbenv(ld, ex, env) && PL_permission_error(ld, "start", "transaction", ex)\n    return false\n', "    return false\n"),
    m(19, "the inner transaction is not the current one (KILL w01)",
      "    return isempty(stack) ? C_NULL : last(stack).tid\n", "    return isempty(stack) ? C_NULL : first(stack).tid\n"),
    m(20, "a failed goal is committed (KILL t45, w01)",
      "    if rval != 0\n        return commit_transaction(ld) ? FTRUE : FFALSE\n", "    if true\n        return commit_transaction(ld) ? FTRUE : FFALSE\n"),
    m(21, "a transaction that succeeds fails (KILL t44)",
      "        return commit_transaction(ld) ? FTRUE : FFALSE\n", "        commit_transaction(ld)\n        return FFALSE\n"),
    m(22, "bdb_del/2 deletes nothing (KILL w08, w09)",
      "    rval = db_status(ld, _bdb_del(db, current_transaction(ld), k), handle)\n", "    rval = true\n"),
    m(23, "keys of one length are equal (KILL w10)",
      "    return a.raw[].size == b.raw[].size && _bdb_bytes(a) == _bdb_bytes(b)\n", "    return a.raw[].size == b.raw[].size\n"),
    m(24, "a missing key has the empty list (KILL w13)",
      "        elseif rval == DB_NOTFOUND\n            free_dbt(k, db.key_type)\n            return FFALSE\n",
      "        elseif rval == DB_NOTFOUND\n            free_dbt(k, db.key_type)\n            return PL_unify_nil(ld, value) ? FTRUE : FFALSE\n"),
    m(25, "an enumeration keeps the key of a pair that does not unify (KILL w16)",
      "        PL_rewind_foreign_frame(ld, fid)\n    end\n    return _bdb_out(ld, handle, c, fid, rval, true)\nend\n\n# PORT: bdb4pl.c pl_bdb_enum\n",
      "    end\n    return _bdb_out(ld, handle, c, fid, rval, true)\nend\n\n# PORT: bdb4pl.c pl_bdb_enum\n"),
    m(26, "a deletion by cursor deletes nothing (KILL t13, t14)", "    del || return Cint(0)\n", "    return Cint(0)\n"),
    m(27, "a get goes on into the next key (KILL w10)",
      "        (rval == 0 && equal_dbt(c.key, c.k2)) || break\n", "        rval == 0 || break\n"),
    m(28, "a unique key is not deleted (KILL t07)",
      "            rc && del && (rc = db_status(ld, _bdb_del(db, txn, k), handle))\n", ""),
    m(29, "a flag given false is set (KILL w02)", "                return v ? (flag | flags) : UInt32(0)\n", "                return flag | flags\n"),
    m(30, "a flag that is no Boolean is false (KILL the bdb_lookup_flag testset)", "                v === nothing && return BDB_F_ERROR\n", "                v === nothing && return UInt32(0)\n"),
]
