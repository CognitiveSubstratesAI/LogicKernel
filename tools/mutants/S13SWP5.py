# Mutants of S13SWP5: `_swipl` on a task without an engine, the latex2html home link and the tex_parse guard.
T_PY = ["test/library/test_s13swp5_swipy.jl"]
T_L2H = ["test/library/test_s13swp5_l2h.jl"]
T_TEX = ["test/library/test_s13tex4_swipl.jl"]
T_BLOB = ["test/library/test_s13swp5_blobw.jl"]
TARGETS = T_PY + T_L2H + T_TEX + T_BLOB

P = "packages/swipy/mod_swipl_module.jl"

_NEXT = """    ld = GET_LD(gd)
    if ld === nothing
        Py_SetPrologErrorFromChars(pym, "swipl.next_solution(): not inner query")
        return PyObjectPtr(C_NULL)
    end
"""

MUTANTS = [
    dict(id="SWP5-1 next_solution without an engine answers False", file=P, targets=T_PY,
         old=_NEXT,
         new=_NEXT.replace('Py_SetPrologErrorFromChars(pym, "swipl.next_solution(): not inner query")\n        return PyObjectPtr(C_NULL)',
                           'return ccall(pym.PyBool_FromLong, PyObjectPtr, (Clong,), 0)')),
    dict(id="SWP5-2 close_query without an engine answers None", file=P, targets=T_PY,
         old="if ld === nothing || PL_cut_query(ld, qid) == PL_S_NOT_INNER",
         new="if ld !== nothing && PL_cut_query(ld, qid) == PL_S_NOT_INNER"),
    dict(id="SWP5-3 the static extension tex is not installed", file="src/pl-load.jl", targets=T_L2H,
         old='("tex", install_tex)', new='("tex_off", install_tex)'),
    dict(id="SWP5-4 an empty environment name is indexed", file="packages/ltx2htm/tex_parse.jl", targets=T_TEX,
         old="if enl > 0 && ename[enl] ==", new="if ename[enl] =="),
]

# The `write` slot of each package blob type: without it the blob is written as `<#...>` (writeBlob), which no row's shape is.
_SLOTS = [  # hook, file, the slot's text, the text without it
    ("write_curve", "packages/ssl/crypto4pl.jl", "    write_curve, nothing, nothing, nothing\n"),
    ("write_python_object", "packages/swipy/janus.jl", "    write_python_object,\n"),
    ("ar_w_write_cb", "packages/archive/archive4pl.jl", "ar_w_compare_cb, ar_w_write_cb, ar_w_acquire_cb,\n"),
    ("write_dbenv", "packages/bdb/bdb4pl.jl", "compare_dbenvs, write_dbenv, nothing,\n"),
    ("write_db", "packages/bdb/bdb4pl.jl", "compare_dbs, write_db, nothing, nothing, nothing\n"),
    ("write_socket_symbol", "packages/clib/socket.jl", "    write_socket_symbol, acquire_socket_symbol, nothing, nothing\n"),
    ("write_alarm_symbol", "packages/clib/time.jl", "    write_alarm_symbol,\n"),
    ("ttl_write_parser", "packages/semweb/turtle.jl", "ttl_compare_parsers, ttl_write_parser,\n"),
    ("write_hash_context", "packages/ssl/crypto4pl.jl", "    write_hash_context, nothing, nothing, nothing\n"),
    ("write_cert", "packages/ssl/ssl4pl.jl", "release_cert, nothing, write_cert,\n"),
    ("write_ssl", "packages/ssl/ssl4pl.jl", "compare_ssl, write_ssl, acquire_ssl,\n"),
    ("yaml_write_emitter", "packages/yaml/yaml4pl.jl", "yaml_release_emitter, nothing, yaml_write_emitter,\n"),
    ("write_jref_handle", "packages/jpl/jpl_refs.jl", "release_jref_handle, nothing, write_jref_handle, nothing,\n"),
    ("write_tipc_symbol", "packages/tipc/tipc.jl", "compare_tipc_symbols, write_tipc_symbol,\n"),
]
for _i, (_h, _f, _old) in enumerate(_SLOTS):
    MUTANTS.append(dict(id="SWP5-%d the `write` slot %s is not installed" % (6 + _i, _h), file=_f, targets=T_BLOB,
                        old=_old, new=_old.replace(_h, "nothing")))
