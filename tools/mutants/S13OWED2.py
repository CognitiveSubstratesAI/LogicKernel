# STEP S13OWED2: the owed rows of TB5, TRIE1, SYNC10121P/M, FRAMEWATCH and the cut rows of S13TRIEAG, TH1AA, THR-T10/T15, again,
# each with only the file that holds its new test, so ONE run shows them all. The old row's name is in each id.
# The behaviour each test states is swipl 11.1.0's (af9e2e7e); our source was read against the C and is not changed by this step.
TW = "test/core_lang/test_trie_swipl.jl"
TRIE = "src/pl-trie.jl"
RDF28 = "test/library/test_s13rdf28_wb.jl"
RDFLOAD = "packages/semweb/rdf_db_load.jl"
SSL12 = "test/library/test_s13ssl12_wb.jl"
SGT = "test/library/test_s13sgml_swipl.jl"
SSL4 = "test/library/test_s13ssl4_swipl.jl"
AGC = "test/library/test_s13agcpkg_wb.jl"
CRYPTO = "packages/ssl/crypto4pl.jl"
MEMF = "test/library/test_s13cmemf_swipl.jl"
DH = "test/library/test_s13divhttp_swipl.jl"
FW = "test/core_lang/test_framewatch_swipl.jl"
EAGB = "test/core_lang/test_s13trieagb_wb.jl"
EAG = "test/core_lang/test_s13trieag_wb.jl"
M15 = "test/core_lang/test_s13mut15.jl"


def m(n, old_id, file, old, new, targets, eq=None):
    d = dict(id=f"S13OWED2-{n} {old_id}", file=file, old=old, new=new, targets=targets)
    if eq:
        d["equivalent"] = eq
    return d


MUTANTS = [
    m(1, "TB5-G3 release_trie_value destroys a trie that has a symbol", TRIE,
      "        PL_unregister_atom(gd.atoms, symbol, ld)             # PL_unregister_atom(symbol)\n",
      "        PL_unregister_atom(gd.atoms, symbol, ld)             # PL_unregister_atom(symbol)\n        trie_destroy(gd, t, ld)\n",
      [TW]),
    m(2, "TB5-G4 release_trie_value never destroys a trie without a symbol", TRIE,
      "    else\n        trie_destroy(gd, t, ld)\n    end", "    else\n        nothing\n    end", [TW]),
    m(3, "TR1-B1 trie_symbol makes a new blob each time", TRIE,
      "    tr.symbol != 0 && return tr.symbol\n", "    nothing\n", [TW]),
    m(4, "SYNCT-R12 a broken line number is accepted", RDFLOAD,
      "    Sferror(in_) != 0 && return false\n    ctx.graph === nothing", "    ctx.graph === nothing", [RDF28]),
    m(5, "SYNCT-R13 the end mark hides an error", RDFLOAD,
      "            return Sferror(in_) == 0\n", "            return true\n", [RDF28]),
    m(6, "SYNCT-T7 a server without host refuses its peer", "packages/ssl/ssl4pl.jl",
      "preverify_ok != 0 && config.role == PL_SSL_CLIENT && config.host", "preverify_ok != 0 && config.host", [SSL12]),
    m(7, "SYNCT-T14 the exception of the ALPN hook is not printed", "packages/ssl/ssl4pl_config.jl",
      "    print_hook_exception(ld)                                # cannot pass to Prolog\n", "", [SSL12]),
    m(8, "SYNCT-T25 a failed unification keeps the wire locked", "packages/ssl/ssl4pl_preds.jl",
      "            PL_release_stream(ld, sorg_in)                  # error: release the wire streams before closing\n",
      "", [SSL12]),
    m(9, "SYNCS-G4 a recursive parse starts inside a begin call-back", "packages/sgml/sgml2pl.jl",
      "    pd.in_begin -= 1\n", "    pd.in_begin -= 0\n", [SGT]),
    m(10, "SYNCS-G22 an ignored section deletes characters of the text", "packages/sgml/parser.jl",
      "            p.mark_state != MS_IGNORE &&\n", "            true &&\n", [SGT]),
    m(11, "SYNCS-C5 a failed open drops one reference too many", CRYPTO,
      "    PL_register_atom(ld.atoms, context.atom)                # unregisters", "    # unregisters", [AGC]),
    m(12, "SYNCS-C11 the cost limit is one less", CRYPTO,
      "(settingbytes[6] - 0x30) > BCRYPT_MAX_COST", "(settingbytes[6] - 0x30) >= BCRYPT_MAX_COST", [SSL4]),
    m(13, "SYNCS-C15 the key length of a cipher is fixed", CRYPTO,
      "if !EVP_CIPHER_has_flag(cipher, EVP_CIPH_VARIABLE_LENGTH) ||\n            keylen",
      "if true ||\n            keylen", [SSL4]),
    m(14, "SYNCU-M5 the characters of a one-byte line are not counted", "packages/clib/memfile.jl",
      "            chcount += e - start\n", "            chcount += e - s\n", [MEMF]),
    m(15, "SYNCR-W8 the timeout of the websocket stream is not used", "packages/http/websocket.jl",
      "    ws.timeout >= 0 && (ctx.stream.timeout = ws.timeout)\n", "", [DH],
      eq="pl-stream.c:520-539 Sset_timeout sets the timeout of the whole chain, upstream and downstream, and Sset_filter copies the parent's (:3344): the parent has the timeout already in every state a program can make"),
    m(16, "FW-H4 tcall_watched: the HIDE_CHILDS line is dropped", 'src/pl-wam.jl',
      '        ld.frames[FR].flags |= FR_HIDE_CHILDS       #   setLocal(FR, FR_HIDE_CHILDS);\n    end\n    @goto depart_or_retry_continue\n\n    # PORT: pl-vmi.c I_DET',
      '        nothing                                     #   setLocal(FR, FR_HIDE_CHILDS);\n    end\n    @goto depart_or_retry_continue\n\n    # PORT: pl-vmi.c I_DET', [FW],
      eq="no program can read FR_HIDE_CHILDS: isDebugFrame (pl-trace.c:285) asks it only for a frame that is not the level after its parent's, and then only together with is_meta_call, which wants the level after its parent's (:204); a white-box row like FW-T4's is owed"),
    m(17, 'S13TRIEAG-25 clear_node: release_node without ld', 'src/pl-trie.jl',
      '            end\n        else\n            release_node(gd, tr, nid, ld)\n',
      '            end\n        else\n            release_node(gd, tr, nid)\n', [EAGB, EAG]),
    m(18, 'S13TRIEAG-41 trie_delete: release_node without ld', 'src/pl-trie.jl',
      '            prune_node(gd, tr, nid, ld)\n        else\n            release_node(gd, tr, nid, ld)\n',
      '            prune_node(gd, tr, nid, ld)\n        else\n            release_node(gd, tr, nid)\n', [EAGB, EAG]),
    m(19, 'TH1AA-M2 = TL-M9 P_THREAD_LOCAL is not set', 'src/pl-proc.jl',
      '        set(def, P_DYNAMIC | P_TRANSACT | P_VOLATILE | P_THREAD_LOCAL)\n',
      '        set(def, P_DYNAMIC | P_TRANSACT | P_VOLATILE)\n', [M15]),
    m(20, 'TL-M13 getLocalProcDefinition ignores P_THREAD_LOCAL', 'src/pl-wam.jl',
      '    if (def.flags & P_THREAD_LOCAL) != 0\n        MEMORY_ACQUIRE()                                # sync with setThreadLocalDefinition!\n',
      '    if false\n        MEMORY_ACQUIRE()                                # sync with setThreadLocalDefinition!\n', [M15]),
    m(21, 'T10-M2 the recorded goal of a queued signal is erased at once', 'src/pl-thread.jl',
      '            sg = nothing\n            raiseSignal(tld, SIG_THREAD_SIGNAL)',
      '            raiseSignal(tld, SIG_THREAD_SIGNAL)', [M15]),
]

TARGETS = list(dict.fromkeys(t for d in MUTANTS for t in d["targets"]))
