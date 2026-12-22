# S13BD handoff (edit-only, branch wip/s13bd over f417fd979): the JET `report_package` pairs of `call_ztell64` / `call_zseek64`. NOTHING WAS COMPILED OR RUN.

## Problem
CI (Julia 1.13.5, `JET.test_package(LogicKernel; target_modules=(LogicKernel,))`) reported four possible errors that 1.13.4 does not show:
`call_ztell64(::ZFilefunc64_32{ZMemStream,ZMemSource}, ::IOSTREAM)`, `call_ztell64(::ZFilefunc64_32{IOSTREAM,ZFileSource}, ::ZMemStream)` and the same two for
`call_zseek64`. A table of one source is paired with the handle of another: `ZFilefunc64_32{H}` / `filestream::H` (src/minizip/ioapi.jl:258-274) cannot match that.

## Cause (read, not probed)
`report_package` analyses every method from its definition (`analyze_from_definitions`). `zipper.writer` (src/pl-zip.jl:168) is
`Union{Nothing, zip64_internal{IOSTREAM,ZFileSource}, zip64_internal{IOSTREAM,ZStreamSource{LD}}, zip64_internal{ZMemStream,ZMemSource}}`. A call
`zipOpenNewFileInZip4_64(z.writer, ..., extra, ..., comment, ...)` has three Union arguments (writer, `extra`, `comment` are `Union{Nothing,Vector{UInt8}}`);
inference splits a call only when the Union cost is small, so here the callee is inferred with `zi::Union{...}`; `zi.z_filefunc` and `zi.filestream` are then
both Unions and `ZTELL64(zi.z_filefunc, zi.filestream)` / `ZSEEK64(...)` are split over their product, which holds the cross pairs. The same callee chain
holds every ZTELL64/ZSEEK64 of src/minizip/zip.jl: zipOpenNewFileInZip4_64 (zip.jl:552), Write_LocalFileHeader (448), zipCloseFileInZipRaw64 (907-960),
zipClose (1172, 1194), and zipOpen3 (315, 320; concrete, `ZFilefunc64_32{H,S}` over one `H`). Only the writer side has ZTELL64 outside concrete code: the
unzip.jl ZTELL64 sites (331, 392) take `ff::ZFilefunc64_32{H}, filestream::H` as arguments, never from a Union field. Why 1.13.5 and not 1.13.4: not known
(a difference in the Union-splitting limit or its cost is the guess).

## Sites where a Union-typed zipper value reaches minizip (src/pl-zip.jl, line numbers at f417fd979)
1. 798 `zipOpenNewFileInZip4_64(z.writer, ..., extra, ..., comment, ...)`: THREE Union arguments, not split: THE SITE.
2. 1268 `zipOpenNewFileInZip4_64(z.writer, cname, zipfi, nothing, ...)` in SopenZIP: only `z.writer` is a Union there (the rest are literals or concrete), so it is
   split; handled the same way for safety.
3. Single-Union calls, split by inference (cost 3 or 4), NOT edited: 571 `zipClose(zf, nothing)`, 574 `unzClose(uzf)`, 672 `unzClone(clone.reader)`,
   833/835/859/872 `unzGoToFirstFile/unzGoToNextFile/unzLocateFile/unzSetOffset64(z.reader, ...)`, 937/1007 `unzGetCurrentFileInfo64(z.reader, ...)`, 942
   `unzOpenCurrentFile`, 1009 `unzGetOffset64`, 1256/1258, 1301 `unzReadCurrentFile(r, e.buf, ...)`, 1314 `zipWriteInFileInZip(w, buf, ...)`, 1328/1330, 1352.
   If the probe below still reports a pair, the next suspects, in order: 1314 (the writer, `buf` is a Vector), 1328 (`zipCloseFileInZip(w)`, whose parameter
   is the abstract `Union{Nothing, zip64_internal}`), 571, then the reader calls (a pair of `unz64_s` fields would show `call_zseek64` only).

## Edit (commit below)
`_zip_on_writer(f, z, args...)` in src/pl-zip.jl, before `pl_zipper_open_new_file_in_zip4_va`: reads `z.writer` once, tests it against the three member types
(`_ZIP_WRITER_FILE`, `_ZIP_WRITER_STREAM` = `zip64_internal{IOSTREAM, <:ZStreamSource}`, `_ZIP_WRITER_MEM`, global consts so inference sees them) and calls
`f(w, args...)` with `w` of one concrete type, `f(nothing, args...)` for `nothing`. Both `zipOpenNewFileInZip4_64` calls go through it. Julia-only
dispatch glue (an `ORIGINAL (S13BD)` comment says so); the minizip functions, `call_ztell64`/`call_zseek64` and the JET allowlist are not touched, no
fallback method was added. Behaviour: the same call with the same arguments; a writer of no member type cannot exist (the field type).

## Mutants
tools/mutants/S13BD.py, 4 rows, each `old` counted once (python3 -I, checked), TARGETS test_zip1_swipl.jl, test_zip1.jl, test_firstboot_swipl.jl,
test_minizip_zip.jl. S13BD-4 (the memory branch) is declared equivalent: no zipper has a writer over memory.

## NOT RUN (for the dispatcher, in this order, one Julia process at a time)
1. `tools/warm.sh fmt` (the new lines were wrapped by hand to 92; the formatter may re-join them) then `tools/warm.sh check`.
2. `warm.sh file` on test/core_lang/test_zip1_swipl.jl, test_zip1.jl, test_zipb_blob.jl on all three term types, and test_type_discipline.jl.
3. The JET one-entry probe on a warm daemon (1.13.4 does not show the report, so run it also with a 1.13.5 daemon if one exists; if only 1.13.4 is
   there, a clean result proves nothing and the CI run of the gate is the check):
   ```julia
   using JET, LogicKernel; const LK = LogicKernel
   # entry 1: the predicate that holds site 1 (T = the term type under test)
   JET.report_call(LK.pl_zipper_open_new_file_in_zip4_va, Tuple{LK.PL_local_data{T}, LK.term_t, Int, LK.control_t{T}}; target_modules=(LK,))
   # entry 2: SopenZIP (site 2)
   JET.report_call(LK.SopenZIP, Tuple{LK.PL_local_data{T}, LK.zipper{LK.PL_local_data{T}}, String, Int}; target_modules=(LK,))
   # the callee with the whole Union as `zi` (reproduces the CI pairs when the barrier is bypassed):
   W = fieldtype(LK.zipper{LK.PL_local_data{T}}, :writer)
   JET.report_call(LK.zipOpenNewFileInZip4_64, Tuple{W, Union{Nothing,Vector{UInt8}}, Union{Nothing,LK.zip_fileinfo}, Union{Nothing,Vector{UInt8}}, UInt, Union{Nothing,Vector{UInt8}}, UInt, Union{Nothing,Vector{UInt8}}, Cint, Cint, Cint, Cint, Cint, Cint, Union{Nothing,Vector{UInt8}}, UInt, UInt, UInt, Cint}; target_modules=(LK,))
   ```
   Entries 1 and 2 must report no `call_ztell64`/`call_zseek64`; the third is the control (it is expected to report the pairs: that it does is what the
   barrier avoids). `T` is one of the three term types (the names the test harness uses).
4. The gate push and CI run: the 1.13.5 runner's `JET report_package` is the real check.
