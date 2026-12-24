# ORIGINAL: PLAT5's mutant list, a test tool with no twin in swipl-devel.
# tools/mutants/PLAT5.py: the mutation battery of src/os/windows/uxnt.jl (uxnt.c, utf8.c, ssl_applink.c at the pin 18168e629eab).
# Format of tools/mutants/LOCGAP1.py: `id`, `file`, `old` (EXACTLY once in the file), `new`, `targets`, and `equivalent=`
# (file:line and the reason) for a mutant that no test can tell from the original. The KILL text names the testset of
# test/core_lang/test_plat5.jl that is EXPECTED to fail. Nothing was compiled or run: every kill claim is UNVERIFIED until the
# mutants push runs it. Every `old` was counted to occur exactly once (python3 -I over this file, see the handoff).
# TARGETS (D-0238): the Win32 layer runs only through the injected `w` of the test, and no other test file loads
# src/os/windows/uxnt.jl, so test_plat5.jl is the only test that reaches the mutated code.
# 253 rows. NOT MUTATED: the loop conditions (the `while` tests of the decoders, converters and the directory walk: a changed bound can
# make a loop never end; the fopen mode limit is mutated through its constant), and every lock wait (a dropped acquire is the
# one allowed form). `_xos_close`, `_xos_read`, `_xos_write`, `_xos_lseek`, `_xos_tell` and `__declspec` have no code here.
T = ["test/core_lang/test_plat5.jl"]
TARGETS = T
U = "src/os/windows/uxnt.jl"


def m(i, old, new, equivalent=None):
    d = dict(id=i, file=U, targets=T, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


def s(i, old, a, b, equivalent=None):
    """The row whose `new` is `old` with its first `a` replaced by `b` (`a` must be inside `old`)."""
    assert a in old and a != b, i
    return m(i, old, old.replace(a, b, 1), equivalent)


# ---- the text blocks of pieces 4 (file manipulations, directories, environment, Applink) ------------------------------------
OPEN_RET = "    buf === nothing && return -1\n    return _xos_crt(st, w.wopen(buf, access, mode))\n"
FOPEN_ERR = "    h, err = w.wfopen(buf, m)\n    st.errno = err\n    return h\n"
SET_ACC = "    old = st.win_file_access_check\n    st.win_file_access_check = new\n    return old\n"
EX_DIR = "        if (flags & _XOS_DIR) != 0\n            if (a & XOS_FILE_ATTRIBUTE_DIRECTORY) != 0\n                return 1\n            else\n                return 0\n            end\n        end\n"
EX_FILE = "        if (flags & _XOS_FILE) != 0\n            if (a & XOS_FILE_ATTRIBUTE_DIRECTORY) != 0\n                return 0\n            end\n        end\n\n        return 1\n    end\n\n    return 0\nend\n"
AD_RET = "    buf === nothing && return -1\n    return _xos_crt(st, w.waccess(buf, mode))\nend\n\n# PORT: uxnt.c _xos_chmod\n"
CH_RET = "    buf === nothing && return -1\n    return _xos_crt(st, w.wchmod(buf, mode))\n"
RM_RW = "            rwatts = atts & ~UInt32(XOS_FILE_ATTRIBUTE_READONLY)\n            w.set_file_attributes(buf, rwatts)\n            w.delete_file(buf) && return 0\n            w.set_file_attributes(buf, atts)\n"
RN_CONV = "    osnew = osold === nothing ? nothing : _xos_os_filenameW(st, w, new, XOS_PATH_MAX)\n    (osold === nothing || osnew === nothing) && return -1\n"
RN_ERR = "    st.errno = XOS_EPERM\n    return -1 "
FS_SIZE = "        size = UInt64(info[1])\n        size <<= sizeof(UInt32) * 8\n        size += UInt64(info[2])\n"
FS_ERR = "    st.errno = XOS_ENOENT\n    return (-1, UInt64(0))\n"
GT_CALC = "            t = Float64(wt[1]) * (4294967296.0 * ntick * nano)\n            t += Float64(wt[2]) * (ntick * nano)\n            t -= XOS_SEC_TO_UNIX_EPOCH\n"
GT_TAIL = "    set_posix_error(st, w.get_last_error())\n\n    return (-1, 0.0)\n"
OD_HEAD = "    buf = _xos_os_filenameW(st, w, path, XOS_PATH_MAX - 2)\n    if buf === nothing\n        st.errno = XOS_ENAMETOOLONG\n        return nothing\n    end\n"
OD_FIND = "        if _xos_crt(st, w.waccess(buf[1:len], XOS_R_OK)) != 0    # Dir does not exist or is unreadable\n            xos_closedir(w, dp)\n            return nothing\n        end\n    else\n        dp.handle = r[1]\n        dp.data = r[2]\n"
CD_END = "    w.set_current_directory(buf[(_xos_win_prefix_length(buf) + 1):end]) && return 0\n\n    st.errno = XOS_ENOENT\n    return -1\n"
GE_MAIN = "        valp = _xos_wcsbytes(val)                           # return sometimes holds 0-bytes\n\n        buf = wcstoutf8(st, valp, buflen)\n        if buf !== nothing\n            return (length(_xos_cstrbytes(buf)), buf)\n        else\n            return (wcutf8len(valp), UInt8[])\n        end\n"
SE_TAIL = "    rc && return 0\n\n    return -1 "
UE_BODY = "    if w.set_environment_variable(nm, nothing) ||\n        w.get_last_error() == XOS_ERROR_ENVVAR_NOT_FOUND\n        return 0\n    end\n\n    return -1 "
AL = "    if !st.applink_done\n        mod = get_module_handle(\"ssl4pl\")\n        mod !== nothing && (st.f = get_proc_address(mod, \"OPENSSL_Applink\"))\n        if mod === nothing || st.f == C_NULL\n"

PIECE4 = [
    # ---- _xos_open, _xos_fopen ------------------------------------------------------------------------------------------------
    s("PLAT5-open-flags-swapped (KILL _xos_open: `_wopen(buf, access, mode)` in that order)", OPEN_RET, "w.wopen(buf, access, mode)", "w.wopen(buf, mode, access)"),
    s("PLAT5-open-no-errno (KILL _xos_open: errno is the CRT's)", OPEN_RET, "_xos_crt(st, w.wopen(buf, access, mode))", "w.wopen(buf, access, mode)[1]"),
    s("PLAT5-fopen-flag-limit-11 (KILL _xos_fopen: at most nine characters of the mode)", "const XOS_MAX_FOPEN_FLAGS = 10", "10", "11"),
    s("PLAT5-fopen-flag-limit-9 (KILL _xos_fopen: exactly nine characters are kept)", "const XOS_MAX_FOPEN_FLAGS = 10", "10", "9"),
    s("PLAT5-fopen-mask-7f (KILL _xos_fopen: a byte widens by `& 0xff`)", "        push!(m, UInt16(mode[i] & 0xff))\n", "0xff", "0x7f"),
    s("PLAT5-fopen-no-errno (KILL _xos_fopen: errno is `_wfopen`'s)", FOPEN_ERR, "    st.errno = err\n", ""),
    # ---- the access-check static ----------------------------------------------------------------------------------------------
    s("PLAT5-setaccess-returns-new (KILL set access check: the old value is the answer)", SET_ACC, "    return old\n", "    return new\n"),
    s("PLAT5-setaccess-no-store (KILL set access check: the new value is kept)", SET_ACC, "    st.win_file_access_check = new\n", ""),
    s("PLAT5-getaccess-constant (KILL get access check: the state's field)", "_xos_get_win_file_access_check(st::XosState)::Int = st.win_file_access_check", "st.win_file_access_check", "XOS_ACCESS_OPENCLOSE"),
    s("PLAT5-state-default-access (KILL XosState: the static starts at XOS_ACCESS_OPENCLOSE)", "            0, UInt8[], false, XOS_ACCESS_OPENCLOSE,\n", "XOS_ACCESS_OPENCLOSE", "XOS_ACCESS_ACCESS"),
    # ---- exists_file_or_dir, _xos_exists --------------------------------------------------------------------------------------
    s("PLAT5-exists-dir-flag-is-file (KILL exists_file_or_dir: the DIR flag answers first)", EX_DIR, "(flags & _XOS_DIR)", "(flags & _XOS_FILE)"),
    s("PLAT5-exists-dir-on-file-answers-1 (KILL exists_file_or_dir: a file is not a directory)", EX_DIR, "            else\n                return 0\n", "            else\n                return 1\n"),
    s("PLAT5-exists-dir-on-dir-answers-0 (KILL exists_file_or_dir: a directory is one)", EX_DIR, "                return 1\n            else", "                return 0\n            else"),
    s("PLAT5-exists-file-accepts-dir (KILL exists_file_or_dir: the FILE flag refuses a directory)", EX_FILE, "                return 0\n            end\n        end\n\n        return 1", "                return 1\n            end\n        end\n\n        return 1"),
    s("PLAT5-exists-file-flag-ignored (KILL exists_file_or_dir: the FILE flag is tested)", EX_FILE, "(flags & _XOS_FILE) != 0", "(flags & _XOS_FILE) == 0"),
    s("PLAT5-exists-present-answers-0 (KILL exists_file_or_dir: an existing path with no flag is 1)", EX_FILE, "        return 1\n    end\n\n    return 0\n", "        return 0\n    end\n\n    return 0\n"),
    s("PLAT5-exists-missing-answers-1 (KILL exists_file_or_dir: a missing path is 0)", EX_FILE, "    end\n\n    return 0\nend\n", "    end\n\n    return 1\nend\n"),
    s("PLAT5-exists-attributes-inverted (KILL exists_file_or_dir: INVALID_FILE_ATTRIBUTES is the missing case)", "    a = w.get_file_attributes(path)\n    if a !== nothing\n", "a !== nothing", "a === nothing"),
    s("PLAT5-xexists-conv-fail-0 (KILL _xos_exists: -1 when the name does not convert)", "    buf === nothing && return -1\n    return exists_file_or_dir(w, buf, flags)\n", "return -1", "return 0"),
    s("PLAT5-xexists-flags-file (KILL _xos_exists: the flags are the caller's)", "    return exists_file_or_dir(w, buf, flags)\n", "buf, flags", "buf, _XOS_FILE"),
    # ---- _xos_access_dir, _xos_chmod ------------------------------------------------------------------------------------------
    s("PLAT5-accessdir-no-errno (KILL _xos_access_dir: errno is `_waccess`'s)", AD_RET, "_xos_crt(st, w.waccess(buf, mode))", "w.waccess(buf, mode)[1]"),
    s("PLAT5-accessdir-mode-fok (KILL _xos_access_dir: the mode as it is)", AD_RET, "w.waccess(buf, mode)", "w.waccess(buf, XOS_F_OK)"),
    s("PLAT5-chmod-mode-zero (KILL _xos_chmod: the mode as it is)", CH_RET, "w.wchmod(buf, mode)", "w.wchmod(buf, 0)"),
    s("PLAT5-chmod-no-errno (KILL _xos_chmod: errno is `_wchmod`'s)", CH_RET, "_xos_crt(st, w.wchmod(buf, mode))", "w.wchmod(buf, mode)[1]"),
    # ---- _xos_access ----------------------------------------------------------------------------------------------------------
    s("PLAT5-access-fok-not-shortcut (KILL _xos_access: F_OK goes straight to _waccess)", "    if mode == XOS_F_OK || st.win_file_access_check == XOS_ACCESS_ACCESS\n", "mode == XOS_F_OK || ", ""),
    s("PLAT5-access-mode-access-no-shortcut (KILL _xos_access: the mode ACCESS answers _waccess)", "    if mode == XOS_F_OK || st.win_file_access_check == XOS_ACCESS_ACCESS\n", " || st.win_file_access_check == XOS_ACCESS_ACCESS", ""),
    s("PLAT5-access-openclose-inverted (KILL _xos_access: only the mode OPENCLOSE opens and closes)", "    if st.win_file_access_check == XOS_ACCESS_OPENCLOSE\n", "==", "!="),
    s("PLAT5-access-dir-is-file (KILL _xos_access: a directory goes to _waccess, a file is opened)", "        if exists_file_or_dir(w, buf, _XOS_DIR) != 0\n", "_XOS_DIR", "_XOS_FILE"),
    s("PLAT5-access-x-not-read (KILL _xos_access: X_OK is read access)", "            rmode |= XOS_R_OK\n", "rmode |= XOS_R_OK", "rmode |= 0"),
    s("PLAT5-access-rdwr-any (KILL _xos_access: both R_OK and W_OK make _O_RDWR)", "        if (rmode & (XOS_R_OK | XOS_W_OK)) == (XOS_R_OK | XOS_W_OK)\n", "==", "!="),
    s("PLAT5-access-read-is-rdwr (KILL _xos_access: R_OK alone is _O_RDONLY)", "            m = XOS_O_RDONLY\n", "XOS_O_RDONLY", "XOS_O_RDWR"),
    s("PLAT5-access-write-is-rdonly (KILL _xos_access: the rest is _O_WRONLY)", "            m = XOS_O_WRONLY\n", "XOS_O_WRONLY", "XOS_O_RDONLY"),
    s("PLAT5-access-open-original-mode (KILL _xos_access: the flag is the computed `m`)", "        fd = _xos_crt(st, w.wopen(buf, m, 0))\n", "buf, m, 0", "buf, mode, 0"),
    s("PLAT5-access-no-close (KILL _xos_access: `_close(fd)`)", "        if fd >= 0\n            w.close_fd(fd)\n            return 0\n", "            w.close_fd(fd)\n", ""),
    s("PLAT5-access-fd-gt-0 (KILL _xos_access: descriptor 0 is a valid one; needs the fd-0 row)", "        if fd >= 0\n            w.close_fd(fd)\n", "fd >= 0", "fd > 0"),
    s("PLAT5-access-open-fail-0 (KILL _xos_access: a failed open is -1)", "            w.close_fd(fd)\n            return 0\n        end\n        return -1\n", "        return -1\n", "        return 0\n"),
    s("PLAT5-access-invalid-function-fails (KILL _xos_access: ERROR_INVALID_FUNCTION falls back to _waccess)", "        if err == XOS_ERROR_INVALID_FUNCTION\n            return _xos_access_simple(st, w, buf, mode, token, imp_token)\n", "return _xos_access_simple(st, w, buf, mode, token, imp_token)", "return -1"),
    s("PLAT5-access-other-error-simple (KILL _xos_access: another error is ENOENT and -1)", "        elseif err != XOS_ERROR_INSUFFICIENT_BUFFER\n            st.errno = XOS_ENOENT\n            return -1\n", "            st.errno = XOS_ENOENT\n            return -1\n", "            return _xos_access_simple(st, w, buf, mode, token, imp_token)\n"),
    s("PLAT5-access-other-error-eacces (KILL _xos_access: errno ENOENT)", "            st.errno = XOS_ENOENT\n            return -1\n        end\n\n        ok, _ =", "XOS_ENOENT", "XOS_EACCES"),
    s("PLAT5-access-small-error-is-buffer (KILL _xos_access: INSUFFICIENT_BUFFER reads again)", "        elseif err != XOS_ERROR_INSUFFICIENT_BUFFER\n", "!=", "=="),
    s("PLAT5-access-first-size (KILL _xos_access: the descriptor buffer starts at 512 bytes)", "    ok, sd_size = w.get_file_security(buf, 512)\n", "512", "256"),
    s("PLAT5-access-second-size (KILL _xos_access: the second read asks the size that was reported)", "        ok, _ = w.get_file_security(buf, sd_size)\n", "sd_size", "512"),
    s("PLAT5-access-second-fail-minus (KILL _xos_access: a failed second read falls back to _waccess)", "        ok || return _xos_access_simple(st, w, buf, mode, token, imp_token)\n", "_xos_access_simple(st, w, buf, mode, token, imp_token)", "-1"),
    s("PLAT5-access-wok-tests-read (KILL _xos_access: the read-only check is for W_OK)", "    if (mode & XOS_W_OK) != 0\n        if _xos_crt(st, w.waccess(buf, XOS_W_OK)) < 0       # read-only bit set\n", "(mode & XOS_W_OK)", "(mode & XOS_R_OK)"),
    s("PLAT5-access-wok-refusal-0 (KILL _xos_access: the refusal is -1)", "            return _xos_access_out(w, token, imp_token, -1)\n", "_xos_access_out(w, token, imp_token, -1)", "_xos_access_out(w, token, imp_token, 0)"),
    s("PLAT5-access-no-token-error-eq (KILL _xos_access: only ERROR_NO_TOKEN tries the process token)", "        w.get_last_error() != XOS_ERROR_NO_TOKEN &&\n            return _xos_access_simple(st, w, buf, mode, token, imp_token)\n", "!=", "=="),
    s("PLAT5-access-process-token-ignored (KILL _xos_access: no process token is simple)", "        token[] == C_NULL && return _xos_access_simple(st, w, buf, mode, token, imp_token)\n", "token[] == C_NULL && return _xos_access_simple(st, w, buf, mode, token, imp_token)", "nothing"),
    s("PLAT5-access-dup-ignored (KILL _xos_access: a failed duplicate is simple)", "    imp_token[] == C_NULL && return _xos_access_simple(st, w, buf, mode, token, imp_token)\n", "imp_token[] == C_NULL && return _xos_access_simple(st, w, buf, mode, token, imp_token)", "nothing"),
    s("PLAT5-access-read-bit-write (KILL _xos_access: R_OK is GENERIC_READ)", "    (mode & XOS_R_OK) != 0 && (desired_access |= XOS_GENERIC_READ)\n", "XOS_GENERIC_READ", "XOS_GENERIC_WRITE"),
    s("PLAT5-access-write-bit-exec (KILL _xos_access: W_OK is GENERIC_WRITE)", "    (mode & XOS_W_OK) != 0 && (desired_access |= XOS_GENERIC_WRITE)\n", "XOS_GENERIC_WRITE", "XOS_GENERIC_EXECUTE"),
    s("PLAT5-access-exec-bit-read (KILL _xos_access: X_OK is GENERIC_EXECUTE)", "    (mode & XOS_X_OK) != 0 && (desired_access |= XOS_GENERIC_EXECUTE)\n", "XOS_GENERIC_EXECUTE", "XOS_GENERIC_READ"),
    s("PLAT5-access-unmapped-mask (KILL _xos_access: MapGenericMask)", "    desired_access = w.map_generic_mask(desired_access)\n", "w.map_generic_mask(desired_access)", "desired_access"),
    s("PLAT5-access-check-ignored (KILL _xos_access: a failed AccessCheck is simple)", "    access_status === nothing &&\n        return _xos_access_simple(st, w, buf, mode, token, imp_token)\n", "access_status === nothing &&\n        return _xos_access_simple(st, w, buf, mode, token, imp_token)", "nothing"),
    s("PLAT5-access-status-inverted (KILL _xos_access: a granted access is 0)", "    return _xos_access_out(w, token, imp_token, access_status ? 0 : -1)\n", "? 0 : -1", "? -1 : 0"),
    s("PLAT5-access-no-close-imp (KILL _xos_access: `out:` closes imp_token)", "    imp_token[] != C_NULL && w.close_handle(imp_token[])\n", "imp_token[] != C_NULL && w.close_handle(imp_token[])", "nothing"),
    s("PLAT5-access-no-close-token (KILL _xos_access: `out:` closes token)", "    token[] != C_NULL && w.close_handle(token[])\n", "token[] != C_NULL && w.close_handle(token[])", "nothing"),
    s("PLAT5-access-simple-no-finish (KILL _xos_access: `simple:` goes through `out:`)", "    return _xos_access_out(w, token, imp_token, _xos_crt(st, w.waccess(buf, mode)))\n", "_xos_access_out(w, token, imp_token, _xos_crt(st, w.waccess(buf, mode)))", "_xos_crt(st, w.waccess(buf, mode))"),
    # ---- _xos_remove ----------------------------------------------------------------------------------------------------------
    s("PLAT5-remove-first-inverted (KILL _xos_remove: a successful _wremove is 0)", "    if _xos_crt(st, w.wremove(buf)) == 0\n", "== 0", "!= 0"),
    s("PLAT5-remove-errno-enoent (KILL _xos_remove: only EACCES retries)", "    if st.errno == XOS_EACCES  ", "XOS_EACCES", "XOS_ENOENT"),
    s("PLAT5-remove-invalid-attrs-zero (KILL _xos_remove: INVALID_FILE_ATTRIBUTES has the read-only bit)", "        atts = a === nothing ? UInt32(XOS_INVALID_FILE_ATTRIBUTES) : UInt32(a)\n", "UInt32(XOS_INVALID_FILE_ATTRIBUTES)", "UInt32(0)"),
    s("PLAT5-remove-readonly-inverted (KILL _xos_remove: only a read-only file is retried)", "        if (atts & XOS_FILE_ATTRIBUTE_READONLY) != 0\n", "!=", "=="),
    s("PLAT5-remove-bit-not-cleared (KILL _xos_remove: the read-only bit is cleared)", RM_RW, "atts & ~UInt32(XOS_FILE_ATTRIBUTE_READONLY)", "atts"),
    s("PLAT5-remove-no-set (KILL _xos_remove: SetFileAttributes before DeleteFile)", RM_RW, "            w.set_file_attributes(buf, rwatts)\n", ""),
    s("PLAT5-remove-no-restore (KILL _xos_remove: the attributes are put back)", RM_RW, "            w.set_file_attributes(buf, atts)\n", ""),
    s("PLAT5-remove-delete-ok-minus (KILL _xos_remove: a deleted file is 0)", "            w.delete_file(buf) && return 0\n", "return 0", "return -1"),
    # ---- _xos_rename ----------------------------------------------------------------------------------------------------------
    s("PLAT5-rename-swapped (KILL _xos_rename: MoveFileEx(osold, osnew))", "    w.move_file_ex(osold, osnew) && return 0\n", "osold, osnew", "osnew, osold"),
    s("PLAT5-rename-errno-enoent (KILL _xos_rename: EPERM)", RN_ERR, "XOS_EPERM", "XOS_ENOENT"),
    s("PLAT5-rename-fail-0 (KILL _xos_rename: a failed move is -1)", RN_ERR, "return -1", "return 0"),
    s("PLAT5-rename-no-new-skip (KILL _xos_rename: the new name converts only after the old one did)", RN_CONV, "osold === nothing ? nothing : ", ""),
    s("PLAT5-rename-checks-old-only (KILL _xos_rename: a new name that does not convert is -1)", RN_CONV, "(osold === nothing || osnew === nothing)", "(osold === nothing)"),
    # ---- _xos_file_size, _xos_get_file_time -----------------------------------------------------------------------------------
    s("PLAT5-filesize-shift-16 (KILL _xos_file_size: the high word is shifted by 32)", FS_SIZE, "* 8", "* 2"),
    s("PLAT5-filesize-low-is-high (KILL _xos_file_size: nFileSizeLow is added)", FS_SIZE, "size += UInt64(info[2])", "size += UInt64(info[1])"),
    s("PLAT5-filesize-no-errno (KILL _xos_file_size: ENOENT)", FS_ERR, "    st.errno = XOS_ENOENT\n", ""),
    s("PLAT5-time-conv-fail-minus (KILL _xos_get_file_time: the C returns false, 0, for a name that does not convert)", "    wfile === nothing && return (0, 0.0)  ", "(0, 0.0)", "(-1, 0.0)"),
    s("PLAT5-time-create-is-modified (KILL _xos_get_file_time: CREATE selects :create)", "            wt = w.get_file_time(hFile, :create)\n", ":create", ":modified"),
    s("PLAT5-time-access-is-create (KILL _xos_get_file_time: ACCESS selects :access)", "            wt = w.get_file_time(hFile, :access)\n", ":access", ":create"),
    s("PLAT5-time-modified-is-access (KILL _xos_get_file_time: MODIFIED selects :modified)", "            wt = w.get_file_time(hFile, :modified)\n", ":modified", ":access"),
    s("PLAT5-time-no-close (KILL _xos_get_file_time: CloseHandle)", "        w.close_handle(hFile)\n\n        if wt !== nothing\n", "        w.close_handle(hFile)\n\n", "\n"),
    s("PLAT5-time-high-scale (KILL _xos_get_file_time: the high word is worth 2^32 ticks)", GT_CALC, "4294967296.0", "65536.0"),
    s("PLAT5-time-low-minus (KILL _xos_get_file_time: the low word is added)", GT_CALC, "t += Float64(wt[2])", "t -= Float64(wt[2])"),
    s("PLAT5-time-epoch-plus (KILL _xos_get_file_time: the epoch is subtracted)", GT_CALC, "t -= XOS_SEC", "t += XOS_SEC"),
    s("PLAT5-time-no-posix-error (KILL _xos_get_file_time: errno from the Win32 error)", GT_TAIL, "    set_posix_error(st, w.get_last_error())\n\n", ""),
    s("PLAT5-time-unknown-selector-quiet (KILL _xos_get_file_time: assert(0) is an ArgumentError)", "            throw(ArgumentError(\"_xos_get_file_time: unknown time $which\"))", "throw(ArgumentError(\"_xos_get_file_time: unknown time $which\"))", "wt = nothing"),
    s("PLAT5-time-handle-always (KILL _xos_get_file_time: a CreateFileW failure is the error exit)", "    hFile = w.create_file_for_time(wfile)\n    if hFile !== nothing\n", "hFile !== nothing", "true"),
    s("PLAT5-time-wt-always (KILL _xos_get_file_time: a GetFileTime failure is the error exit)", "        if wt !== nothing\n            t = Float64", "wt !== nothing", "true"),
    # ---- xos_opendir, xos_closedir, xos_readdir -------------------------------------------------------------------------------
    s("PLAT5-opendir-full-length (KILL xos_opendir: PATH_MAX-2 leaves room for the star)", OD_HEAD, "XOS_PATH_MAX - 2", "XOS_PATH_MAX"),
    s("PLAT5-opendir-no-errno (KILL xos_opendir: ENAMETOOLONG)", OD_HEAD, "        st.errno = XOS_ENAMETOOLONG\n", "",
      equivalent="src/os/windows/uxnt.jl:381 and :582: every `nothing` of `_xos_os_filenameW` already leaves errno = ENAMETOOLONG"),
    s("PLAT5-opendir-backslash-kept (KILL xos_opendir: the trailing backslash is not doubled)", "        len -= 1\n    end\n    pattern", "len -= 1", "len -= 0"),
    s("PLAT5-opendir-pattern-star-only (KILL xos_opendir: the pattern is dir\\*)", "    pattern = vcat(buf[1:len], _xos_u16(\"\\\\*\"))\n", "\"\\\\*\"", "\"*\""),
    s("PLAT5-opendir-access-inverted (KILL xos_opendir: an unreadable directory is NULL)", OD_FIND, "XOS_R_OK)) != 0", "XOS_R_OK)) == 0"),
    s("PLAT5-opendir-access-write (KILL xos_opendir: the access test is R_OK)", OD_FIND, "XOS_R_OK", "XOS_W_OK"),
    s("PLAT5-opendir-access-pattern (KILL xos_opendir: the access test is of the directory, not the pattern)", OD_FIND, "buf[1:len], XOS_R_OK", "pattern, XOS_R_OK"),
    s("PLAT5-opendir-unreadable-stream (KILL xos_opendir: NULL for an unreadable directory)", OD_FIND, "            xos_closedir(w, dp)\n            return nothing\n", "            xos_closedir(w, dp)\n            return dp\n"),
    s("PLAT5-opendir-no-data (KILL xos_opendir: the first entry is the find data)", OD_FIND, "        dp.data = r[2]\n", ""),
    s("PLAT5-opendir-handle-reset", "        dp.handle = XOS_INVALID_HANDLE_VALUE\n\n        if _xos_crt", "        dp.handle = XOS_INVALID_HANDLE_VALUE\n\n", "",
      equivalent="src/os/windows/uxnt.jl:117 (XosDir()) starts with `handle = XOS_INVALID_HANDLE_VALUE`, so the assignment in xos_opendir (line 1357) writes what is there"),
    s("PLAT5-opendir-first-reset", "    dp.first = true\n    r = w.find_first_file_ex(pattern)\n", "    dp.first = true\n", "",
      equivalent="src/os/windows/uxnt.jl:117 (XosDir()) starts with `first = true`, and nothing between the constructor and xos_opendir line 1354 reads it"),
    s("PLAT5-closedir-find-close-always (KILL xos_closedir: FindClose only for a real handle)", "        if dp.handle != XOS_INVALID_HANDLE_VALUE\n            w.find_close(dp.handle)\n", "dp.handle != XOS_INVALID_HANDLE_VALUE", "true"),
    s("PLAT5-closedir-no-find-close (KILL xos_closedir: FindClose)", "            w.find_close(dp.handle)\n", "w.find_close(dp.handle)", "nothing"),
    s("PLAT5-closedir-stream-minus (KILL xos_closedir: a closed stream is 0)", "        return 0\n    end\n\n    return -1\nend\n\n# PORT: uxnt.c readdir", "        return 0\n", "        return -1\n"),
    s("PLAT5-readdir-first-kept (KILL xos_readdir: the first call clears `first`)", "        dp.first = false\n", "dp.first = false", "nothing"),
    s("PLAT5-readdir-no-handle-check (KILL xos_readdir: a stream without a handle is NULL)", "        dp.handle == XOS_INVALID_HANDLE_VALUE && return nothing\n", "dp.handle == XOS_INVALID_HANDLE_VALUE && return nothing", "nothing"),
    s("PLAT5-readdir-next-ignored (KILL xos_readdir: FindNextFile failing is NULL)", "        nxt === nothing && return nothing\n", "nxt === nothing && return nothing", "nothing"),
    s("PLAT5-readdir-data-kept (KILL xos_readdir: the next name replaces the data)", "        dp.data = nxt\n", "dp.data = nxt", "nothing"),
    s("PLAT5-readdir-dirent-1024 (KILL xos_readdir: d_name holds DIRENT_MAX+1 bytes)", "    r = wcstoutf8(st, dp.data, XOS_DIRENT_MAX + 1)\n", "XOS_DIRENT_MAX + 1", "XOS_DIRENT_MAX"),
    s("PLAT5-readdir-nofit-empties (KILL xos_readdir: a name that does not fit leaves d_name as it was)", "    r !== nothing && (dp.d_name = r)\n", "r !== nothing && (dp.d_name = r)", "dp.d_name = something(r, UInt8[])"),
    # ---- _xos_chdir, _xos_mkdir, _xos_rmdir, _xos_getcwd ----------------------------------------------------------------------
    s("PLAT5-chdir-keeps-prefix (KILL _xos_chdir: the prefix is not passed on)", CD_END, "(_xos_win_prefix_length(buf) + 1):end", "1:end"),
    s("PLAT5-chdir-prefix-plus-2 (KILL _xos_chdir: exactly the prefix length is skipped)", CD_END, "(_xos_win_prefix_length(buf) + 1):end", "(_xos_win_prefix_length(buf) + 2):end"),
    s("PLAT5-chdir-no-errno (KILL _xos_chdir: ENOENT)", CD_END, "    st.errno = XOS_ENOENT\n", ""),
    s("PLAT5-chdir-ok-minus (KILL _xos_chdir: success is 0)", CD_END, "&& return 0", "&& return -1"),
    s("PLAT5-mkdir-no-errno (KILL _xos_mkdir: errno is `_wmkdir`'s)", "    return _xos_crt(st, w.wmkdir(buf))\n", "_xos_crt(st, w.wmkdir(buf))", "w.wmkdir(buf)[1]"),
    s("PLAT5-rmdir-no-errno (KILL _xos_rmdir: errno is `_wrmdir`'s)", "    return _xos_crt(st, w.wrmdir(buf))\n", "_xos_crt(st, w.wrmdir(buf))", "w.wrmdir(buf)[1]"),
    s("PLAT5-getcwd-no-long-name (KILL _xos_getcwd: the on-disk case of every component)", "            return _xos_canonical_filenameW(st, buf1, len)\n", "buf1", "buf0"),
    s("PLAT5-getcwd-len-wider (KILL _xos_getcwd: the canonical form must fit len)", "            return _xos_canonical_filenameW(st, buf1, len)\n", "buf1, len", "buf1, len + 1000"),
    s("PLAT5-getcwd-null-always (KILL _xos_getcwd: a failed _wgetcwd is NULL)", "    buf0 = w.wgetcwd()\n    if buf0 !== nothing\n", "buf0 !== nothing", "true"),
    # ---- _xos_getenv, _xos_setenv, _xos_unsetenv ------------------------------------------------------------------------------
    s("PLAT5-getenv-empty-ok (KILL _xos_getenv: an empty value is -1)", "    if val !== nothing && !isempty(val)\n", " && !isempty(val)", ""),
    s("PLAT5-getenv-no-cut-at-zero", GE_MAIN, "valp = _xos_wcsbytes(val) ", "valp = val ",
      equivalent="src/os/windows/uxnt.jl:317 and :334: both consumers of `valp`, wcstoutf8 and wcutf8len, stop at the first 0 unit, so cutting it first changes nothing"),
    s("PLAT5-getenv-len-plus-1 (KILL _xos_getenv: rc is the byte length, no terminator)", GE_MAIN, "length(_xos_cstrbytes(buf))", "length(buf) + 1"),
    s("PLAT5-getenv-len-cstr", GE_MAIN, "length(_xos_cstrbytes(buf))", "length(buf)",
      equivalent="src/os/windows/uxnt.jl:317: wcstoutf8 stops at the first 0 unit and writes no 0 byte, so `buf` holds none and the C's strlen is its length"),
    s("PLAT5-getenv-nofit-zero (KILL _xos_getenv: the length that is needed)", GE_MAIN, "(wcutf8len(valp), UInt8[])", "(0, UInt8[])"),
    s("PLAT5-getenv-buflen-plus (KILL _xos_getenv: buflen holds the text and its 0)", GE_MAIN, "wcstoutf8(st, valp, buflen)", "wcstoutf8(st, valp, buflen + 1)"),
    s("PLAT5-getenv-unset-zero (KILL _xos_getenv: an unset variable is -1)", "    end\n\n    return (-1, UInt8[])\nend\n\n# PORT: uxnt.c _xos_setenv\n", "(-1, UInt8[])", "(0, UInt8[])"),
    s("PLAT5-setenv-overwrite-inverted (KILL _xos_setenv: without overwrite a defined variable is kept)", "    if overwrite == 0 && w.get_environment_variable(nm) !== nothing\n", "overwrite == 0", "overwrite != 0"),
    s("PLAT5-setenv-defined-inverted (KILL _xos_setenv: without overwrite an unset variable is set)", "    if overwrite == 0 && w.get_environment_variable(nm) !== nothing\n", "!== nothing", "=== nothing"),
    s("PLAT5-setenv-overwrite-ignored (KILL _xos_setenv: overwrite sets whatever is there)", "    if overwrite == 0 && w.get_environment_variable(nm) !== nothing\n", "overwrite == 0 && ", ""),
    s("PLAT5-setenv-wlen-short (KILL _xos_setenv: the buffer holds the units and the 0)", "        wlen = utf8_wcslen(value, length(_xos_cstrbytes(value))) + 1\n", " + 1", ""),
    s("PLAT5-setenv-assert-removed", "        val === nothing && throw(AssertionError(\"s==val\"))\n", "val === nothing && throw(AssertionError(\"s==val\"))", "nothing",
      equivalent="src/os/windows/uxnt.jl:1488-1489: `wlen` is utf8_wcslen(value, strlen) + 1, the exact room _xos_utf8towcs needs, so the second conversion cannot answer `nothing`"),
    s("PLAT5-setenv-set-ok-minus (KILL _xos_setenv: a set variable is 0)", SE_TAIL, "rc && return 0", "rc && return -1"),
    s("PLAT5-unsetenv-and (KILL _xos_unsetenv: success reads no last error)", UE_BODY, "nothing) ||", "nothing) &&"),
    s("PLAT5-unsetenv-not-found-inverted (KILL _xos_unsetenv: ERROR_ENVVAR_NOT_FOUND is success)", UE_BODY, "== XOS_ERROR_ENVVAR_NOT_FOUND", "!= XOS_ERROR_ENVVAR_NOT_FOUND"),
    # ---- OPENSSL_Applink --------------------------------------------------------------------------------------------------------
    s("PLAT5-applink-always-lookup (KILL OPENSSL_Applink: looked up once)", AL, "!st.applink_done", "true"),
    s("PLAT5-applink-done-not-set (KILL OPENSSL_Applink: a failed lookup is remembered)", "        st.applink_done = true\n", "st.applink_done = true", "nothing"),
    s("PLAT5-applink-proc-without-module (KILL OPENSSL_Applink: GetProcAddress needs the module)", AL, "mod !== nothing && (", "("),
    s("PLAT5-applink-report-and (KILL OPENSSL_Applink: a module without the function is reported)", AL, "mod === nothing || st.f == C_NULL", "mod === nothing && st.f == C_NULL"),
    s("PLAT5-applink-module-name (KILL OPENSSL_Applink: the module is ssl4pl)", AL, "\"ssl4pl\"", "\"ssl\""),
    s("PLAT5-applink-proc-name (KILL OPENSSL_Applink: the function is OPENSSL_Applink)", AL, "get_proc_address(mod, \"OPENSSL_Applink\")", "get_proc_address(mod, \"Applink\")"),
    s("PLAT5-applink-no-chain (KILL OPENSSL_Applink: the found function is called)", "    st.f != C_NULL && return call_applink(st.f)\n", "return call_applink(st.f)", "return nothing"),
]


# ---- pieces 1-3: UTF-8, errno, conversions, home, names, the on-disk case, the directory cache, same_file ----------------------
HOME1 = "            if h !== nothing && !isempty(h) && existsAndWriteableDir(w, h)\n"
UNCF = "        full = w.get_full_path_name(buf)\n        rc = full === nothing ? 0 : _xos_gfpn_rc(length(full), len)\n        if rc <= len\n"
UNCR = "                UInt16[0x005c],\n                length(to) >= 2 ? to[3:end] : UInt16[]\n"
CANON = "        push!(xname, (_xos_w(spec, 1) - 0x20) % UInt8)       # toupper\n"
SAME = "    if _xos_cstrbytes(p1) == _xos_cstrbytes(p2)\n        return 1\n    else\n"
CFI = "            rc = info1[1] == info2[1] && info1[2] == info2[2] && info1[3] == info2[3]\n"
PIECE123 = [
    # ---- helpers and constants ------------------------------------------------------------------------------------------------
    s("PLAT5-const-path-max (KILL the ENAMETOOLONG bounds: PATH_MAX is 32768)", "const XOS_PATH_MAX = 32768", "32768", "32767"),
    s("PLAT5-const-dirent-max (KILL xos_readdir: DIRENT_MAX is 256*4)", "const XOS_DIRENT_MAX = 256 * 4", "256 * 4", "256 * 3"),
    s("PLAT5-const-dircache-size (KILL dircache_hash: DIRCACHE_SIZE is 128)", "const XOS_DIRCACHE_SIZE = 128", "128", "64"),
    s("PLAT5-const-epoch (KILL _xos_get_file_time: the epoch offset)", "const XOS_SEC_TO_UNIX_EPOCH = 11644473600.0", "11644473600.0", "11644473601.0"),
    s("PLAT5-cstrbytes-cut (KILL _xos_cstrbytes: the bytes before the first 0)", "    return n === nothing ? b : b[1:(n - 1)]\n", "(n - 1)", "n"),
    s("PLAT5-wcsbytes-cut (KILL _xos_wcsbytes: the units before the first 0)", "    return n === nothing ? s : s[1:(n - 1)]\n", "(n - 1)", "n"),
    s("PLAT5-wcsicmp-sign (KILL _xos_wcsicmp: the sign of the first difference)", "        c != d && return c < d ? -1 : 1\n", "-1 : 1", "1 : -1"),
    s("PLAT5-crt-no-errno (KILL _xos_crt: errno is the CRT's)", "    st.errno = r[2]\n    return r[1]\n", "    st.errno = r[2]\n", ""),
    s("PLAT5-wchar-get-pair (KILL _xos_get_wchar: a lead and a trail make one character)", "    if IS_UTF16_LEAD(c) && IS_UTF16_TRAIL(_xos_w(s, i))\n", "&&", "||"),
    s("PLAT5-fits-bound (KILL _xos_fits_utf8: o + bytes <= e)", "(o + utf8_code_bytes(c) <= e)", "<= e", "< e"),
    s("PLAT5-issep-slash (KILL _xos_issep: both separators)", "@inline _xos_issep(c::Int)::Bool = c == Int('/') || c == Int('\\\\')\n", "c == Int('/') || ", ""),
    # ---- utf8.c ----------------------------------------------------------------------------------------------------------------
    s("PLAT5-utf8get-cont-mask (KILL _xos_utf8_get_char: a continuation byte is 10xxxxxx)", "(_xos_b(b, i + k) & 0xc0) == 0x80", "& 0xc0)", "& 0x80)"),
    s("PLAT5-utf8get-2byte-shift (KILL _xos_utf8_get_char: 2-byte form)", "((c0 & 0x1f) << 6)", "<< 6", "<< 5"),
    s("PLAT5-utf8get-6byte-shift (KILL _xos_utf8_get_char: 6-byte form)", "((c0 & 0x1) << 30)", "<< 30", "<< 29"),
    s("PLAT5-utf8get-5byte-lead (KILL _xos_utf8_get_char: the 5-byte lead is 111110xx)", "    if (c0 & 0xfc) == 0xf8 && _xos_cont(in, i, 1)", "0xfc", "0xf8"),
    s("PLAT5-utf8get-error-value (KILL _xos_utf8_get_char: a bad byte is its own value)", "    return (i + 1, c0 & 0xff)  ", "c0 & 0xff", "0xfffd"),
    s("PLAT5-utf8put-2byte-bound (KILL _xos_utf8_put_char: 0x800 takes three bytes)", "    elseif chr < 0x800\n", "<", "<="),
    s("PLAT5-utf8put-3byte-bound (KILL _xos_utf8_put_char: 0x10000 takes four bytes)", "    elseif chr < 0x10000\n", "<", "<="),
    # ---- set_posix_error, the converters ---------------------------------------------------------------------------------------
    s("PLAT5-posix-denied (KILL set_posix_error: ACCESS_DENIED is EACCES)", "        error = XOS_EACCES\n", "XOS_EACCES", "XOS_ENOENT"),
    s("PLAT5-posix-notfound (KILL set_posix_error: FILE_NOT_FOUND is ENOENT)", "        error = XOS_ENOENT\n", "XOS_ENOENT", "XOS_EACCES"),
    s("PLAT5-posix-sharing (KILL set_posix_error: SHARING_VIOLATION is EAGAIN)", "        error = XOS_EAGAIN\n", "XOS_EAGAIN", "XOS_EEXIST"),
    s("PLAT5-posix-exists (KILL set_posix_error: ALREADY_EXISTS is EEXIST)", "        error = XOS_EEXIST\n", "XOS_EEXIST", "XOS_EAGAIN"),
    s("PLAT5-posix-default (KILL set_posix_error: any other code is 0)", "    error = 0\n    if win_error", "error = 0", "error = 1"),
    s("PLAT5-wcstoutf8-limit (KILL wcstoutf8: len-1 bytes at most)", "    out = UInt8[]\n    e = len - 1\n", "len - 1", "len"),
    s("PLAT5-wcutf8len-ascii (KILL wcutf8len: an ASCII unit is one byte)", "        if c < 0x80\n            len += 1\n", "len += 1", "len += 2"),
    s("PLAT5-wcutf8len-multi (KILL wcutf8len: a long character is its encoding)", "            len += length(o)\n", "length(o)", "length(o) + 1"),
    s("PLAT5-utf8towcs-limit (KILL _xos_utf8towcs: len units hold the text and its 0)", "        if length(out) + wl >= len\n", ">=", ">"),
    s("PLAT5-utf8towcs-pair (KILL _xos_utf8towcs: a character past 0xffff is two units)", "        wl = wc <= 0xffff ? 1 : 2\n", "<= 0xffff", "< 0xffff"),
    s("PLAT5-wcslen-pair (KILL utf8_wcslen: a character past 0xffff is two units)", "        chr > 0xffff && (l += 1)\n", ">", ">="),
    # ---- home -------------------------------------------------------------------------------------------------------------------
    s("PLAT5-dirwritable-readonly (KILL existsAndWriteableDir: the read-only bit refuses)", "            if (a & XOS_FILE_ATTRIBUTE_READONLY) == 0\n", "== 0", "!= 0"),
    s("PLAT5-dirwritable-dirbit (KILL existsAndWriteableDir: it must be a directory)", "        if (a & XOS_FILE_ATTRIBUTE_DIRECTORY) != 0\n            if (a & XOS_FILE_ATTRIBUTE_READONLY)", "!= 0", "== 0"),
    s("PLAT5-home-name-home (KILL _xos_home: the variable HOME)", "_xos_u16(\"HOME\")", "\"HOME\"", "\"HOMX\""),
    s("PLAT5-home-name-userprofile (KILL _xos_home: the variable USERPROFILE)", "_xos_u16(\"USERPROFILE\")", "\"USERPROFILE\"", "\"USERPROFIL\""),
    s("PLAT5-home-drive-path-order (KILL _xos_home: HOMEDRIVE then HOMEPATH)", "                    tmp = vcat(d, p)\n", "vcat(d, p)", "vcat(p, d)"),
    s("PLAT5-home-drive-no-root (KILL _xos_home: HOMEDRIVE alone gets a backslash)", "                    tmp = vcat(d, _xos_u16(\"\\\\\"))\n", "vcat(d, _xos_u16(\"\\\\\"))", "copy(d)"),
    s("PLAT5-home-both-or (KILL _xos_home: HOMEDRIVE and HOMEPATH both set)", "                if haved && havep ", "haved && havep", "haved || havep"),
    s("PLAT5-home-drive-letter (KILL _xos_home: the drive letter of _getdrive, A=1)", "(drv - 1 + Int('a'))", "drv - 1 + Int('a')", "drv + Int('a')"),
    s("PLAT5-home-drive-root (KILL _xos_home: the drive root is `x:\\`)", "_xos_u16(\":\\\\\")", "\":\\\\\"", "\":\""),
    s("PLAT5-home-always (KILL _xos_home: computed once)", "    if !st.home_done\n        h = w.get_environment_variable", "!st.home_done", "true"),
    s("PLAT5-home-copy-p", "                    tmp = copy(p)\n", "copy(p)", "p",
      equivalent="src/os/windows/uxnt.jl:610: `_xos_canonical_filenameW` only reads `spec`, so sharing `p` instead of a copy cannot be seen"),
    s("PLAT5-home-copy-wd", "                        tmp = copy(wd)\n", "copy(wd)", "wd",
      equivalent="src/os/windows/uxnt.jl:610: `_xos_canonical_filenameW` only reads `spec`, so sharing `wd` instead of a copy cannot be seen"),
    # ---- name conversion --------------------------------------------------------------------------------------------------------
    s("PLAT5-uncchar-colon (KILL is_unc_char: a colon is a host character)", " || c == Int(':'))\n", " || c == Int(':')", ""),
    s("PLAT5-uncchar-ascii", "    return c < 0x80 && (isalnum", "c < 0x80 && ", "",
      equivalent="src/os/windows/uxnt.jl:453-454: every accepted unit (alnum, `.`, `:`) is already below 0x80, so the `c < 0x80` test cannot change an answer"),
    s("PLAT5-uncpath-both-seps (KILL is_unc_path: two separators lead)", "    if _xos_issep(_xos_b(q, 1)) && _xos_issep(_xos_b(q, 2))\n", "&&", "||"),
    s("PLAT5-uncpath-host-sep (KILL is_unc_path: a separator ends the host)", "        if _xos_issep(_xos_b(q, i))\n            return true\n", "return true", "return false"),
    m("PLAT5-prefix-order (KILL _xos_win_prefix_length: `\\\\?\\` is tested before `\\\\?\\UNC`, so `\\\\?\\UNC\\...` answers 4: uxnt.c:304-311)",
      "    _xos_wprefix(s, XOS_WIN_PATH_PREFIX) && return length(XOS_WIN_PATH_PREFIX)\n    _xos_wprefix(s, XOS_WIN_UNC_PREFIX) && return length(XOS_WIN_UNC_PREFIX)\n",
      "    _xos_wprefix(s, XOS_WIN_UNC_PREFIX) && return length(XOS_WIN_UNC_PREFIX)\n    _xos_wprefix(s, XOS_WIN_PATH_PREFIX) && return length(XOS_WIN_PATH_PREFIX)\n"),
    s("PLAT5-reserved-compare (KILL is_reserved_name: a case-blind match)", "        _xos_wcsicmp(name, _xos_u16(r)) == 0 && return true\n", "== 0", "!= 0"),
    s("PLAT5-removeprefix-count (KILL remove_win_prefix: exactly the prefix goes)", "    n != 0 && deleteat!(s, 1:n)\n", "1:n", "1:(n - 1)"),
    s("PLAT5-removeprefix-guard", "    n != 0 && deleteat!(s, 1:n)\n", "n != 0 && ", "",
      equivalent="src/os/windows/uxnt.jl:502: for n = 0 the call is `deleteat!(s, 1:0)`, which deletes nothing, so the guard cannot change `s`"),
    s("PLAT5-gfpn-fit (KILL _xos_gfpn_rc: a name that fills the buffer needs one more unit)", "n < size ? n : n + 1", "n < size", "n <= size"),
    s("PLAT5-osfilename-reserved (KILL _xos_os_filenameW: a reserved device name is unchanged)", "    is_reserved_name(buf) && return buf\n", "is_reserved_name(buf) && return buf", "nothing"),
    s("PLAT5-osfilename-unc-fit (KILL _xos_os_filenameW: the UNC name fits when rc <= len)", UNCF, "rc <= len", "rc < len",
      equivalent="src/os/windows/uxnt.jl:530: `_xos_gfpn_rc(n, len)` is `n < len` or `n + 1 > len`, never `len`, so `<=` is `<`"),
    s("PLAT5-osfilename-unc-third (KILL _xos_os_filenameW: the UNC name goes on from its third unit)", UNCR, "to[3:end]", "to[2:end]"),
    s("PLAT5-osfilename-unc-sep (KILL _xos_os_filenameW: the UNC prefix and a backslash)", UNCR, "0x005c", "0x002f"),
    s("PLAT5-osfilename-rc-positive (KILL _xos_os_filenameW: GetFullPathNameW answering 0 is ENAMETOOLONG)", "        if rc > 0 && rc < XOS_PATH_MAX\n", "rc > 0", "rc >= 0"),
    s("PLAT5-osfilename-relative-unc (KILL _xos_os_filenameW: a relative name that resolves to UNC)", "            if _xos_w(full, 1) == Int('\\\\') && _xos_w(full, 2) == Int('\\\\')\n", "&&", "||"),
    s("PLAT5-osfilename-drive-room (KILL _xos_os_filenameW: the drive name fits when prefix + name + 1 <= len)", "                tlen = length(full)\n                if plen + tlen + 1 <= len\n", "<= len", "< len"),
    s("PLAT5-simple-limit (KILL _xos_os_filename: len-1 bytes at most)", "    e = len - 1\n    s = 1\n    unc = false\n", "len - 1", "len"),
    s("PLAT5-simple-host-end (KILL _xos_os_filename: the end of the UNC host is kept)", "            unc && (eh = o)  ", "unc && (eh = o)", "nothing"),
    s("PLAT5-simple-unc-lead (KILL _xos_os_filename: the second separator after a lead backslash makes UNC)", "            elseif o == 1 && osname[1] == UInt8('\\\\')\n", "o == 1", "o == 2"),
    s("PLAT5-simple-dup-seps (KILL _xos_os_filename: a run of separators is one backslash)", "            elseif osname[o] != UInt8('\\\\')\n", "!=", "=="),
    s("PLAT5-simple-trailing-drive (KILL _xos_os_filename: the backslash after the drive stays)", "osname[o - 1] != UInt8(':')", "!=", "=="),
    s("PLAT5-simple-trailing-host (KILL _xos_os_filename: the backslash after the UNC host stays)", "(eh === nothing || o - 1 != eh)", "o - 1 != eh", "o != eh"),
    s("PLAT5-canonicalW-limit (KILL _xos_canonical_filenameW: e is len)", "    xname = UInt8[]\n    e = len\n", "e = len", "e = len - 1"),
    s("PLAT5-canonicalW-room (KILL _xos_canonical_filenameW: six bytes of room per character)", "        if length(xname) + 6 >= e\n", ">=", ">"),
    s("PLAT5-canonicalW-upper (KILL _xos_canonical_filenameW: a drive letter is made upper case)", CANON, "- 0x20", "- 0x10"),
    s("PLAT5-canonicalW-slash (KILL _xos_canonical_filenameW: a backslash becomes a slash)", "            c = Int('/')\n", "Int('/')", "Int('\\\\')"),
    s("PLAT5-canonical-len-ignored (KILL _xos_canonical_filename: the caller's len bounds the answer)", "    return _xos_canonical_filenameW(st, buf, len)\n", "buf, len", "buf, XOS_PATH_MAX"),
    s("PLAT5-absname-unc (KILL _xos_is_absolute_filename: two separators are absolute)", "    if _xos_issep(c0) && _xos_issep(_xos_b(spec, 2))\n", "&&", "||"),
    s("PLAT5-absname-alpha", "    if _xos_b(spec, 2) == Int(':') && (c0 & 0x80) == 0 && isalpha\n", " && (c0 & 0x80) == 0", "",
      equivalent="src/os/windows/uxnt.jl:649: `isalpha` is true only for the ASCII letters, which have the 0x80 bit clear, so the test of the bit cannot change an answer"),
    # ---- the on-disk case --------------------------------------------------------------------------------------------------------
    s("PLAT5-dot-one (KILL is_dot_component: `.` is one unit)", "    return (stop - start == 1 && _xos_w(v, start) == Int('.')) ||\n", "== 1", "== 2"),
    s("PLAT5-lastcomp-slash (KILL last_component: a slash separates too)", "path[s] == UInt16('\\\\') || path[s] == UInt16('/')", "UInt16('/')", "UInt16('|')"),
    s("PLAT5-lastcomp-trailing (KILL last_component: a name ending in a separator has no last component)", "    if last === nothing || _xos_w(path, last + 1) == 0\n", "== 0", "!= 0"),
    s("PLAT5-resolvecomp-dot (KILL resolve_component: a dot component is left)", "    if o == comp || is_dot_component(path, comp + 1, o + 1)\n", "comp + 1, o + 1", "comp, o + 1"),
    s("PLAT5-resolvecomp-room (KILL resolve_component: comp + l >= e is ENAMETOOLONG)", "        if comp + l >= e\n", ">=", ">"),
    s("PLAT5-resolvecomp-missing (KILL resolve_component: a component that does not exist is unresolved)", "    else\n        resolved = false\n", "false", "true"),
    s("PLAT5-walk-limit (KILL walk_components: len-1 units at most)", "    longname = UInt16[]\n    e = len - 1\n", "len - 1", "len"),
    s("PLAT5-walk-drive-colon (KILL walk_components: `x:` is copied verbatim)", "    if _xos_w(file, i) != 0 && _xos_w(file, i + 1) == Int(':')", "i + 1", "i + 2"),
    s("PLAT5-walk-complete (KILL walk_components: an unresolved component makes it incomplete)", "        resolved || (complete = false)\n", "complete = false", "complete = true"),
    s("PLAT5-downcase-lower (KILL wcs_downcase: every unit is lower-cased)", "        push!(dest, _xos_towlower(Int(c)) % UInt16)\n", "_xos_towlower(Int(c))", "Int(c)"),
    # ---- the directory cache -----------------------------------------------------------------------------------------------------
    s("PLAT5-hash-factor (KILL dircache_hash: h*31)", "        h = h * UInt32(31) + UInt32(c)\n", "31", "33"),
    s("PLAT5-hash-mask (KILL dircache_hash: the slot is masked to DIRCACHE_SIZE)", "    return Int(h & UInt32(XOS_DIRCACHE_SIZE - 1))\n", "- 1", "- 2"),
    s("PLAT5-cacheget-key (KILL dircache_get: the slot answers only for its own key)", "_xos_wcsbytes(ck) == _xos_wcsbytes(key) &&\n            length(_xos_wcsbytes(cv)) < len\n", "_xos_wcsbytes(ck) == _xos_wcsbytes(key) &&\n            ", ""),
    s("PLAT5-cacheget-empty (KILL dircache_get: an empty slot is a miss)", "        if ck !== nothing && cv !== nothing && _xos_wcsbytes(ck)", "ck !== nothing && ", "",
      equivalent="src/os/windows/uxnt.jl:861-883: `dircache_put` and `dircache_del` set or clear key and value of a slot together, under the lock"),
    s("PLAT5-cacheput-value (KILL dircache_put: the value is stored in the value slot)", "        st.dircache_value[k] = nvalue\n", "nvalue", "nkey"),
    s("PLAT5-cachedel-key-check (KILL dircache_del: only the slot of the key is emptied)", "        if ck !== nothing && _xos_wcsbytes(ck) == _xos_wcsbytes(key)\n            st.dircache_key[k] = nothing\n", " && _xos_wcsbytes(ck) == _xos_wcsbytes(key)", ""),
    s("PLAT5-casecurrent-root (KILL dir_case_current: a root cannot change case)", "    base === nothing && return true  ", "return true", "return false"),
    s("PLAT5-casecurrent-compare (KILL dir_case_current: the component is spelled as on disk)", "        ok = _xos_wcsbytes(data) == _xos_wcsbytes(path[base:end])\n", "==", "!="),
    s("PLAT5-resolvedir-current (KILL resolve_dir: a current cache entry is the answer)", "            dir_case_current(w, hit) && return hit\n", "dir_case_current(w, hit) && return hit", "return hit"),
    s("PLAT5-resolvedir-stale-del (KILL resolve_dir: a stale entry is deleted)", "            dircache_del(st, key)\n", "dircache_del(st, key)", "nothing"),
    s("PLAT5-resolvedir-complete (KILL resolve_dir: only a complete walk is cached)", "    cacheable && complete && dircache_put(st, key, out)\n", "complete && ", ""),
    s("PLAT5-longname-dirlen (KILL _xos_long_file_nameW: a name with a directory part)", "    if base !== nothing && base - 1 > 1 && (base - 1) < XOS_PATH_MAX\n", "base - 1 > 1", "base - 1 >= 1"),
    s("PLAT5-longname-room (KILL _xos_long_file_nameW: the room test)", "        if clen + 1 + blen >= len\n", ">=", ">"),
    s("PLAT5-longname-separator (KILL _xos_long_file_nameW: the original separator is kept)", "UInt16[file[base - 1]]", "file[base - 1]", "0x005c"),
    s("PLAT5-longname-comp (KILL _xos_long_file_nameW: the base resolves from clen + 1)", "        o, _ = resolve_component(st, w, longname, clen + 1, len - 1)\n", "clen + 1", "clen"),
    s("PLAT5-casecanon-slash (KILL _xos_case_canonical_filename: a slash becomes a backslash)", "        wname[k] == UInt16('/') && (wname[k] = UInt16('\\\\'))\n", "UInt16('\\\\')", "UInt16('/')"),
    s("PLAT5-casecanon-len (KILL _xos_case_canonical_filename: the caller's len bounds the answer)", "    longname !== nothing && return _xos_canonical_filenameW(st, longname, len)\n", "longname, len", "longname, XOS_PATH_MAX"),
    s("PLAT5-absolute-full (KILL _xos_absolute_filename: the canonical form of the full name)", "    abs !== nothing && return _xos_canonical_filenameW(st, abs, len)\n", "st, abs, len", "st, buf, len"),
    # ---- same_file, limited name -------------------------------------------------------------------------------------------------
    s("PLAT5-trailing-backslash (KILL delete_trailing_slash: only backslashes are removed)", "    while !isempty(s) && s[end] == UInt16('\\\\')\n", "'\\\\'", "'/'"),
    s("PLAT5-fileid-index-high (KILL compare_file_identifiers: the high index word)", CFI, "info1[2] == info2[2]", "true"),
    s("PLAT5-fileid-index-low (KILL compare_file_identifiers: the low index word)", CFI, "info1[3] == info2[3]", "true"),
    s("PLAT5-fileid-volume (KILL compare_file_identifiers: the volume serial number)", CFI, "info1[1] == info2[1] && ", ""),
    s("PLAT5-fileid-default (KILL compare_file_identifiers: false when a call fails)", "    h2 = nothing\n    rc = false\n", "rc = false", "rc = true"),
    s("PLAT5-fileid-close-1 (KILL compare_file_identifiers: the first handle is closed)", "    h1 !== nothing && w.close_handle(h1)\n", "w.close_handle(h1)", "nothing"),
    s("PLAT5-same-equal-text (KILL _xos_same_file: the same text is the same file)", SAME, "        return 1\n", "        return 0\n"),
    s("PLAT5-same-conv-fail (KILL _xos_same_file: a name that does not convert is -1)", "(osp1 === nothing || osp2 === nothing) && return -1", "return -1", "return 0"),
    s("PLAT5-same-trailing-1 (KILL _xos_same_file: trailing backslashes of the first name are dropped)", "        delete_trailing_slash(osp1)\n", "delete_trailing_slash(osp1)", "nothing"),
    s("PLAT5-same-icmp (KILL _xos_same_file: names that differ only in case are the same)", "        _xos_wcsicmp(osp1, osp2) == 0 && return 1\n", "== 0", "!= 0"),
    s("PLAT5-same-identity (KILL _xos_same_file: the answer of compare_file_identifiers)", "        return compare_file_identifiers(w, osp1, osp2) ? 1 : 0\n", "? 1 : 0", "? 0 : 1"),
    s("PLAT5-limited-mask (KILL _xos_limited_os_filename: the character goes through (wchar_t))", "        wc = _xos_towlower(wc & 0xffff)  ", "wc & 0xffff", "wc & 0xff"),
    s("PLAT5-limited-lower (KILL _xos_limited_os_filename: every character is lower-cased)", "        wc = _xos_towlower(wc & 0xffff)  ", "_xos_towlower(wc & 0xffff)", "wc & 0xffff"),
    s("PLAT5-longnametoA-len (KILL _xos_long_file_name_toA: the caller's len bounds the answer)", "    return wcstoutf8(st, buf, len)\n", "buf, len", "buf, XOS_PATH_MAX"),
    s("PLAT5-longname-len (KILL _xos_long_file_name: the caller's len bounds the answer)", "    return wcstoutf8(st, out, len)\n", "out, len", "out, XOS_PATH_MAX"),
    s("PLAT5-errno-field (KILL _xos_errno: the state's errno)", "_xos_errno(st::XosState)::Int = st.errno", "st.errno", "0"),
    s("PLAT5-wprefix-mismatch (KILL _xos_wprefix: a differing unit is no prefix)", "        _xos_w(s, k) == Int(prefix[k]) || return false\n", "|| return false", "|| return true"),
    s("PLAT5-wchar-put-bound (KILL _xos_put_wchar!: 0xffff is one unit)", "    if chr <= 0xffff\n        push!(out, chr % UInt16)\n", "<= 0xffff", "< 0xffff"),
    s("PLAT5-utf8get-val-mask (KILL _xos_val and _xos_utf8_get_char: six bits of a continuation)", "(_xos_b(b, i + k) & 0x3f) << s", "0x3f", "0x7f",
      equivalent="src/os/windows/uxnt.jl:200-203: `_xos_val` runs only on bytes `_xos_cont` accepted (10xxxxxx), whose bit 6 is 0, so 0x7f masks as 0x3f"),
]

MUTANTS = PIECE4 + PIECE123
