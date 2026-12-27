# ORIGINAL: S13PREP11, white-box rows for Windows arms that any system can call with a fake Win32 layer: pl-os.c TemporaryFile's name,
# pl-files.c prolog_to_os_filename, the readdir loop of uxnt.c, and the refusals of the two libraries without a Windows name. Each
# expected value is worked out from the C; swipl on Linux has no answer for them. NOT RUN when written (edit-only lane).
using Test, LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

_p11_u8(s::AbstractString)::Vector{UInt8} = Vector{UInt8}(codeunits(s))
_p11_u16(s::AbstractString)::Vector{UInt16} = transcode(UInt16, String(s))
_p11_bs(v::Vector{UInt16})::Vector{UInt16} =
    UInt16[c == UInt16('/') ? UInt16('\\') : c for c in v]

@testset "TemporaryFile's name has the extension (pl-os.c:747-774)" begin
    seen = Any[]
    answer = Ref{Any}(_p11_u16("c:\\tmp\\pl_1"))
    w = (
        get_full_path_name=_p11_bs,
        wtempnam=(d, p) ->
            (push!(seen, (transcode(String, d), transcode(String, p))); answer[])
    )
    tf(ext, id="pl", st=LK.XosState()) =
        LK.TemporaryFile_xos_name(st, w, "C:/tmp", id, ext, 7)
    # `_wtempnam`'s name in Prolog form (the drive letter in upper case), then `.` and the extension
    @test tf("so") == "C:/tmp/pl_1.so"
    @test tf("") == "C:/tmp/pl_1"
    @test seen[1] == ("C:\\tmp", "pl")
    # the name, the `.` and the extension must stay below PATH_MAX
    n = ncodeunits("C:/tmp/pl_1")
    st = LK.XosState()
    @test tf("e"^(LK.XOS_PATH_MAX - n - 2), "pl", st) isa String
    @test LK._xos_errno(st) != LK.XOS_ENAMETOOLONG
    @test tf("e"^(LK.XOS_PATH_MAX - n - 1), "pl", st) === nothing
    @test LK._xos_errno(st) == LK.XOS_ENAMETOOLONG
    # `_wtempnam` answers NULL: `<tmpdir>/swipl_<id>_<tmpid>.<ext>`, without the `_` or the `.` of an empty part
    answer[] = nothing
    @test tf("qlf") == "C:/tmp/swipl_pl_7.qlf"
    @test tf("", "") == "C:/tmp/swipl_7"
end

@testset "prolog_to_os_filename/2 (pl-files.c, O_XOS)" begin
    w = (find_first_file=p -> nothing,)
    bytes(ld, t) = String(lk_name(lk_answer(ld, t)))
    # Prolog to OS: `/` is `\`, a doubled separator is one
    ld = _RDB().ld
    pl, os = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom_chars(ld, pl, _p11_u8("a//b/c"))
    @test LK.prolog_to_os_filename_xos(ld, LK.XosState(), w, pl, os) === true
    @test bytes(ld, os) == "a\\b\\c"
    # OS to Prolog: a name the disk does not have stays as it is
    ld = _RDB().ld
    pl, os = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom_chars(ld, os, _p11_u8("abc"))
    @test LK.prolog_to_os_filename_xos(ld, LK.XosState(), w, pl, os) === true
    @test bytes(ld, pl) == "abc"
    # neither bound: type_error(atom, Pl)
    ld = _RDB().ld
    pl, os = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.prolog_to_os_filename_xos(ld, LK.XosState(), w, pl, os) === false
    @test LK.PL_exception(ld, 0) != 0
    # a name of PATH_MAX bytes: representation_error(max_path_length)
    ld = _RDB().ld
    pl, os = LK.PL_new_term_ref(ld), LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom_chars(ld, pl, _p11_u8("a"^LK.XOS_PATH_MAX))
    @test LK.prolog_to_os_filename_xos(ld, LK.XosState(), w, pl, os) === false
    @test LK.PL_exception(ld, 0) != 0
end

@testset "the names of a directory (uxnt.c opendir, readdir, closedir)" begin
    handle = Ptr{Cvoid}(UInt(0x11))
    names = [_p11_u16("a.txt"), _p11_u16("é€")]
    k = Ref(0)
    closed = Any[]
    first = Ref{Any}((handle, _p11_u16(".")))
    w = (
        get_full_path_name=_p11_bs,
        find_first_file_ex=p -> first[],
        find_next_file=h -> (k[] += 1; k[] <= length(names) ? names[k[]] : nothing),
        waccess=(p, m) -> (-1, 13),
        find_close=h -> (push!(closed, h); true)
    )
    # in the order of the directory, as UTF-8; the stream is closed once
    @test LK._xos_readdir_names(LK.XosState(), w, "C:/d") == [".", "a.txt", "é€"]
    @test closed == Any[handle]
    # `opendir` fails on a directory that cannot be read: the errno of the access call, nothing to close
    empty!(closed)
    first[] = nothing
    @test LK._xos_readdir_names(LK.XosState(), w, "C:/d") == 13
    @test isempty(closed)
end

@testset "the libraries without a Windows name refuse by name" begin
    ld = _RDB().ld
    @test_throws LK.NotPortedError{_R} LK._bdb_library(ld, "bdb_init", true)
    @test_throws LK.NotPortedError{_R} LK._libedit_library(
        ld, "el_wrap", "libnosuchlibrary_s13prep11"
    )
end
