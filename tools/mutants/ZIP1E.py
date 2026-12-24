# ORIGINAL: ZIP1E's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/ZIP1E.py - the mutation battery of the body of `zip_close_/2` (src/pl-zip.jl `pl_zip_close2_va`, pl-zip.c 676-698; S13AL). A file
# of its own because tools/mutants/ZIP1.py holds the rows of the 256-job matrix. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur
# EXACTLY once), `new`, `targets`. KILL names the testsets EXPECTED to fail (S13AL: nothing was compiled or run; the verdicts are the battery's).
# TARGETS (audit D-0238): every test file that reaches the mutated body or the functions it calls: test_zip1_swipl.jl (rows kc0-kc9, t6-t11, kz rows,
# the delay testset), test_zip1.jl (close_zipper and Sfilter_close, the delayed close's other half), test_zipb_blob.jl (unify_zipper), and
# test_firstboot_swipl.jl (qsave's cleanup runs zip_close_/2 before the refusal of zipper_open_new_file_in_zip propagates).
T = ["test/core_lang/test_zip1_swipl.jl", "test/core_lang/test_zip1.jl",
     "test/core_lang/test_zipb_blob.jl", "test/core_lang/test_firstboot_swipl.jl"]
TARGETS = T
P = "src/pl-zip.jl"
MUTANTS = [
    dict(id="ZIP1E-1 the comment test is inverted: an unbound comment is read as text (KILL kc1, kc0, the delay testset)", file=P, targets=T,
         old="    if !PL_is_variable(ld, A2)  ",
         new="    if PL_is_variable(ld, A2)  "),
    dict(id="ZIP1E-2 the comment is not checked: f(x) and 42 close the zipper (KILL kc3, kc4, kc6)", file=P, targets=T,
         old="        PL_cvt_i_string(ld, A2) === nothing && return FFALSE\n",
         new="        nothing\n"),
    dict(id="ZIP1E-3 the acquire names another action: the permission_error of a second close says `closex` (KILL kc5)", file=P, targets=T,
         old="zacquire(ld, z, ZIP_CLOSE, \"close\")",
         new="zacquire(ld, z, ZIP_CLOSE, \"closex\")"),
    dict(id="ZIP1E-4 a refused acquire goes on and closes (KILL kc5: the second close answers true, no permission_error)", file=P, targets=T,
         old="\"close\")    # zacquire(z, ZIP_CLOSE, &prev_state, \"close\")\n    ok || return FFALSE\n",
         new="\"close\")    # zacquire(z, ZIP_CLOSE, &prev_state, \"close\")\n    ok || nothing\n"),
    dict(id="ZIP1E-5 the delay is for another state: a zipper with an open entry is closed now (KILL the delay testset: z.path == \"p\")", file=P, targets=T,
         old="    if prev_state == ZIP_READ_ENTRY\n",
         new="    if prev_state == ZIP_SCAN\n"),
    dict(id="ZIP1E-6 the delayed close fails (KILL the delay testset: pl_zip_close2_va == FTRUE)", file=P, targets=T,
         old="        return FTRUE                                # delay",
         new="        return FFALSE                                # delay"),
    dict(id="ZIP1E-7 close_zipper is not called: the end record is not written, the parent stays (KILL kc9, kc7, the delay testset: y.path === nothing)", file=P, targets=T,
         old="    elseif close_zipper(z, ld) == 0\n",
         new="    elseif 0 == 0\n"),
    dict(id="ZIP1E-8 the get_zipper failure is not left: the type_error is lost (KILL t6-t11)", file=P, targets=T,
         old="    z === nothing && return FFALSE                  # get_zipper(A1, &z) &&\n",
         new="    nothing\n"),
    dict(id="ZIP1E-9 the zipper moves to the idle state instead of ZIP_CLOSE (ZIP_IDLE to ZIP_IDLE is no transition: KILL kc0-kc2, kc5-kc9 and the delay testset: permission_error on the first close)", file=P, targets=T,
         old="zacquire(ld, z, ZIP_CLOSE, \"close\")",
         new="zacquire(ld, z, ZIP_IDLE, \"close\")"),
]
