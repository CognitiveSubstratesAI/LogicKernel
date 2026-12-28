# ORIGINAL: PORT-NEXT3's mutant list: the helpers of os/pl-glob.c (initPattern, discardPattern, utf8_peek, glob_info and its
# functions, utf8_opendir, `expand` over them) and pl-termwalk.c initTermAgendaLRD0 — no swipl-devel counterpart.
# tools/mutants/NEXT3.py, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's: `id`, `file`, `old`
# (EXACTLY once in its file), `new`, optional `equivalent` (file:line reason) and `targets`. Verdicts: written by the battery, not
# yet run; every `old` was counted with a text search (python str.count) before this file was written, no Julia run.
# TARGETS (audit D-0238): the pl-glob.jl mutants are exercised by test_lb2b_swipl.jl (the white-box testset and the
# expand_file_name/2 rows) and, through `expand` and `get_file_name`, by the files LB2B.py lists as shared (test_sys_swipl.jl,
# test_open_close_swipl.jl); initCellAgendaLRD0! has no caller but its own testset in test_lb2b_swipl.jl.
TL = ["test/files/test_lb2b_swipl.jl"]
TG = TL + ["test/core_lang/test_sys_swipl.jl", "test/files/test_open_close_swipl.jl"]
# a fault that ends the boot is a failing test only in a child process (S13R1110R; the run log shows the boot end)
BOOT = ["test/core_lang/test_boot_child.jl"]
TARGETS = BOOT + TG
G = "src/os/pl-glob.jl"
W = "src/pl-termwalk.jl"
MUTANTS = [
    dict(id="NEXT3-1 utf8_peek ignores the offset: the range test reads the `-` for the upper bound (KILL utf8_peek, t254, t255)",
         file=G, targets=TG,
         old="utf8_peek(p::Vector{Int}, pos::Int, n::Int)::Int = _glob_at(p, pos + n)",
         new="utf8_peek(p::Vector{Int}, pos::Int, n::Int)::Int = _glob_at(p, pos)"),
    dict(id="NEXT3-2 discardPattern leaves the code in place (KILL the isempty after discardPattern)",
         file=G, targets=TL,
         old="    empty!(cbuf)\n",
         new="    nothing\n"),
    dict(id="NEXT3-3 utf8_add_path does not count the name: expand sees no entry (KILL info.fend, every expand row)",
         file=G, targets=TG,
         old="    push!(info.files, path)\n    info.fend += 1\n",
         new="    push!(info.files, path)\n"),
    dict(id="NEXT3-4 expand_str is off by one (KILL expand_entry/expand_str rows, every expand row)",
         file=G, targets=TG,
         old="expand_str(info::glob_info, at::Int)::String = info.files[at + 1]",
         new="expand_str(info::glob_info, at::Int)::String = info.files[max(at, 1)]"),
    dict(id="NEXT3-5 free_expand_info keeps the names (KILL isempty(info.files))",
         file=G, targets=TL,
         old="    empty!(info.files)\n    discardPattern(info.pattern)\n",
         new="    discardPattern(info.pattern)\n"),
    dict(id="NEXT3-6 utf8_opendir leaves out `.` and `..` (KILL names[1:2], the `.` and `..` rows of expand)",
         file=G, targets=TG,
         old="return names isa Int ? nothing : names",
         new="return names isa Int ? nothing : filter!(!in((\".\", \"..\")), names)"),
    dict(id="NEXT3-7 utf8_opendir answers an empty list for a directory it cannot open (KILL the === nothing rows)",
         file=G, targets=TL,
         old="return names isa Int ? nothing : names",
         new="return names isa Int ? String[] : names"),
    dict(id="NEXT3-8 expand returns the entries already consumed too (KILL every expand row)",
         file=G, targets=BOOT + TG,
         old="found = info.files[(info.start + 1):info.fend]",
         new="found = info.files[1:info.fend]"),
    dict(id="NEXT3-9 initCellAgendaLRD0! keeps the stack (KILL isempty(a.stack))",
         file=W, targets=TL,
         old="function initCellAgendaLRD0!(a::cell_agendaLRD)::Nothing\n    empty!(a.stack)\n",
         new="function initCellAgendaLRD0!(a::cell_agendaLRD)::Nothing\n    nothing\n"),
    dict(id="NEXT3-10 initCellAgendaLRD0! leaves work in place (KILL a.size == 0)",
         file=W, targets=TL,
         old="function initCellAgendaLRD0!(a::cell_agendaLRD)::Nothing\n    empty!(a.stack)\n    a.size = 0\n",
         new="function initCellAgendaLRD0!(a::cell_agendaLRD)::Nothing\n    empty!(a.stack)\n    a.size = 1\n"),
]
