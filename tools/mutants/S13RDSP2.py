# ORIGINAL: S13RDSP2's mutant list — the reader's repairs for speed; no swipl-devel counterpart. Nothing here has run.
N = "test/core_lang/test_s13rdsp2_swipl.jl"
P = "test/core_text/test_read_positions_swipl.jl"
T = "test/core_text/test_read_term_swipl.jl"
D = "test/core_lang/test_read_dict_swipl.jl"
TARGETS = [N, P, T, D]
R = "src/pl-read.jl"
MUTANTS = [
    dict(id="S13RDSP2-1 a frame's queue state is not saved (KILL deep)", file=R, targets=[N, P, T],
         old="    copy_cterm_state!(f.cstate, cstate)\n", new=""),
    dict(id="S13RDSP2-2 the level's state is not restored from the frame (KILL deep)", file=R, targets=[N, P, T],
         old="    copy_cterm_state!(cstate, frame.cstate)\n", new=""),
    dict(id="S13RDSP2-3 a block operator's frame copy is not read back (KILL operators, the {}/[] operator rows)", file=R, targets=[N, P, T],
         old="    copy_op_entry!(in_op, frame.in_op)              # [..]/{..} used as operator\n", new=""),
    dict(id="S13RDSP2-4 the side queue holds the caller's record, not a copy of it (KILL operators)", file=R, targets=[N, T],
         old="push!(rd.op.side_queue, copy_op_entry!(e, new))", new="push!(rd.op.side_queue, new)"),
    dict(id="S13RDSP2-5 a copy of an operator record keeps the old position term (KILL the operator position rows)", file=R, targets=[P, T],
         old="    d.tpos = e.tpos\n", new=""),
    dict(id="S13RDSP2-6 a reused frame keeps the pairs counted by the dict before (KILL dict reads)", file=R,
         targets=[D, T],
         old="    f.dict_pairs = 0\n    f.qq_result", new="    f.qq_result"),
    dict(id="S13RDSP2-7 a kept read data keeps every spare frame (KILL the bounded-records check)", file=R, targets=[N],
         old="    _shrink_spare!(rd.frames)\n", new=""),
    dict(id="S13RDSP2-8 a kept variable record keeps the count of the read before (KILL variables: singletons)", file=R, targets=[N],
         old="        v.times = 1\n", new=""),
    dict(id="S13RDSP2-9 a kept variable record keeps the name length of the read before (KILL variables)", file=R, targets=[N],
         old="        v.namelen = len\n", new=""),
    dict(id="S13RDSP2-10 ci_is_flag answers for no name (KILL the five names)", file="src/os/pl-prologflag.jl", targets=[N],
         old="        _atom_is(T, key, f) && return true\n", new=""),
    dict(id="S13RDSP2-11 the two words of a stream blob are read swapped (KILL any read by stream blob)", file="src/os/pl-file.jl", targets=[N, T],
         old="stream_ref(_stream_ref_word(name, 0), _stream_ref_word(name, 8))", new="stream_ref(_stream_ref_word(name, 8), _stream_ref_word(name, 0))"),
]
