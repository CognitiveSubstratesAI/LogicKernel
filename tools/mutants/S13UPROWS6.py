# ORIGINAL: S13UPROWS6's mutant list. Each id names the rows that kill it. NOTHING was run when this list was written.
TH = "test/core_lang/test_term_hash_pred_swipl.jl"
TARGETS = [TH]
P = "src/pl-prims.jl"


def m(id, old, new):
    return dict(id=id, file=P, targets=TARGETS, old=old, new=new)


MUTANTS = [
    # tq21, tq22, tq51, tq54: a large number by its value, as term_hash/2
    m("TH4-by-value", "            h = _term_hash4_atomic(cur, hval)\n", "            h = primitiveHashValue(cur, hval)\n"),
    # tq55
    m("TH4-cyclic-by-value", "            h = _term_hash4_atomic(a, hval)\n", "            h = primitiveHashValue(a, hval)\n"),
    # tq50, tq52
    m("TH4-int64-inline", "            PLMINTAGGEDINT <= v <= PLMAXTAGGEDINT &&\n                return primitiveHashValue(term, hval)  # isInlineInt(term)\n",
      "            return primitiveHashValue(term, hval)\n"),
    # tq53
    m("TH4-inline-edge", "PLMINTAGGEDINT <= v <= PLMAXTAGGEDINT &&\n                return primitiveHashValue",
      "PLMINTAGGEDINT <= v < PLMAXTAGGEDINT &&\n                return primitiveHashValue"),
    # tq21, tq22, tq50
    m("TH4-size-word-left-out", "        _push_le!(b, cells[i + 1], 8)\n    end\n    return MurmurHashAligned2(b, n * 8, hval)\n",
      "        i == 1 || _push_le!(b, cells[i + 1], 8)\n    end\n    return MurmurHashAligned2(b, (n - 1) * 8, hval)\n"),
]
