# ORIGINAL: REMGAP2's mutant list — no swipl-devel counterpart.
# tools/mutants/REMGAP2.py — the mutation battery of the two pl-file.c functions REMGAP2 added to src/os/pl-file.jl: dieIO and
# mbsnrtowcs. Run ONCE, in CI (.github/workflows/mutation.yml; locally: tools/mutate.sh run). Format: tools/mutate_drive.py's (as
# LEFTROWS11.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`. Each id names the testset
# of test/core_lang/test_remgap2.jl that kills it (KILL). Verdicts: written by the battery, not yet run. The `old` strings are
# code-only substrings, each counted once in src/os/pl-file.jl (python3 -I, at write time; no Julia was run by the coding agent).
# TARGETS (audit D-0238): the new test file, which calls both functions; test_file_leftrows11.jl, which calls closeFiles (the first
# step of dieIO) and the stream functions around it; and the stream-property and open/close tests that read the stream table and
# the alias tables dieIO empties (test_s2a_swipl.jl, test_process_streams_swipl.jl, test_open_close_swipl.jl). Neither function has
# a caller in src/ (dieIO: PL_cleanup keeps its own flush; mbsnrtowcs: read_pending_input's ENC_ANSI case is on another branch), so
# only test_remgap2.jl can kill a row; the others are listed because they run the code around it.
# NOT LISTED (with its reason):
#   * `closeFiles(ld, true)` -> `closeFiles(ld, false)`: no row reads the informational message the false branch prints (the
#     unbooted printMessage collects it on ld.messages), and the plain stream is closed either way.
#   * the `while us < es` condition of mbsnrtowcs and any wait: mbrtowc returns 0 for a NUL byte and `us += skip` then does not
#     advance (upstream's behaviour, copied); a mutant of the condition would stop the run, no test feeds NUL.
TARGETS = [
    "test/core_lang/test_remgap2.jl",
    "test/core_lang/test_file_leftrows11.jl",
    "test/core_lang/test_s2a_swipl.jl",
    "test/files/test_process_streams_swipl.jl",
    "test/files/test_open_close_swipl.jl",
]
F = "src/os/pl-file.jl"
MUTANTS = [
    # dieIO
    dict(id="REMGAP2-D1 dieIO does not close the streams (KILL `dieIO`, the `s.magic` row)",
         file=F, targets=TARGETS,
         old="        closeFiles(ld, true)\n\n        empty!(gd.stream_aliases)",
         new="        nothing\n\n        empty!(gd.stream_aliases)"),
    dict(id="REMGAP2-D2 dieIO keeps the alias table (KILL `dieIO`, the standard stream's alias)",
         file=F, targets=TARGETS,
         old="        empty!(gd.stream_aliases)                   # destroyHTableWP(streamAliases)",
         new="        nothing"),
    dict(id="REMGAP2-D3 dieIO keeps the alias names of a standard stream (KILL `dieIO`, `stream_alias_names` row)",
         file=F, targets=TARGETS,
         old="                delete!(gd.stream_alias_names, s.context)\n                delete!(gd.stream_filenames, s)\n                s.context = 0",
         new="                delete!(gd.stream_filenames, s)\n                s.context = 0",
         equivalent="src/os/pl-file.jl:1013: dieIO empties the whole of `stream_alias_names` after this loop; every reader (:733, :1380, :4269) asks for it by "
                    "`s.context` only where that is not 0, and :1008 sets it to 0 next, so nothing reads the names in between"),
    dict(id="REMGAP2-D4 dieIO keeps the file name of a standard stream (KILL `dieIO`, `stream_filenames` row)",
         file=F, targets=TARGETS,
         old="                delete!(gd.stream_alias_names, s.context)\n                delete!(gd.stream_filenames, s)\n                s.context = 0",
         new="                delete!(gd.stream_alias_names, s.context)\n                s.context = 0"),
    dict(id="REMGAP2-D5 dieIO leaves the standard streams' context set (KILL `dieIO`, the `context == 0` row)",
         file=F, targets=TARGETS,
         old="                s.context = 0                       # freeHeap(s->context, sizeof(stream_context)); s->context = NULL",
         new="                nothing"),
    dict(id="REMGAP2-D6 dieIO keeps the stream table (KILL `dieIO`, the `isempty(gd.stream_table)` row)",
         file=F, targets=TARGETS,
         old="        empty!(gd.stream_table)                     # destroyHTablePP(streamContext)",
         new="        nothing"),
    dict(id="REMGAP2-D7 dieIO leaves io_initialised set (KILL `dieIO`, the `!ld.IO_initialised` row)",
         file=F, targets=TARGETS,
         old="        ld.IO_initialised = false\n\n        noprotocol(ld)\n        closeFiles(ld, true)",
         new="        nothing\n\n        noprotocol(ld)\n        closeFiles(ld, true)"),
    dict(id="REMGAP2-D8 dieIO does its work only when io is NOT initialised (KILL `dieIO`, every row)",
         file=F, targets=TARGETS,
         old="function dieIO(ld::PL_local_data)::Nothing\n    if ld.IO_initialised",
         new="function dieIO(ld::PL_local_data)::Nothing\n    if !ld.IO_initialised"),
    dict(id="REMGAP2-D9 dieIO drops the context of the streams whose context is 0 (KILL `dieIO`, the context rows)",
         file=F, targets=TARGETS,
         old="            if s !== nothing && s.context != 0\n                delete!(gd.stream_alias_names",
         new="            if s !== nothing && s.context == 0\n                delete!(gd.stream_alias_names"),
    dict(id="REMGAP2-D10 dieIO tests `s !== nothing` of a standard stream (EQUIVALENT)",
         file=F, targets=TARGETS,
         old="            if s !== nothing && s.context != 0\n                delete!(gd.stream_alias_names",
         new="            if s.context != 0\n                delete!(gd.stream_alias_names",
         equivalent="src/os/pl-file.jl:initIO (lines 213-215): `ld.IO_initialised` is true only after initIO set Suser_input, Suser_output and Suser_error, so no one of them is `nothing` inside the guard; the test is the Union narrowing of the accessor's return type"),
    # mbsnrtowcs
    dict(id="REMGAP2-M1 mbsnrtowcs counts two for a character (KILL `mbsnrtowcs`, the ASCII rows)",
         file=F, targets=TARGETS,
         old="        count += 1\n        us += skip",
         new="        count += 2\n        us += skip"),
    dict(id="REMGAP2-M2 mbsnrtowcs advances one byte for a character (KILL `mbsnrtowcs`, the C.UTF-8 rows)",
         file=F, targets=TARGETS,
         old="        count += 1\n        us += skip",
         new="        count += 1\n        us += 1"),
    dict(id="REMGAP2-M3 mbsnrtowcs does not advance src at the end (KILL `mbsnrtowcs`, the consumed-bytes column)",
         file=F, targets=TARGETS,
         old="    end\n\n    src[] = us\n    return count\nend",
         new="    end\n\n    return count\nend"),
    dict(id="REMGAP2-M4 mbsnrtowcs does not advance src before an incomplete character (KILL `mbsnrtowcs`, the cut-in-a-character rows)",
         file=F, targets=TARGETS,
         old="# (size_t)-2: incomplete\n            src[] = us",
         new="# (size_t)-2: incomplete\n            nothing"),
    dict(id="REMGAP2-M5 mbsnrtowcs counts the incomplete character (KILL `mbsnrtowcs`, the cut-in-a-character rows)",
         file=F, targets=TARGETS,
         old="            src[] = us\n            return count\n        end",
         new="            src[] = us\n            return count + 1\n        end"),
    dict(id="REMGAP2-M6 mbsnrtowcs answers the count at a bad sequence (KILL `mbsnrtowcs`, the 0xff row)",
         file=F, targets=TARGETS,
         old="# (size_t)-1: error\n            return skip",
         new="# (size_t)-1: error\n            return count"),
    dict(id="REMGAP2-M7 mbsnrtowcs never takes the -1 branch (KILL `mbsnrtowcs`, the 0xff row)",
         file=F, targets=["test/core_lang/test_s13mut13.jl"],
         old="        if skip == typemax(Csize_t)                 # (size_t)-1: error",
         new="        if skip == typemax(Csize_t) - 2             # (size_t)-1: error"),
    dict(id="REMGAP2-M8 mbsnrtowcs reads one byte more than nms (KILL `mbsnrtowcs`, the nms = 2 row)",
         file=F, targets=["test/core_lang/test_s13mut13.jl"],
         old="    es = us + nms\n    count = Csize_t(0)",
         new="    es = us + nms + 1\n    count = Csize_t(0)"),
    dict(id="REMGAP2-M9 mbsnrtowcs starts the count at one (KILL `mbsnrtowcs`, the nms = 0 row)",
         file=F, targets=TARGETS,
         old="    es = us + nms\n    count = Csize_t(0)",
         new="    es = us + nms\n    count = Csize_t(1)"),
    dict(id="REMGAP2-M10 mbsnrtowcs offers mbrtowc one byte (KILL `mbsnrtowcs`, the C.UTF-8 rows)",
         file=F, targets=TARGETS,
         old="            c, us, Csize_t(es - us), ps",
         new="            c, us, Csize_t(1), ps"),
]

# the unbooted file of the rows that name it alone; the other rows keep the list above
TARGETS = TARGETS + ["test/core_lang/test_s13mut13.jl"]
