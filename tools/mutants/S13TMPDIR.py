# ORIGINAL: S13TMPDIR's mutant list: no swipl-devel counterpart.
# tools/mutants/S13TMPDIR.py: tmp_directory/2 (os/pl-files.c) and the kinds of the registry of temporary files (os/pl-os.c), 10.1.21.
# Run ONCE, in CI. Format: tools/mutate_drive.py's (`id`, `file`, `old` (EXACTLY once), `new`, `targets`). Written, not run.
TARGETS = [
    "test/files/test_s13tmpdir_swipl.jl",
    "test/files/test_tmp_files_swipl.jl",
    "test/files/test_s13divstr12_swipl.jl",
    "test/core_lang/test_os2_rows.jl",
    "test/core_lang/test_s13onethr_wb.jl",
]
O = "src/os/pl-os.jl"
F = "src/os/pl-files.jl"


def m(i, file, old, new):
    return dict(id="S13TMPDIR-" + i, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m("1 the directory is open to others (KILL the registry set: 0700)", O,
      "_mkdir(_os_file_name(temp), 0o700)", "_mkdir(_os_file_name(temp), 0o755)"),
    m("2 a name that exists is an error (KILL t07 t08)", O,
      "            errno == EEXIST && continue             # goto retry\n", ""),
    m("3 a failed mkdir is not seen (KILL t17 t18)", O,
      "            errno == 0 || return errno\n", ""),
    m("4 a directory is entered as a name (KILL the registry set)", O,
      "temporary_entry(ld, id, \"\", TMP_DIRECTORY)", "temporary_entry(ld, id, \"\", TMP_NAME)"),
    m("5 delete_file/1's road takes a directory (KILL the registry set)", O,
      "        k == TMP_DIRECTORY ? 0 : (delete!", "        false ? 0 : (delete!"),
    m("6 ForgetTemporaryDirectory forgets nothing (KILL the registry set, the rows' registry)", O,
      "        temporary_kind(gd, name) == TMP_DIRECTORY && delete!(gd.os_tmp_files, name)\n", ""),
    m("7 ForgetTemporaryDirectory forgets a file (KILL the registry set)", O,
      "        temporary_kind(gd, name) == TMP_DIRECTORY && delete!(gd.os_tmp_files, name)\n",
      "        delete!(gd.os_tmp_files, name)\n"),
    m("8 the directories are tried once (KILL remove_tmp_entries: the nested ones)", O,
      "                progress = true\n", ""),
    m("9 a directory is not removed at the halt (KILL remove_tmp_entries)", O,
      "            push!(dirs, name)\n", ""),
    m("10 the files are not removed at the halt (KILL remove_tmp_entries, the halt of test_tmp_files)", O,
      "            free_tmp_name(name, kind)\n", "            nothing\n"),
    m("11 delete_directory/1 does not tell the registry (KILL the rows' registry)", F,
      "            ForgetTemporaryDirectory(_query_gd(ld), sym_text(aname))\n", "            true\n"),
    m("12 the error names a temporary file (KILL t17 t20)", F,
      "mk_sym(T, :temporary_directory), A1, dn", "mk_sym(T, :temporary_file), A1, dn"),
    m("13 tmp_directory/2 makes a name only (KILL t01)", F,
      "    dn = TemporaryDirectory(ld, String(map(Char, n)))\n",
      "    dn = TemporaryFile(ld, String(map(Char, n)), \"\", false)[1]\n"),
]
