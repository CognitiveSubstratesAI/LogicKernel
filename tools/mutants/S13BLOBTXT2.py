# tools/mutants/S13BLOBTXT2.py - the mutation battery of S13BLOBTXT2 (an argument without a text or a number no C type holds, second part).
# Format: tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
OWN = "test/core_lang/test_s13blobtxt_swipl.jl"
TIME_T = "test/library/test_s13ctime_swipl.jl"
MEMF_T = "test/library/test_s13cmemf_swipl.jl"
IDX_T = "test/db/test_sync10121_index.jl"
TARGETS = [OWN, TIME_T, MEMF_T, IDX_T]


def m(name, file, targets, old, new, **more):
    return dict(id=name, file=file, targets=targets, old=old, new=new, **more)


MUTANTS = [
    m("S13BLOBTXT2-1 the queue of a thread has any alias (KILL the alias(main) row)", "src/pl-thread.jl", [OWN],
      "return id === nothing ? PL_is_variable(ld, prop) : ", "return id === nothing ? true : "),
    m("S13BLOBTXT2-2 the fraction of an infinite time is asked for (KILL l01, l02)", "packages/clib/time.jl", [TIME_T],
      "    t >= TIME_LONG_MAX && return Int128(typemax(Int64)) * 1_000_000 ", "    false && return Int128(typemax(Int64)) * 1_000_000 "),
    m("S13BLOBTXT2-3 a mode with the character 0 is made a Symbol as it is (KILL the io_mode row)", "packages/clib/memfile.jl", [OWN, MEMF_T],
      "iom = _sym_of_text(_atom_name(a)) ", "iom = Symbol(_atom_name(a)) "),
    m("S13BLOBTXT2-4 a retry interval of any size goes to the Timer (KILL the retry_every row)", "src/pl-thread.jl", [OWN],
      "Timer(min(timespec_diff(api_timeout, now), 1.0e12))", "Timer(timespec_diff(api_timeout, now))"),
    m("S13BLOBTXT2-5 the line of a clause is an unsigned int (KILL the $record_clause rows)", "src/pl-comp.jl", [OWN],
      "clause.line_no = loc.line % UInt32 ", "clause.line_no = UInt32(max(loc.line, 0)) "),
    m("S13BLOBTXT2-6 the line of a predicate is an int (KILL the predicate_property row)", "src/pl-proc.jl", [OWN],
      "line = Int(clause.line_no % Int32) ", "line = Int(clause.line_no) "),
    m("S13BLOBTXT2-7 a hint has the place before its own (KILL the $candidate_indexes row)", "src/pl-index.jl", [OWN, IDX_T],
      "    while length(hints) < n\n        push!(hints, hash_hints())\n    end\n    return hints[n]", "    while length(hints) < n\n        push!(hints, hash_hints())\n    end\n    return hints[max(n - 1, 1)]"),
    # MORE MUTANTS
]
