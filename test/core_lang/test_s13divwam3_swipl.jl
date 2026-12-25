# ORIGINAL: LK-ONLY — S13DIVWAM3: every call of trie_gen_compiled/2,3 on a trie counts in the trie's gen_call_count (pl-vmi.c S_TRIE_GEN:
# `TRIE_STAT_INC(t, gen_call)`, before the test for an empty trie), as every call of trie_gen/2,3 does.
# The expected list is swipl 10.1.20's (`swipl -g`, the same goals): [0,1,2,3,4,5,6].
# NOT RUN when written (edit-only step).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-wam.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

const _TR = _rv(1)
_count(k) = _rf("\$trie_property", _TR, _rf("gen_call_count", _rv(k)))
_all(goal) = _rf("forall", goal, _rs("true"))
_gen2() = _all(_rf("trie_gen_compiled", _TR, _rv(20)))

@testset "trie_gen_compiled counts its calls (swipl 10.1.20)" begin
    db = _RDB()
    counts = _rlist((_rv(k) for k in 2:8)...)
    _radd!(
        db, _rf("s13_gen", counts),
        _rconj(
            _rf("trie_new", _TR), _count(2),
            _gen2(), _count(3),                                 # an empty trie
            _rf("trie_insert", _TR, _rs("a")), _gen2(), _count(4),  # compiles the trie
            _gen2(), _count(5),                                 # the compiled clause is there
            _rf("trie_insert", _TR, _rf("f", _rv(21))), _gen2(), _count(6),
            _all(_rf("trie_gen_compiled", _TR, _rv(22), _rv(23))), _count(7),
            _all(_rf("trie_gen", _TR, _rv(24), _rv(25))), _count(8)
        )
    )
    @test first.(_rcall(db, _rf("s13_gen", _rv(1)))) == ["s13_gen([0,1,2,3,4,5,6])"]
end
