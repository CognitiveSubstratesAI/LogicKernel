# ORIGINAL: S13DIVFLAG3's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13DIVFLAG3.py - the repairs of os/pl-glob.c, os/pl-os.c and os/pl-locale.c.
# NOT RUN (edit-only). Without a row: the PL_handle_signals calls of `expand` and directory_files/2 (no test raises a signal inside the loop).
F = "test/core_lang/test_s13divflag3_swipl.jl"
L = "test/files/test_lb2b_swipl.jl"
N = "test/files/test_next2.jl"
D = "test/core_lang/test_os_dir_cache.jl"
I = "test/core_lang/test_init16_swipl.jl"
Y = "test/core_lang/test_init12_swipl.jl"
TARGETS = [F, L, N, D, I, Y]
O = "src/os/pl-os.jl"
G = "src/os/pl-glob.jl"
C = "src/os/pl-locale.jl"


def m(id, old, new, targets=[F], file=O):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("S13DF3-G1 the names of a directory are sorted (KILL: ls -U)",
      "    ccall((:closedir, LIBC), Cint, (Ptr{Cvoid},), d)\n    return names\n",
      "    ccall((:closedir, LIBC), Cint, (Ptr{Cvoid},), d)\n    return sort!(names)\n", [F, L], G),
    m("S13DF3-G2 a directory that cannot be opened has errno 0 (KILL: ENOENT, rows 8, 9)",
      "    d == C_NULL && return Int(Base.Libc.errno())\n", "    d == C_NULL && return 0\n", [F, L], G),
    m("S13DF3-G3 _glob_codes goes on after a NUL (KILL: the NUL row)",
      "        c == 0 && break\n        push!(codes, c)\n", "        push!(codes, c)\n", [F, L, N], G),
    m("S13DF3-O1 the home is asked again each time (KILL row 1, os_myhome)",
      "            gd === nothing || (gd.os_myhome = value)\n", "            nothing\n", [F, L]),
    m("S13DF3-O2 the pair of ~user is not read (KILL: /s13/root)",
      "        fred !== nothing && fred[1] == user && return fred[2]\n", "        nothing\n", [F, L]),
    m("S13DF3-O3 the pair of ~user is not kept (KILL: gd.os_fred)",
      "        gd === nothing || dir === nothing || (gd.os_fred = (user, dir))\n", "        nothing\n", [F, L]),
    m("S13DF3-O4 a variable of any length is taken (KILL row 4)",
      "                value = Getenv(var) ", "                value = getenv3(var) ", [F, L]),
    m("S13DF3-O5 tmp_dir reads the database's flag (KILL row 5)",
      "mk_sym(T, :tmp_dir), ld)", "mk_sym(T, :tmp_dir), nothing)"),
    m("S13DF3-O6 get_time/1's clock is not cut (KILL row 6)",
      "WallTime(ld::PL_local_data)::Float64 = clock_jitter(ld, WallTime())", "WallTime(ld::PL_local_data)::Float64 = WallTime()"),
    m("S13DF3-O7 cputime's clock is not cut (KILL row 6)",
      "CpuTime(ld::PL_local_data, which::Int)::Float64 = clock_jitter(ld, CpuTime(which))",
      "CpuTime(ld::PL_local_data, which::Int)::Float64 = CpuTime(which)"),
    m("S13DF3-O8 FreeMemory answers the hard limit (KILL: the limit row where the hard limit is higher)",
      "        rlim_cur = limit[][1]\n", "        rlim_cur = limit[][2]\n", [F, Y]),
    m("S13DF3-O9 PL_cwd takes no lock (KILL: the count of L_OS)",
      "    gd === nothing && return cwd_unlocked(ld)\n", "    return cwd_unlocked(ld)\n", [F, D]),
    m("S13DF3-O10 utf8_path_lwr keeps the case (KILL: the lower-case rows)",
      "        _PL__utf8_put_char(out, _glob_lower(c))\n", "        _PL__utf8_put_char(out, c)\n"),
    m("S13DF3-O11 _PL_Random does not record the seeding (KILL: ld.os_rand_initialised)",
      "        ld.os_rand_initialised = true\n", "        nothing\n", [F, I]),
    m("S13DF3-L1 ls_to_wcs takes 16 characters (KILL: the message)",
      "    while length(buf) < LSTR_MAX\n", "    while length(buf) <= LSTR_MAX\n", file=C),
    m("S13DF3-L2 the message prints the whole string (KILL: the message)",
      "    rest = String(bytes[in:end])\n", "    rest = String(copy(bytes))\n", file=C),
]
