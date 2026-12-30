# ORIGINAL: the mutant list of S13S1104E (the fixes of swipl-devel 11.0.4: the packages without xpce) - no swipl-devel counterpart.
# NOTHING was run when this list was written.
#   tools/mutate.sh run tools/mutants/S13S1104E.py
PW = "test/library/test_s13plat_process.jl"
UU = "test/library/test_s13cuuid_swipl.jl"
RD = "test/library/test_s13redis_swipl.jl"
RW = "test/library/test_s13rdf34_wb.jl"
RM = "test/library/test_s13rdfmon_wb.jl"
RP = "test/library/test_s13plt_semweb.jl"
JA = "test/library/test_s13plt_janus.jl"
SW = "test/library/test_s13ssl11_wb.jl"
SP = "test/library/test_s13plt_ssl.jl"
SG = "test/library/test_s13plt_sgml.jl"
PK = "test/library/test_s13s1104e_swipl.jl"
TARGETS = [PW, UU, RD, RW, RM, RP, JA, SW, SP, SG, PK]


def m(id, file, old, new, targets):
    return dict(id="S13S1104E-" + id, file=file, old=old, new=new, targets=targets)


W = "packages/clib/process-win.jl"
S = "packages/semweb/rdf_db_search.jl"
R = "packages/redis/redis4pl.jl"
C = "packages/ssl/ssl4pl_config.jl"
P = "packages/ssl/ssl4pl_preds.jl"
MUTANTS = [
    m("1 win_create_process: a refusal is final (4501cd6)", W,
      "            flags &= ~CREATE_BREAKAWAY_FROM_JOB\n            continue\n", "            return nothing\n", [PW]),
    m("2 win_create_process: any error starts it again (4501cd6)", W,
      " &&\n            w.last_error() == PROC_ERROR_ACCESS_DENIED\n", "\n", [PW]),
    m("3 win_create_process: the other flags go too (4501cd6)", W,
      "            flags &= ~CREATE_BREAKAWAY_FROM_JOB\n", "            flags = UInt32(0)\n", [PW]),
    m("4 ossp_uuid: only an atom is a name (fc16309)", "packages/clib/uuid.jl",
      "        flags = UInt32(CVT_ATOM | CVT_STRING | CVT_LIST | REP_UTF8 | CVT_EXCEPTION)\n",
      "        flags = UInt32(CVT_ATOM | REP_UTF8 | CVT_EXCEPTION)\n", [UU]),
    m("5 ossp_uuid: the name is ISO Latin-1 (fc16309)", "packages/clib/uuid.jl",
      "CVT_LIST | REP_UTF8 | CVT_EXCEPTION)\n", "CVT_LIST | CVT_EXCEPTION)\n", [UU]),
    m("6 do_broadcast: the query is cut before the exception is copied (7b58a73)", S,
      """                rc =
                    PL_put_atom(ld, av + 0, mk_sym(T, :error)) &&
                    PL_put_term(ld, av + 1, ex)
                PL_cut_query(ld, qid)
""",
      """                PL_cut_query(ld, qid)
                rc =
                    PL_put_atom(ld, av + 0, mk_sym(T, :error)) &&
                    PL_put_term(ld, av + 1, ex)
""", [RP, RM]),
    m("7 rdf_broadcast: no change returns with the frame open (7b58a73)", S,
      "                @goto out                               # no change\n", "                return true                             # no change\n", [RW]),
    m("8 rdf_broadcast: no change is sent to the monitors (7b58a73)", S,
      "                @goto out                               # no change\n",
      "                action = _nt_functor(ld, :graph, 1)\n                ok = unify_graph(ld, a, new)\n", [RW]),
    m("9 redis protocol_error: a failed stream gives a syntax error (7d9f58d)", R,
      "    Sferror(in) != 0 && return false\n", "", [RD]),
    m("10 redis_read_msg: the error of the stream is dropped (7d9f58d)", R,
      """            PL_unify_nil(ld, tail)

        if rc || Sferror(s) != 0                        # SYNC 11.0.4: 7d9f58d
""", """            PL_unify_nil(ld, tail)

        if rc
""", [RD]),
    m("11 redis_resync: the error of the stream is dropped (7d9f58d)", R,
      """                break
            end
        end

        if rc || Sferror(s) != 0                        # SYNC 11.0.4: 7d9f58d
""", """                break
            end
        end

        if rc
""", [RD]),
    m("12 py_from_prolog: each element of a tuple keeps a reference (d554b7d)", "packages/swipy/janus_from_prolog.jl",
      "                    ccall(                              # takes the reference. SYNC 11.0.4: d554b7d\n",
      "                    ccall(py.Py_IncRef, Cvoid, (PyObjectPtr,), py_arg[])\n                    ccall(\n", [JA]),
    m("13 ssl_ssl_bio: the host flags are always 0 (3d73eb0)", "packages/ssl/ssl4pl_io.jl",
      "if config.always_check_subject\n", "if false\n", [SW]),
    m("14 ssl_copy_context: always_check_subject is lost (3d73eb0)", P,
      "    new.always_check_subject = old.always_check_subject # SYNC 11.0.4: 3d73eb0\n", "", [SW]),
    m("15 ssl_copy_context: the groups are lost (ce1078c)", P,
      "    new.groups = attr_set_string(old.groups)            # SYNC 11.0.4: ce1078c\n", "", [SW, SP]),
    m("16 ssl_set_groups: a rejected list is no error (ce1078c)", C,
      "        if rc == 0\n            ccall((:ERR_clear_error, libcrypto), Cvoid, ())\n            t = PL_new_term_ref(ld)\n",
      "        if false\n            ccall((:ERR_clear_error, libcrypto), Cvoid, ())\n            t = PL_new_term_ref(ld)\n", [SP]),
    m("17 set_malleable_options: the groups are not set (ce1078c)", C,
      "    ssl_set_groups(ld, config) || return false          # SYNC 11.0.4: ce1078c\n", "", [SP]),
    m("18 trusted_proxy: every peer is a trusted proxy (418f22c)", "packages/http/http_wrapper.pl",
      "    \\+ ip_class(IP, global),\n", "    true,\n", [PK]),
    m("19 https_request: X-Forwarded-Proto is not read (4727519)", "packages/http/http_session.pl",
      "    memberchk(x_forwarded_proto(Proto), Request),\n    sub_atom_icasechk(Proto, 0, https),\n", "    fail,\n", [PK]),
    m("20 map_exception_to_http_status: the details are always shown (26d3ef2)", "packages/http/http_exception.pl",
      "    (   setting(http:server_error_details, true)\n", "    (   true\n", [PK]),
    m("21 http_connection_over_proxy: a filter and a unix socket are no error (c9bcd61)", "packages/http/http_open.pl",
      "    ->  permission_error(connect, unix_socket, Path)\n", "    ->  true\n", [PK]),
    m("22 register_client_sync: one client more than the limit (3b360fc)", "packages/pengines/pengines.pl",
      "        Count >= Limit\n", "        Count > Limit\n", [PK]),
    m("23 valid_name: the ASCII rule of names (92ee6a9)", "packages/sgml/sgml_write.pl",
      "    (   xml_name(Name, unicode)\n", "    (   xml_name(Name)\n", [PK, SG]),
]
