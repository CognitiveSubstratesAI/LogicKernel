# ORIGINAL: the mutant list of S13ORDER2, the order of the answers of the enumerations over a table - no swipl-devel counterpart.
# NOTHING was run when this list was written.
#   tools/mutate.sh run tools/mutants/S13ORDER2.py
T = "test/library/test_s13order2_swipl.jl"
OP = "test/core_lang/test_op_swipl.jl"
FL = "test/db/test_flag_swipl.jl"
MN = "test/core_lang/test_s13modname_wb.jl"
R2 = "test/core_lang/test_s13ruled2_wb.jl"
RC = "test/db/test_record_swipl.jl"
FP = "test/core_lang/test_format_predicate_swipl.jl"
TARGETS = [T, OP, FL, MN, R2, RC, FP]
KILL = " (KILL S13ORDER2 rows == swipl 11.1.0: "


def m(id_, file, old, new, targets):
    return dict(id="S13ORDER2-" + id_, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    dict(m("1 the operator table of system starts as small as any other" + " (EQUIVALENT)", "src/pl-op.jl",
      "MODULE_system(gd).index ? 128 : 8)\n", "MODULE_system(gd).index ? 8 : 8)\n", [T, OP]),
         equivalent="initOperators! enters 63 names (src/pl-op.jl `operators`). newHTable(8) and newHTable(128) end in the same table after them: "
                    "128 slots, the same name and value in every slot, size 63 (measured on the two tables; src/os/pl-table.jl htable_resize grows only on a long probe). "
                    "The same state answers every later add and walk alike."),
    m("2 the operator table of a module starts with 128 buckets" + KILL + "o_local_ops)", "src/pl-op.jl",
      "MODULE_system(gd).index ? 128 : 8)\n", "MODULE_system(gd).index ? 128 : 128)\n", [T, OP]),
    m("3 a new operator is not entered in the table walked" + KILL + "o_ops)", "src/pl-op.jl",
      "            addHTable(names, w, w)\n", "", [T, OP]),
    m("4 the flag table starts with 128 buckets" + KILL + "o_flags)", "src/pl-incl.jl",
      "const FLAGHASHSIZE = 16\n", "const FLAGHASHSIZE = 128\n", [T, FL]),
    m("5 the module table starts with 16 buckets" + KILL + "o_modules)", "src/pl-incl.jl",
      "const MODULEHASHSIZE = 128\n", "const MODULEHASHSIZE = 16\n", [T, MN]),
    m("6 a new module is not entered in the table walked" + KILL + "o_modules)", "src/pl-modul.jl",
      "    w == 0 || addHTable(modules.order, w, UInt64(index))\n", "", [T, MN, R2]),
    m("7 the exports come in the order they were made" + KILL + "o_exports)", "src/pl-modul.jl",
      "        push!(out, procs[Int(i)])\n", "        push!(out, procs[length(out) + 1])\n", [T]),
    m("8 the table of record lists starts with 16 buckets" + KILL + "o_keys, o_recorded)", "src/pl-setup.jl",
      "        newHTable(8),                           # record_names", "        newHTable(16),                          # record_names", [T, RC]),
    m("9 the format predicates come from a table of 16 buckets" + KILL + "o_formats)", "src/os/pl-fmt.jl",
      "        ht = newHTable(8)\n", "        ht = newHTable(16)\n", [T, R2, FP]),
    m("10 a cut leaves the walk's record in use (KILL live_states after current_key/1 with a cut)", "src/pl-fli.jl",
      "    s.e = nothing\n    free_foreign_state!(ld.table_enums, c)\n", "    s.e = nothing\n", [T, RC]),
    m("11 a definition holds no functor, so nothing holds its name" + KILL + "o_held)", "src/pl-proc.jl",
      "    fa === nothing && return word(0)\n    me = GLOBAL_LD() ", "    return word(0)\n    me = GLOBAL_LD() ", [T]),
]
