# ORIGINAL: S13FIXD3B's mutant list: no swipl-devel counterpart.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (EXACTLY once in its file), `new`, `targets`.
O = "test/foreign/test_query_out_of_memory.jl"
B = "test/core_lang/test_bisim_swipl.jl"
TARGETS = [O, B]
WAM = "src/pl-wam.jl"


def m(name, file, old, new, targets=TARGETS):
    return dict(id="S13FIXD3B-" + name, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("A1 what closing the query raises takes the place of the first exception (KILL: a query that cannot be closed)", WAM,
      "        _close_abandoned!(ld, qid)\n    catch\n    end\n", "        _close_abandoned!(ld, qid)\n    catch\n        rethrow()\n    end\n"),
    m("A2 the query is not closed (KILL: an OutOfMemoryError in a step, the query closed)", WAM,
      "        _close_abandoned!(ld, qid)\n    catch\n    end\n", "        nothing\n    catch\n    end\n"),
]
