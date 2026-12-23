# S13AE: the JET report_package '18 possible errors' (audit D-1601 item 6)

Branch wip/s13ae (base wip/s13vr 3761f4dee). Source list: ~/backups/lk-reports/k31_out_copy.txt. Edit-only: nothing run.

## Commits, cause per site, fix

1. ea85b53a1, src/os/pl-stream.jl Sgetcode (was :1197, :1205, `c` may be undefined). Cause: the ENC_WCHAR arm assigned `c`
   inside the read loop (EOF) and again after it behind `short || (c = ...)`; flow analysis cannot join the two. Fix: the arm is
   the function `get_wchar_code(s)` (an ORIGINAL helper) that returns `c` on each exit: -1 at EOF in byte 1, the warning plus
   UTF8_MALFORMED_REPLACEMENT at a later EOF, else the host-order wchar_t. Same values as before on every path.
2. 8b784c272, src/pl-qlf.jl open_qlf_file (:1768). FINDING (a real run-time fault, not only a JET report): `_iri_hook_refused`
   was removed from pl-files.jl by 861e0e765 (call_iri_hook/iri_hook) together with its five users there; this sixth user in
   pl-qlf.jl was left, so any IRI path given to open_qlf_file (`qlf_versions/6`, pl-qlf.jl:657) raised UndefVarError. Upstream
   (pl-qlf.c:3498) calls iri_hook(file, IRI_OPEN, ATOM_read, 0, &s); IRI_OPEN (a stream answer) is still without code
   (call_iri_hook serves ACCESS/TIME/SIZE and says IRI_OPEN is refused by name), so the site now throws the same
   NotPortedError{T} (what, "LB4") the helper threw, inline.
3. 46907b471, src/pl-comp.jl pl_vm_assert3_va (:6084-:6106, `def`/`proc` may be undefined, generic T and DefaultTerm). Cause: `def`
   and `proc` were set inside two nested ifs and a `got` flag selected the else arm afterwards; the compiler cannot follow the
   flag. Fix: the C's single condition `PL_is_dbref(A1) && PL_get_clref(A1,&orig) == true` as
   `rc1, c = PL_is_dbref(...) ? PL_get_clref(...) : (0, nothing); if rc1 == 1 ... else ... end`, each arm sets both (with
   `::Definition{T}` / `::Procedure{T}` assertions in place of the `local` typed declarations). Same search and results.
4. d1fd106f2, src/minizip/zip.jl Write_LocalFileHeader (:431, `typeassert(extrafield_local::Nothing, Vector{UInt8})`). Cause: the
   C writes the field when `size_extrafield_local > 0`; the Julia argument is Union{Nothing,Vector{UInt8}} (nothing = NULL) and
   the `::Vector{UInt8}` assertion threw for Nothing (JET inferred it from zipOpenNewFileInZip4_64). Note: the C itself has no
   NULL test (a NULL with a size above 0 is undefined behaviour there); the port writes only a present field. Fix: `&& extrafield_local !== nothing`
   in the condition, the assertion dropped.

## What the daemon must check

- `tools/warm.sh fmt`, `tools/warm.sh check` (includes the Pkg.test-way run).
- Per-file runs on three term types: test/core_lang/test_comp4_vmassert_swipl.jl, test/files/test_stream_wchar_swipl.jl,
  test/files/test_qlf_swipl.jl, test/core_lang/test_minizip_zip.jl, test/core_lang/test_zip1.jl, plus test/files/test_stream_swipl.jl
  and test/files/test_stream2c_functions.jl (Sgetcode users); test/test_type_discipline.jl.
- test/static_analysis_manifest.jl names some of these functions: look whether it has a row for Sgetcode/pl_vm_assert3_va
  or wants one for the new helper `get_wchar_code`; the port-header / manifest checks of `check` will say.
- The full static_analysis_fast.jl (~58 min, JET alone 48 min): the 18 possible errors (k31) should be gone; watch that no new
  report comes from the typed assertions in pl_vm_assert3_va.
- No test pins an IRI path to open_qlf_file (the UndefVarError was not tested): a case `open_qlf_file(ld, "http://x/y.qlf")`
  throwing NotPortedError would pin item 2 (not written: edit-only step, pieces limited).

## Left

Nothing in the four sites. Not run: everything above. Commit hook note: it refuses a partial index, so each fix was committed
with the others' edits kept aside (a patch in the scratchpad, applied back); no stash used.
