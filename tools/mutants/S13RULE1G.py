# tools/mutants/S13RULE1G.py - the mutation battery of S13RULE1G. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
O = "packages/odbc/odbc.jl"
TO = [
    "test/library/test_s13rule1g_odbc_wb.jl",
    "test/library/test_s13thin13_odbc.jl",
    "test/library/test_s13odbct_wb.jl",
]
FL = "src/os/pl-prologflag.jl"
# the smallest target of a row whose run took nearly the whole time limit with the lists above
OW = ["test/library/test_s13rule1g_odbc_wb.jl"]
FF = ["test/core_lang/test_s13rule1g_flag_swipl.jl"]
TF = [
    "test/db/test_boot_clauses_swipl.jl",
    "test/db/test_boot_image_swipl.jl",
    "test/files/test_filesex_swipl.jl",
    "test/core_lang/test_prolog_flag_swipl.jl",
    "test/library/test_s13ex3_swipl.jl",
    "test/library/test_s13janus11_wb.jl",
]
TARGETS = TO + TF + FF


def m(name, file, targets, old, new):
    return dict(id=name, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("S13RULE1G-1 a clone gives the buffers of the original back too (KILL the copy testset, the refused clone testset)", O, TO,
      "    ptr_value = p.len_value == SQL_LEN_DATA_AT_EXEC_0 ? p.ptr_value : Ptr{Cvoid}(C_NULL)\n",
      "    ptr_value = p.ptr_value\n"),
    m("S13RULE1G-2 the column atom is given back twice (KILL the source atoms testset)", O, OW,
      "    column === nothing || PL_register_atom(ld, column)\n", ""),
    m("S13RULE1G-3 the table atom is given back twice (KILL the source atoms testset)", O, OW,
      "    table === nothing || PL_register_atom(ld, table)\n", ""),
    m("S13RULE1G-4 the number of an SQLPutData parameter is lost (KILL the copy testset; g11 of S13THIN13)", O, TO,
      "    ptr_value = p.len_value == SQL_LEN_DATA_AT_EXEC_0 ? p.ptr_value : Ptr{Cvoid}(C_NULL)\n",
      "    ptr_value = Ptr{Cvoid}(C_NULL)\n"),
    m("S13RULE1G-5 the flag open_shared_object is not set (KILL the boot clauses, the boot image, k03, k09, the flag list)", FL, TF,
      '    setPrologFlag(gd, "open_shared_object", FT_BOOL | FF_READONLY, true, 0)\n', ""),
    m("S13RULE1G-6 the flag open_shared_object is false (KILL the boot clauses, the boot image, k03, k09)", FL, TF,
      '"open_shared_object", FT_BOOL | FF_READONLY, true, 0)', '"open_shared_object", FT_BOOL | FF_READONLY, false, 0)'),
    m("S13RULE1G-7 the flag open_shared_object can be written (KILL the flag cannot be set)", FL, FF,
      '"open_shared_object", FT_BOOL | FF_READONLY, true, 0)', '"open_shared_object", FT_BOOL, true, 0)'),
]
