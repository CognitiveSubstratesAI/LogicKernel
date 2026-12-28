# ORIGINAL: S13UPROWS12's mutant list. Each id names the testset that kills it. NOTHING was run when this list was written.
SW = "test/core_lang/test_s13stackw_wb.jl"
LA = "test/core_lang/test_sync10121_localatom.jl"
GC3 = "test/core_lang/test_s13up_gc3.jl"
QQ = "test/core_text/test_quasi_quotation_swipl.jl"
TARGETS = [SW, LA, GC3, QQ]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("UPR12-A1 the words under a query's record stay (KILL: the record of an open query)", "src/pl-gcdriver.jl",
      "        _clear_header!(slots, ld.queries[i].base, SIZEOF_QUERYFRAME, ltop)\n", "        nothing\n", [SW, GC3]),
    m("UPR12-A2 the sweep of local atoms reads the words older calls left (KILL: la23)", "src/pl-atom.jl",
      "    _clear_unread_words!(ld)\n    markAtomsOnStacks(ld, a -> markLocalAtom(ld, a))",
      "    markAtomsOnStacks(ld, a -> markLocalAtom(ld, a))", [LA, GC3]),
    m("UPR12-A3 agc_handler's collection reads them (KILL: la24)", "src/pl-setup.jl",
      "        _clear_unread_words!(ld)                        # ORIGINAL: see there (src/pl-gcdriver.jl)\n", "", [LA]),
    m("UPR12-Q1 the second | of {|S||} opens and ends the text (KILL: qh18)", "src/pl-read.jl",
      "    i = start + 1                                   # SYNC: 10.1.21: the `|` before `start` opens the text\n",
      "    i = start\n", [QQ]),
]
