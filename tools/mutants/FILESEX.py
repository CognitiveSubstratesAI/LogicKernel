# ORIGINAL: FILESEX's mutant list — no swipl-devel counterpart.
# tools/mutants/FILESEX.py — the mutation battery of FILESEX (library(filesex): packages/clib/files.c and error.c as
# far as it uses them, '$activate_static_extension'/1 of src/pl-load.jl, bindForeign of src/pl-fli.jl, their place in the
# dispatch table of src/pl-ext.jl, the home tree's ext/clib link). Format: tools/mutate_drive.py's.
# NOT LISTED: pl_error's ENOMEM/EAGAIN branch and its ESRCH half (no row can make utime, chmod, link, symlink or statx
# fail so); notify_registered_foreign's arity-0 branch (files.c registers no predicate of arity 0).
# NOT RUN when written (edit-only, FILESEX-2): no mutant has a verdict yet.
T = ["test/files/test_filesex_swipl.jl"]
BOOT = ["test/db/test_boot_image_swipl.jl", "test/db/test_boot_clauses_swipl.jl"]
LOAD = T + BOOT
EXT = LOAD + ["test/foreign/test_builtins_swipl.jl"]
HOME = T + ["test/test_home_tree.jl"]
# each mutant's own targets are in TARGETS: the baseline runs them unmutated (mutate_ci.py plan refuses the list else)
TARGETS = T + BOOT + [
    "test/foreign/test_builtins_swipl.jl",
    "test/test_home_tree.jl",
    "test/files/test_lb2b_swipl.jl",
]
F = "packages/clib/files.jl"
E = "packages/clib/error.jl"
L = "src/pl-load.jl"
FLI = "src/pl-fli.jl"
X = "src/pl-ext.jl"
H = "tools/build_home.jl"

MUTANTS = [
    # ── files.c: the option lists ──────────────────────────────────────────────────
    dict(id="FSX-F1 add_time_option does not unify an option already in the list", file=F, targets=T,
         old="            return _PL_get_arg(ld, 1, head, a) && PL_unify_float(ld, a, Float64(time))\n",
         new="            return true\n"),
    dict(id="FSX-F2 add_time_option appends nothing", file=F, targets=T,
         old="    if PL_unify_list(ld, tail, head, tail)\n        # PL_unify_term",
         new="    if false && PL_unify_list(ld, tail, head, tail)\n        # PL_unify_term"),
    dict(id="FSX-F3 close_list leaves the list open", file=F, targets=T,
         old="    return PL_unify_nil(ld, tail)\n",
         new="    return true\n"),
    dict(id="FSX-F4 the old access time is the modification time", file=F, targets=T,
         old="    add_time_option(ld, old, :access, st_atime)\n",
         new="    add_time_option(ld, old, :access, st_mtime)\n"),
    dict(id="FSX-F5 no old status-change time", file=F, targets=T,
         old="    add_time_option(ld, old, :changed, st_ctime)\n",
         new=""),
    dict(id="FSX-F6 a new time is rounded, not truncated", file=F, targets=T,
         old="            return _c_long(v)\n",
         new="            return round(Int, v)\n"),
    dict(id="FSX-F7 the atom now gives the default", file=F, targets=T,
         old="                    return _c_time()\n",
         new="                    return def\n"),
    dict(id="FSX-F8 the type error of a bad time names another type", file=F, targets=T,
         old="PL_type_error(ld, \"time\", a)\n",
         new="PL_type_error(ld, \"float\", a)\n"),
    dict(id="FSX-F9 an unnamed modification time defaults to the access time", file=F, targets=T,
         old="        modtime = get_time_option(ld, new, :modified, st_mtime)\n",
         new="        modtime = get_time_option(ld, new, :modified, st_atime)\n"),
    dict(id="FSX-F10 an unnamed access time defaults to the modification time", file=F, targets=T,
         old="        actime = get_time_option(ld, new, :access, st_atime)\n",
         new="        actime = get_time_option(ld, new, :access, st_mtime)\n"),
    # ── files.c: statx, modes and links ────────────────────────────────────────────
    dict(id="FSX-F11 stx_atime is read at stx_mtime's offset", file=F, targets=T,
         old="const _STATX_ATIME = 64\n",
         new="const _STATX_ATIME = 112\n"),
    dict(id="FSX-F12 stx_mtime is read at stx_atime's offset", file=F, targets=T,
         old="const _STATX_MTIME = 112\n",
         new="const _STATX_MTIME = 64\n"),
    dict(id="FSX-F13 file_mode_ drops the file type bits", file=F, targets=T,
         old="    return PL_unify_integer(ld, mode, sb[1]) ? FTRUE : FFALSE\n",
         new="    return PL_unify_integer(ld, mode, sb[1] & 0o7777) ? FTRUE : FFALSE\n"),
    dict(id="FSX-F14 file_mode_'s stat error names another action", file=F, targets=T,
         old="sb, \"stat\", \"file\", spec) ? FTRUE : FFALSE\n    end\n\n    return PL_unify_integer",
         new="sb, \"access\", \"file\", spec) ? FTRUE : FFALSE\n    end\n\n    return PL_unify_integer"),
    dict(id="FSX-F15 chmod_'s error object is the file, not the mode", file=F, targets=T,
         old="\"chmod\", \"file\", mode)\n",
         new="\"chmod\", \"file\", spec)\n"),
    dict(id="FSX-F16 chmod_ sets a fixed mode", file=F, targets=T,
         old="name, imode % Cuint) != 0\n",
         new="name, Cuint(0o644)) != 0\n"),
    dict(id="FSX-F17 hard makes a symbolic link", file=F, targets=T,
         old="        if ccall((:link, LIBC), Cint, (Cstring, Cstring), fname, tname) != 0\n",
         new="        if ccall((:symlink, LIBC), Cint, (Cstring, Cstring), fname, tname) != 0\n"),
    dict(id="FSX-F18 symbolic makes a hard link", file=F, targets=T,
         old="        if ccall((:symlink, LIBC), Cint, (Cstring, Cstring), fname, tname) != 0\n",
         new="        if ccall((:link, LIBC), Cint, (Cstring, Cstring), fname, tname) != 0\n"),
    dict(id="FSX-F19 an unknown link type succeeds", file=F, targets=T,
         old="        return PL_domain_error(ld, \"link_type\", how) ? FTRUE : FFALSE\n",
         new="        return FTRUE\n"),
    dict(id="FSX-F20 a link type that is no atom names another type", file=F, targets=T,
         old="        return PL_type_error(ld, \"atom\", how) ? FTRUE : FFALSE\n",
         new="        return PL_type_error(ld, \"symbol\", how) ? FTRUE : FFALSE\n"),
    # ── error.c pl_error ───────────────────────────────────────────────────────────
    dict(id="FSX-E1 ENOENT is a system_error", file=E, targets=T,
         old="    elseif errno == CLIB_ENOENT || errno == CLIB_ESRCH\n",
         new="    elseif errno == CLIB_ESRCH\n"),
    dict(id="FSX-E2 EACCES is no permission_error", file=E, targets=T,
         old="    elseif errno == EACCES || errno == EPERM\n",
         new="    elseif errno == EPERM\n"),
    dict(id="FSX-E3 EPERM is no permission_error", file=E, targets=T,
         old="    elseif errno == EACCES || errno == EPERM\n",
         new="    elseif errno == EACCES\n"),
    dict(id="FSX-E4 the message is not strerror's", file=E, targets=T,
         old="    msg = Base.Libc.strerror(errno)                             # msg = strerror(err)\n",
         new="    msg = \"error\"\n"),
    dict(id="FSX-E5 another errno is not system_error", file=E, targets=T,
         old="        PL_put_atom(ld, formal, mk_sym(T, :system_error))\n",
         new="        PL_put_atom(ld, formal, mk_sym(T, :io_error))\n"),
    # ── pl-load.c the static route and pl-fli.c bindForeign ────────────────────────
    dict(id="FSX-L1 the extension is installed in system, not the context module", file=L, targets=LOAD,
         old="    m = gd.modules[contextModule(gd, ld, ld.environment_frame)]\n",
         new="    m = MODULE_system(gd)\n"),
    dict(id="FSX-L2 an unknown extension fails without an error", file=L, targets=LOAD,
         old="    PL_shared_object_op_error(\n        ld, :open,\n",
         new="    false && PL_shared_object_op_error(\n        ld, :open,\n"),
    # readutil's fallback: link_foreign/0 asserts its Prolog definitions only when the activation raises
    dict(id="FSX-L3 any extension name activates: readutil takes no fallback", file=L, targets=LOAD,
         old="    isempty(table) && return false\n",
         new="    isempty(table) && return true\n"),
    dict(id="FSX-L4 a string names no extension", file=L, targets=LOAD,
         old="    txt = PL_get_text(ld, A1, CVT_ATOM | CVT_STRING | CVT_EXCEPTION)\n",
         new="    txt = PL_get_text(ld, A1, CVT_ATOM | CVT_EXCEPTION)\n"),
    dict(id="FSX-L5 '$activate_static_extension' is not transparent", file=L, targets=EXT,
         old="pl_activate_static_extension1_va,\n        PL_FA_VARARGS | PL_FA_TRANSPARENT\n",
         new="pl_activate_static_extension1_va,\n        PL_FA_VARARGS\n"),
    dict(id="FSX-L6 a bound predicate is not marked foreign", file=FLI, targets=LOAD,
         old="    def.flags |= (P_FOREIGN | TRACE_ME)\n",
         new="    def.flags |= TRACE_ME\n"),
    dict(id="FSX-L7 $foreign_registered is not called", file=FLI, targets=LOAD,
         old="    notify_registered_foreign(gd, ld, aname, arity, m)\n\n    return proc\n",
         new="\n    return proc\n"),
    dict(id="SR-M8 an install that leaves an exception answers TRUE", file=L, targets=T,
         old="        return ld.exception_term == 0 ? FTRUE : FFALSE\n",
         new="        return FTRUE\n"),
    dict(id="SR-M9 the activation fails without an exception", file=L, targets=T,
         old="        return ld.exception_term == 0 ? FTRUE : FFALSE\n",
         new="        return ld.exception_term != 0 ? FTRUE : FFALSE\n"),
    # ── the dispatch table and the home tree ───────────────────────────────────────
    dict(id="FSX-X1 the extension's dispatch indexes are off by one", file=X, targets=EXT,
         old="const _EXT_FILES_FIRST = _N_BUILTIN_VA\n",
         new="const _EXT_FILES_FIRST = _N_BUILTIN_VA - 1\n"),
    dict(id="FSX-H1 the home tree has no ext/clib link", file=H, targets=HOME,
         old="    want[extclib] = relpath(clib, dirname(extclib))\n",
         new=""),
]
