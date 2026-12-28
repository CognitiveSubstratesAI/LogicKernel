# ORIGINAL: S13JOINCK's mutant list — the package calls that no longer matched the signatures they call; no swipl-devel
# counterpart. Each row restores one call as it stood before d591ea3f9, ee621b1ed and bda81e617.
# NOTHING here has run on the kernel: each KILL names the testset expected to kill it.
JSON = "test/library/test_json_native_swipl.jl"
TIME = "test/library/test_s13ctime_swipl.jl"
MUTL = "test/library/test_s13mutl_wb.jl"
ODBC = "test/library/test_s13odbct_wb.jl"
RDF = "test/library/test_s13rdf31_wb.jl"
RDF32 = "test/library/test_s13rdf32_swipl.jl"
SSLT = "test/library/test_s13sslt_wb.jl"
JANUS = "test/library/test_s13janus11_wb.jl"
PCRE = "test/library/test_pcre_save_load.jl"
PCREB = "test/library/test_pcre_blob.jl"
PK = "test/library/test_s13rows12_pk_wb.jl"
TARGETS = [JSON, TIME, MUTL, ODBC, RDF, RDF32, SSLT, JANUS, PCRE, PCREB, PK]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


DB = "packages/semweb/rdf_db.jl"
SSL = "packages/ssl/ssl4pl.jl"

MUTANTS = [
    m("S13JOINCK-J1 the error of a stream has no location (KILL 'PL_syntax_error with a stream')", "src/pl-string.jl",
      "    if in !== nothing\n        stream = PL_new_term_ref(ld)\n        stream != 0 && PL_unify_stream_or_alias(",
      "    if in === nothing\n        stream = PL_new_term_ref(ld)\n        stream != 0 && PL_unify_stream_or_alias(", [JSON]),
    m("S13JOINCK-J2 an alarm's goal is erased without the database (KILL rows k08, k13)", "packages/clib/time.jl",
      "        PL_erase(ld, goal)\n", "        PL_erase(goal)\n", [TIME]),
    m("S13JOINCK-J3 onclose is erased without the database (KILL 'stream_range')", "packages/http/stream_range.jl",
      "        PL_erase(ld, onclose)\n        ctx.", "        PL_erase(onclose)\n        ctx.", [MUTL]),
    m("S13JOINCK-J4 append_ev gives the functor as a word (KILL 'libedit: a history event')",
      "packages/libedit/libedit4pl.jl", "PL_unify_functor(ld, head, mk_sym(T, :-), 2)",
      "PL_unify_functor(ld, head, lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T, :-)), 2))", [MUTL]),
    m("S13JOINCK-J5 a null record is erased without the database (KILL 'odbc null(Term)')", "packages/odbc/odbc.jl",
      "PL_erase(ld, nd.record::record{T})", "PL_erase(nd.record::record{T})", [ODBC]),
    m("S13JOINCK-J6 invalidate_is_leaf without the database (KILL row t50, 'rdf_db: sub property changes', row m2)", DB,
      "    invalidate_is_leaf(db, super, q, true)\n", "    invalidate_is_leaf(super, q, true)\n", [RDF, RDF32, MUTL]),
    m("S13JOINCK-J7 a live matrix ends at a write generation asked without the database (KILL rows m2-m4)", DB,
      "            rm.lifespan.died = queryWriteGen(db, q)\n", "            rm.lifespan.died = queryWriteGen(q)\n", [RDF, RDF32, MUTL]),
    m("S13JOINCK-J14 a live leaf record ends at a write generation asked without the database (KILL row m1)", DB,
      "                il.lifespan.died = queryWriteGen(db, q)\n", "                il.lifespan.died = queryWriteGen(q)\n",
      [RDF, RDF32, MUTL]),
    m("S13JOINCK-J15 the matrix outlives a new sub property of its cloud (KILL row m2)", DB,
      "    invalidateReachability(db, cloud, q)\n\n    return cloud\n", "    return cloud\n", [RDF, RDF32, MUTL]),
    m("S13JOINCK-J16 the leaf record outlives the first sub property", DB,
      "    invalidate_is_leaf(db, super, q, true)\n\n", "", [PK]),
    m("S13JOINCK-J8 the hash of a pattern is made without the local data (KILL row t62)", "packages/semweb/rdf_db_query.jl",
      "create_triple_hashes(ld, db, 1, [icol])", "create_triple_hashes(db, 1, [icol])", [RDF, RDF32]),
    m("S13JOINCK-J9 ssl_free erases the SNI callback without the database (KILL 'the callbacks of a context')", SSL,
      "PL_erase(config.gd, config.cb_sni.goal)", "PL_erase(config.cb_sni.goal)", [SSLT]),
    m("S13JOINCK-J10 a second callback erases the first without the database (KILL 'the callbacks of a context')",
      "packages/ssl/ssl4pl_config.jl", "goal === nothing || PL_erase(ld, goal)", "goal === nothing || PL_erase(goal)", [SSLT]),
    m("S13JOINCK-J11 a callback is copied without the database (KILL 'the callbacks of a context')",
      "packages/ssl/ssl4pl_preds.jl", "PL_duplicate_record(gd, goal)", "PL_duplicate_record(goal)", [SSLT]),
    m("S13JOINCK-J12 a Python record is erased without the database (KILL the py_free_record rows)",
      "packages/swipy/janus_init.jl", "entry === nothing || PL_erase(ld, entry)", "entry === nothing || PL_erase(entry)", [JANUS]),
    m("S13JOINCK-J13 load_pcre gives the local data as the blob's data", "packages/pcre/pcre4pl.jl",
      "lookupBlob(ld.atoms, bytes, length(bytes), pcre2_blob, nothing, ld)",
      "lookupBlob(ld.atoms, bytes, length(bytes), pcre2_blob, ld)", [PK]),
]
