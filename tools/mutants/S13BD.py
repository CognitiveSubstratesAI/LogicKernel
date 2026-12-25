# ORIGINAL: S13BD's mutant list: no swipl-devel counterpart.
# tools/mutants/S13BD.py: the mutation battery of `_zip_on_writer` (src/pl-zip.jl), the Julia-only dispatch barrier that hands `z.writer` to
# `zipOpenNewFileInZip4_64` one concrete member at a time (S13BD, the JET `report_package` pairs of `call_ztell64` / `call_zseek64`).
# Run ONCE, in CI. Format: tools/mutate_drive.py's (as S13AZ.py): `id`, `file`, `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
# Verdicts: written by the battery, not yet run (NOT RUN). Every `old` was counted once in src/pl-zip.jl by a text count (python3 -I), no Julia.
# TARGETS (audit D-0238): `_zip_on_writer` is reached by `pl_zipper_open_new_file_in_zip4_va` (the ke rows of test_zip1_swipl.jl, over a writer on a Prolog
# stream) and by `SopenZIP` (the S13AT round trip of test_zip1_swipl.jl, over a writer on a file); test_zip1.jl builds writer zippers by hand and
# test_firstboot_swipl.jl / test_minizip_zip.jl reach the same functions: all four are listed.
TARGETS = [
    "test/core_lang/test_zip1_swipl.jl",
    "test/core_lang/test_zip1.jl",
    "test/core_lang/test_firstboot_swipl.jl",
    "test/core_lang/test_minizip_zip.jl",
]
P = "src/pl-zip.jl"
MUTANTS = [
    dict(id="S13BD-1 _zip_on_writer: a writer over a file is handed on as no writer (KILL the S13AT round trip: SopenZIP of a zip_open_archive writer answers NULL)",
         file=P, targets=TARGETS,
         old="    if w isa _ZIP_WRITER_FILE\n        return f(w, args...)",
         new="    if w isa _ZIP_WRITER_FILE\n        return f(nothing, args...)"),
    dict(id="S13BD-2 _zip_on_writer: a writer over a Prolog stream is handed on as no writer (KILL the ke rows that open an entry on a zip_open_stream output zipper)",
         file=P, targets=TARGETS,
         old="    elseif w isa _ZIP_WRITER_STREAM\n        return f(w, args...)",
         new="    elseif w isa _ZIP_WRITER_STREAM\n        return f(nothing, args...)"),
    dict(id="S13BD-3 _zip_on_writer: the first argument is dropped from the call (KILL every row that opens an entry: a method error)",
         file=P, targets=TARGETS,
         old="    if w isa _ZIP_WRITER_FILE\n        return f(w, args...)",
         new="    if w isa _ZIP_WRITER_FILE\n        return f(w, args[2:end]...)"),
    dict(id="S13BD-4 _zip_on_writer: a writer over memory is handed on as no writer (equivalent: no zipper has a writer over memory; zip_open_archive_mem makes readers only)",
         file=P, targets=TARGETS,
         old="    elseif w isa _ZIP_WRITER_MEM\n        return f(w, args...)",
         new="    elseif w isa _ZIP_WRITER_MEM\n        return f(nothing, args...)",
         equivalent="a zipper's writer is made by `zipOpen2_64(.., ZStreamSource(ld))` (zip_open_stream) or `zipOpen2_64(.., ZFileSource())` (zip_open_archive) only (src/pl-zip.jl); `ZMemSource` opens a reader (zip_open_archive_mem), so the third branch never runs"),
    dict(id="S13BD-5 _zip_on_reader: a reader over a file is handed on as no reader (KILL the rows that ask the information of an entry over a file)",
         file=P, targets=TARGETS,
         old="    if r isa _ZIP_READER_FILE\n        return f(r, args...)",
         new="    if r isa _ZIP_READER_FILE\n        return f(nothing, args...)"),
    dict(id="S13BD-6 _zip_on_reader: a reader over a Prolog stream is handed on as no reader (KILL the rows that ask the information of an entry over a Prolog stream)",
         file=P, targets=TARGETS,
         old="    elseif r isa _ZIP_READER_STREAM\n        return f(r, args...)",
         new="    elseif r isa _ZIP_READER_STREAM\n        return f(nothing, args...)"),
    dict(id="S13BD-7 _zip_on_reader: a reader over memory is handed on as no reader (KILL the rows that ask the information of an entry over memory)",
         file=P, targets=TARGETS,
         old="    elseif r isa _ZIP_READER_MEM\n        return f(r, args...)",
         new="    elseif r isa _ZIP_READER_MEM\n        return f(nothing, args...)"),
]
