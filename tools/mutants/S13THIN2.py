# ORIGINAL: the mutant list of S13THIN2, logic that lacked under a marker - no swipl-devel counterpart. NOTHING was run when this list
# was written. Each id names the testset that kills it.
#   tools/mutate.sh run tools/mutants/S13THIN2.py
TH = "test/library/test_s13thin2_swipl.jl"
IS = "test/core_lang/test_tabling_idg_sets_upstream_swipl.jl"
IG = "test/core_lang/test_tabling_idg_swipl.jl"
SG = "test/library/test_s13sigos_swipl.jl"
LG = "test/test_lint_globals.jl"
TARGETS = [TH, IS, IG, SG, LG, "test/core_lang/test_plat3.jl"]
D = "src/pl-idgset.jl"
O = "src/os/pl-os.jl"
RD = " (KILL IDG readers: what a writer frees waits for the last reader)"
SY = " (KILL System: SIGINT is ignored while a shell runs and handled after it)"


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13THIN2-1 idg_free_or_defer: a free does not wait for the readers" + RD, D,
      "    Threads.atomic_fence()                              # MEMORY_BARRIER()\n    if (@atomic idg_readers.readers) != 0\n",
      "    if false\n", [TH, IS, IG]),
    m("S13THIN2-2 idg_reader_exit: the first reader that leaves frees" + RD, D,
      "    if (@atomic idg_readers.readers -= 1) == 0\n", "    if (@atomic idg_readers.readers -= 1) >= 0\n", [TH, IS, IG]),
    m("S13THIN2-3 idg_reader_exit: only the first deferred object is freed" + RD, D,
      "        Base.invokelatest(pop!(d)) ", "        pop!(d)(); empty!(d) ", [TH, IS, IG]),
    m("S13THIN2-6 lint_globals: idg_readers is no longer named (KILL test_lint_globals: a global that is not on the list)",
      "tools/lint_globals.jl", '    "LogicKernel.idg_readers" =>\n', '    "LogicKernel.idg_readers_gone" =>\n', [LG]),
    m("S13THIN2-4 System: SIGINT is not ignored while a shell runs" + SY, O,
      "    set_sighandler(os, 2, OSIG_IGN) ", "    # ", [TH, SG]),
    m("S13THIN2-5 System: SIGINT stays ignored after the shell" + SY, O,
      "            _shell_signals_back!(ld.GD)\n", "", [TH, SG]),
    m("S13THIN2-7 System: SIGINT is ignored only once the shell runs (KILL System: SIGINT is ignored before the shell starts)", O,
      """        _shell_signals!(ld.GD)                                  # before the start, see above
        try
            proc = Base.setup_stdios(_shell_stdios(ld)) do stdios
                Base._spawn_primitive(file, c, stdios)
            end::Base.Process
""", """        try
            proc = Base.setup_stdios(_shell_stdios(ld)) do stdios
                Base._spawn_primitive(file, c, stdios)
            end::Base.Process
            _shell_signals!(ld.GD)
""", [TH]),
    m("S13THIN2-8 the attributes of a console are read at the cursor (KILL CONSOLE_SCREEN_BUFFER_INFO: the words Windows fills)",
      "src/os/windows/pl-ntconsole-win.jl", "console_screen_buffer_info(Int(info[5]),", "console_screen_buffer_info(Int(info[4]),",
      ["test/core_lang/test_plat3.jl"]),
]
