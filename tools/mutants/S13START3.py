#!/usr/bin/env python3
# tools/mutants/S13START3.py - what `_init_process_values!` forgets of the process that booted the database (src/pl-setup.jl).
# NOT RUN (edit-only).
T = "test/db/test_boot_state_fields.jl"
TARGETS = [T]
F = "src/pl-setup.jl"


def m(i, old):
    return dict(id=i, file=F, targets=TARGETS, old=old, new="")


MUTANTS = [
    m('S13START3-1 the time zone of the build stays (KILL the dirtied field)',
      '    fill!(gd.date.tz_names, nothing)\n'),
    m('S13START3-2 the system thread of the build stays (KILL the dirtied field)',
      '    set_system_thread_id(gd.thread.infos[1]::PL_thread_info{T})     # the OS thread of this process\n'),
    m('S13START3-3 the thread count of the build stays (KILL the dirtied field)',
      '    gd.statistics_threads_created = 1\n'),
    m('S13START3-4 the /proc entries of the build stay (KILL the dirtied field)',
      '    foreach(i -> gd.procps_entries[i] = procps_entry(), eachindex(gd.procps_entries))\n'),
    m('S13START3-5 the atom GC count of the build stays (KILL the dirtied field)',
      '    gd.atoms.gc = 0                                         # statistics(atoms_gc): this process ran no atom GC\n'),
    m('S13START3-6 the temporary files of the build stay (KILL the dirtied field)',
      "    empty!(gd.os_tmp_files)                                 # the build's temporary files are not this process's to delete\n"),
    m('S13START3-7 the root store pointer of the build stays (KILL the dirtied field)',
      '    gd.ssl_system_root_store = C_NULL\n'),
    m('S13START3-8 the resource symbol of the build stays (KILL the dirtied field)',
      '    gd.resources_handle = nothing\n'),
]
