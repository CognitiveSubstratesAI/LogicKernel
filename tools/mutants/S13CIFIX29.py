# S13CIFIX29's mutant list: the symbol of a blob read from a saved program; the query rdf_predicate_property leaves open.
QLF = [
    "test/core_lang/test_blobqlf_s13dg.jl",
    "test/library/test_s13plt_pcre.jl",
    "test/core_lang/test_qlfb.jl",
    "test/core_lang/test_qlfb_save.jl",
    "test/core_lang/test_qlfb_save2.jl",
    "test/core_lang/test_qlfb9_load.jl",
    "test/core_lang/test_blobhooks_leftrows17.jl",
]
RDF = ["test/library/test_s13rdf31_wb.jl"]
TARGETS = QLF + RDF

MUTANTS = [
    dict(id="S13CIFIX29-1 a load hook's atom gets no symbol (KILL a blob of another type gets its symbol too; the text atom's testset; the wide-atom testset)",
         file="src/pl-qlf.jl", targets=QLF,
         old="        a == 0 && return a\n        _fli_blob_symbol!(ld, a)\n",
         new="        a == 0 && return a\n"),
    dict(id="S13CIFIX29-2 getAtom's blob gets no symbol (KILL a blob of another type gets its symbol too)",
         file="src/pl-qlf.jl", targets=QLF,
         old="        type == text_atom || _fli_blob_symbol!(ld, a)\n",
         new=""),
    dict(id="S13CIFIX29-3 the query is closed after the last property (KILL t68, t71: the reset after the row)",
         file="packages/semweb/rdf_db_admin.jl", targets=RDF,
         old="            free_foreign_state!(db.predprops, k)\n            return FTRUE\n",
         new="            close_query(ld, db, q)\n            free_foreign_state!(db.predprops, k)\n            return FTRUE\n"),
]
