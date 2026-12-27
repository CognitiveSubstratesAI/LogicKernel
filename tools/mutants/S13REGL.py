# ORIGINAL: S13REGL's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13REGL.py - the registries read without a lock. NOT RUN (edit-only).
# A field that is a `Vector` again still boots (the constructor converts), so each type mutant is killed by the `isa` rows.
TQ = "test/core_lang/test_s13regl_wb.jl"
TG = "test/db/test_gd_template.jl"
TS = "test/db/test_source_file_swipl.jl"
TA = "test/core_lang/test_thr_t8_class_a_swipl.jl"
TP = "test/files/test_process_streams_swipl.jl"
TARGETS = [TQ, TG, TS, TA, TP]
G = "src/pl-global.jl"


def m(i, file, old, new, targets):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


def vec(i, name, elem, targets):
    return m(i, G, "const %s::module_blocks{%s} " % (name, elem), "const %s::Vector{%s} " % (name, elem), targets)


MUTANTS = [
    vec("RG-1 files_array is a Vector (KILL: isa)", "files_array", "SourceFile{T}", [TQ, TS, TG]),
    vec("RG-2 stream_table is a Vector (KILL: isa)", "stream_table", "Union{Nothing, IOSTREAM}", [TQ, TG, TP]),
    m("RG-3 thread.infos is a Vector (KILL: isa)", "src/pl-incl.jl",
      "const infos::module_blocks{Union{Nothing, PL_thread_info{T}}} ",
      "const infos::Vector{Union{Nothing, PL_thread_info{T}}} ", [TQ, TA, TG]),
    vec("RG-4 locale.refs is a Vector (KILL: isa)", "refs", "Union{Nothing, PL_locale_rec{T}}", [TQ]),
    vec("RG-5 record_lists_order is a Vector (KILL: isa)", "record_lists_order", "RecordList{T}", [TQ]),
    vec("RG-6 flags_order is a Vector (KILL: isa)", "flags_order", "word", [TQ]),
    vec("RG-7 dl.entries is a Vector (KILL: isa)", "entries", "dl_entry{T}", [TQ]),
    m("RG-8 the locale table ends one early (KILL: _locale_table_at(gd, n))", "src/os/pl-locale.jl",
      "return x <= length(gd.locale.table) ? gd.locale.table[x] : nothing",
      "return x < length(gd.locale.table) ? gd.locale.table[x] : nothing", [TQ]),
    # RG-9 (the directory table's L_OS) removed by S13DIVFLAG3: the table functions take no lock, as upstream's; L_OSDIR covers them.
    m("RG-10 current_break reads past the table (KILL: _break_at of an empty table)", "src/pl-comp.jl",
      "            bp.serial >= i && return bp\n        end\n        return nothing\n",
      "            bp.serial >= i && return bp\n        end\n        return gd.comp_breakpoints[end]\n", [TQ]),
    m("RG-11 two threads may enter one stream twice (KILL by a race: length)", "src/os/pl-file.jl",
      "            if s.context == 0\n                s.context = registry_add!(table, s)",
      "            if true\n                s.context = registry_add!(table, s)", [TQ]),
]
