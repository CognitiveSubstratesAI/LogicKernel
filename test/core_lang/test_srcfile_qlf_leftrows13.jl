# ORIGINAL: white-box rows of the pl-srcfile.c and pl-qlf.c functions LEFTROWS13 ported (destroySourceFile, unallocSourceFile, freeSymbolSourceFile,
# freeList, cleanupSourceFileArray, cleanupSourceFiles, putSourceFileArray, clearSourceAdmin, LOCKSRCFILE/UNLOCKSRCFILE, the NULL-slot handling of
# registerSourceFile and indexToSourceFile; zigzag_encode, qlfPutInt64, qlfPutInt32, qlfPutDouble, PL_qlf_put_int64/int32/double, the fatalError branch of
# PL_qlf_put_atom/PL_qlf_get_atom, qlfCleanup, mp_cpsign, mpz_hdr_size): no swipl-devel counterpart (swipl cannot be asked for a C call; the destroy
# group is reached from Prolog only through the loader's reconsult, the qlf writers through a blob save function), so the rows call the Julia function.
# test/core_lang/test_srcfile_qlf_leftrows13.jl — the expected values are written from the C at the pin 18168e62 (src/pl-srcfile.c, src/pl-qlf.c; a
# comment per row names the line's logic), never from this kernel's own output.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS13.py.
using Test, LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-srcfile.jl, src/pl-qlf.jl: the source-file table holds atoms of the term type; the qlf rows ride the stream layer
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "rules_common.jl"))        # `_R` (= `lk_term_type(Union{Int64, Float64, String})`), `_rs`, `_rf`, `_RDB_unbooted`

"A fresh unbooted database and its engine."
function _sq_db()
    gd = LK.setupProlog(_R)
    return gd, LK.PL_local_data{_R}(gd)
end

"The source file named `name`, created: registered at its first free slot (lookupSourceFile_unlocked)."
_sq_file(gd, name::String) = LK.lookupSourceFile_unlocked(gd, _rs(name), true)

"What `f(w)` answers and the bytes it wrote to a memory stream."
function _sq_written(f)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    r = f(w)
    LK.Sclose(w)
    return (r, sizep[] == 0 ? UInt8[] : bufp[][1:sizep[]])
end

"The bytes `f(w)` wrote."
_sq_bytes(f) = _sq_written(f)[2]

# ===================================================================================================================
# pl-srcfile.c: destroySourceFile, the NULL slot, and the reuse of a slot
# ===================================================================================================================

@testset "destroySourceFile (pl-srcfile.c): the file leaves the table, its slot reads as NULL, its record is emptied" begin
    gd, ld = _sq_db()
    a = _sq_file(gd, "/lr13/a")
    b = _sq_file(gd, "/lr13/b")
    c = _sq_file(gd, "/lr13/c")
    @test (a.index, b.index, c.index) == (a.index, a.index + 1, a.index + 2)   # registered at consecutive free slots
    @test LK.indexToSourceFile(gd, b.index) === b
    # the file has a procedure and a module: unallocSourceFile frees both lists (pl-srcfile.c: freeList(&sf->procedures); freeList(&sf->modules))
    push!(b.procedures, LK.lookupProcedure(_rs("lr13_p"), 0, LK.MODULE_user(gd)))
    push!(b.modules, LK.MODULE_user(gd))
    bname = b.name
    nfiles = length(gd.files_table)

    got = LK.destroySourceFile!(gd, b)
    @test got !== nothing && sym_key(got) == sym_key(bname)                      # returns the file's name (upstream: the atom; 0 = not destroyed)
    @test length(gd.files_table) == nfiles - 1                                    # deleted from the table (deleteHTable)
    @test !haskey(gd.files_table, sym_key(bname))
    @test LK.lookupSourceFile_unlocked(gd, bname, false) === nothing
    @test LK.indexToSourceFile(gd, b.index) === nothing                           # `indexToSourceFile` of the NULL slot is NULL
    @test LK.indexToSourceFile(gd, a.index) === a                                 # the neighbours stay
    @test LK.indexToSourceFile(gd, c.index) === c
    @test gd.files_no_hole_before == b.index                                      # `if ( sf->index < GD->files.no_hole_before ) no_hole_before = sf->index`
    @test b.magic == 0                                                            # unallocSourceFile: sf->magic = 0
    @test isempty(b.procedures) && isempty(b.modules)

    # a second destroy of the same record: the magic is not SF_MAGIC, the answer is "not destroyed" (0 upstream), nothing changes
    @test LK.destroySourceFile!(gd, b) === nothing
    @test gd.files_no_hole_before == b.index
    @test length(gd.files_table) == nfiles - 1
end

@testset "destroySourceFile: the no_hole_before of a slot ABOVE it is not raised; the lowest hole wins" begin
    gd, _ = _sq_db()
    a = _sq_file(gd, "/lr13/a")
    b = _sq_file(gd, "/lr13/b")
    c = _sq_file(gd, "/lr13/c")
    @test gd.files_no_hole_before == c.index + 1
    LK.destroySourceFile!(gd, c)
    @test gd.files_no_hole_before == c.index                                      # c.index < c.index + 1: lowered
    LK.destroySourceFile!(gd, a)
    @test gd.files_no_hole_before == a.index                                      # a.index < c.index: lowered again
    LK.destroySourceFile!(gd, b)
    @test gd.files_no_hole_before == a.index                                      # b.index > a.index: not changed (the `if` is false)
end

@testset "registerSourceFile: a destroyed slot is the first free index, searched from no_hole_before; no hole: the next index" begin
    gd, _ = _sq_db()
    a = _sq_file(gd, "/lr13/a")
    b = _sq_file(gd, "/lr13/b")
    c = _sq_file(gd, "/lr13/c")
    bi = b.index
    n = length(gd.files_array)
    LK.destroySourceFile!(gd, b)
    d = _sq_file(gd, "/lr13/d")
    @test d.index == bi                                                           # the hole is reused (pl-srcfile.c registerSourceFile: b[index] == NULL)
    @test LK.indexToSourceFile(gd, bi) === d
    @test length(gd.files_array) == n                                             # the array did not grow
    @test gd.files_no_hole_before == bi + 1                                       # `GD->files.no_hole_before = index+1`
    e = _sq_file(gd, "/lr13/e")                                                   # no hole left: the first index past the last file
    @test e.index == c.index + 1
    @test length(gd.files_array) == n + 1
    @test gd.files_no_hole_before == e.index + 1
    @test LK.indexToSourceFile(gd, a.index) === a

    # two holes: the lower one is taken first, then the higher
    LK.destroySourceFile!(gd, a)
    LK.destroySourceFile!(gd, c)
    f = _sq_file(gd, "/lr13/f")
    g = _sq_file(gd, "/lr13/g")
    @test (f.index, g.index) == (a.index, c.index)
    # the name of a destroyed file registers again as a NEW record
    b2 = _sq_file(gd, "/lr13/b")
    @test b2 !== b && b2.magic == LK.SF_MAGIC && b2.count == 0
end

@testset "indexToSourceFile: index 0, past the end, a live and a destroyed slot" begin
    gd, _ = _sq_db()
    a = _sq_file(gd, "/lr13/a")
    @test LK.indexToSourceFile(gd, 0) === nothing
    @test LK.indexToSourceFile(gd, length(gd.files_array) + 1) === nothing
    @test LK.indexToSourceFile(gd, a.index) === a
    LK.destroySourceFile!(gd, a)
    @test LK.indexToSourceFile(gd, a.index) === nothing
    # a record whose magic is the one of a file being destroyed is not found either (upstream: the slot is NULL once destroySourceFile stored it)
    x = _sq_file(gd, "/lr13/x")
    x.magic = LK.SF_MAGIC_DESTROYING
    @test LK.indexToSourceFile(gd, x.index) === nothing
    x.magic = LK.SF_MAGIC
    @test LK.indexToSourceFile(gd, x.index) === x
end

@testset "unallocSourceFile / freeSymbolSourceFile / freeList (pl-srcfile.c)" begin
    gd, _ = _sq_db()
    proc = LK.lookupProcedure(_rs("lr13_p"), 0, LK.MODULE_user(gd))
    mod = LK.MODULE_user(gd)

    # freeList: the list is emptied; an empty list stays empty
    ps = [proc, proc]
    LK.freeList!(ps)
    @test isempty(ps)
    LK.freeList!(ps)
    @test isempty(ps)
    ms = [mod]
    LK.freeList!(ms)
    @test isempty(ms)

    # unallocSourceFile does something only when sf->magic == SF_MAGIC_DESTROYING
    live = _sq_file(gd, "/lr13/live")
    push!(live.procedures, proc)
    push!(live.modules, mod)
    LK.unallocSourceFile(live)
    @test live.magic == LK.SF_MAGIC && length(live.procedures) == 1 &&
        length(live.modules) == 1
    live.magic = LK.SF_MAGIC_DESTROYING
    LK.unallocSourceFile(live)
    @test live.magic == 0 && isempty(live.procedures) && isempty(live.modules)
    push!(live.procedures, proc)                                                  # a record of magic 0: nothing more happens
    LK.unallocSourceFile(live)
    @test live.magic == 0 && length(live.procedures) == 1

    # freeSymbolSourceFile of a live file: marked as being destroyed, then freed (magic 0, lists empty)
    f = _sq_file(gd, "/lr13/f")
    push!(f.procedures, proc)
    push!(f.modules, mod)
    LK.freeSymbolSourceFile(f)
    @test f.magic == 0 && isempty(f.procedures) && isempty(f.modules)
    # of a record whose magic is not SF_MAGIC: nothing is marked, nothing freed (the magic 0 stays 0, the list stays)
    h = _sq_file(gd, "/lr13/h")
    h.magic = 0
    push!(h.procedures, proc)
    LK.freeSymbolSourceFile(h)
    @test h.magic == 0 && length(h.procedures) == 1
end

@testset "putSourceFileArray (pl-srcfile.c): store at an index, append at the end, NULL leaves the record" begin
    gd, _ = _sq_db()
    a = _sq_file(gd, "/lr13/a")
    b = _sq_file(gd, "/lr13/b")
    n = length(gd.files_array)
    @test LK.putSourceFileArray!(gd, a.index, b) === nothing
    @test gd.files_array[a.index] === b                                           # replaced
    @test length(gd.files_array) == n
    LK.putSourceFileArray!(gd, a.index, a)
    @test gd.files_array[a.index] === a
    c = _sq_file(gd, "/lr13/c")
    LK.destroySourceFile!(gd, c)                                                  # the slot of c keeps a record of magic 0
    m = length(gd.files_array)
    LK.putSourceFileArray!(gd, m, nothing)                                        # `nothing` is the NULL: the array is not changed
    @test length(gd.files_array) == m
    @test gd.files_array[m] === c && c.magic == 0
    d = LK.lookupSourceFile_unlocked(gd, _rs("/lr13/d"), true)                    # reuses c's slot (registerSourceFile through putSourceFileArray)
    @test d.index == c.index
    @test length(gd.files_array) == m
end

@testset "cleanupSourceFileArray / cleanupSourceFiles (pl-srcfile.c): every slot and the table are forgotten" begin
    gd, _ = _sq_db()
    a = _sq_file(gd, "/lr13/a")
    b = _sq_file(gd, "/lr13/b")
    LK.putSourceFileArray!(gd, b.index, b)
    @test length(gd.files_array) >= 2
    LK.cleanupSourceFileArray!(gd)
    @test isempty(gd.files_array)
    @test LK.indexToSourceFile(gd, a.index) === nothing
    @test LK.highSourceFileIndex(gd) == 1

    gd2, _ = _sq_db()
    x = _sq_file(gd2, "/lr13/x")
    y = _sq_file(gd2, "/lr13/y")
    z = _sq_file(gd2, "/lr13/z")
    push!(y.procedures, LK.lookupProcedure(_rs("lr13_p"), 0, LK.MODULE_user(gd2)))
    LK.destroySourceFile!(gd2, z)                                                 # a hole before the cleanup: no_hole_before == z.index
    @test gd2.files_no_hole_before == z.index
    @test LK.cleanupSourceFiles!(gd2) === nothing
    @test isempty(gd2.files_table)                                                # destroyHTableWP: the entries are freed (free_symbol), the table is gone
    @test isempty(gd2.files_array)                                                # cleanupSourceFileArray
    @test gd2.files_no_hole_before == 1
    @test x.magic == 0 && y.magic == 0 && isempty(y.procedures)                   # freeSymbolSourceFile on each entry: marked, then unalloc'ed
    # the database is usable afterwards: the next file is registered at index 1
    n = LK.lookupSourceFile_unlocked(gd2, _rs("/lr13/n"), true)
    @test n.index == 1
    @test LK.indexToSourceFile(gd2, 1) === n
end

@testset "LOCKSRCFILE / UNLOCKSRCFILE (pl-srcfile.c): the reference is counted" begin
    gd, _ = _sq_db()
    a = _sq_file(gd, "/lr13/a")
    @test a.references == 0
    @test LK.LOCKSRCFILE(a) === nothing
    @test a.references == 1
    LK.LOCKSRCFILE(a)
    @test a.references == 2
    @test LK.UNLOCKSRCFILE(a) === nothing
    @test a.references == 1
    LK.UNLOCKSRCFILE(a)
    @test a.references == 0
    @test a.magic == LK.SF_MAGIC                                                  # releaseSourceFile here does not destroy (TEMPORARY DIVERGES)
    @test_throws ErrorException LK.UNLOCKSRCFILE(a)                               # a release with no reference: upstream's "Oops" is an internal error here
end

# ---- clearSourceAdmin: `system:'$clear_source_admin'(Name)` through PL_call_predicate (pl-srcfile.c clearSourceAdmin)
"Add the fact `system:'\$clear_source_admin'(name)` to the unbooted database `db`."
function _sq_admin_fact!(db::_RDB, name::String)
    gd, ld = db.gd, db.ld
    sys = LK.MODULE_system(gd)
    head = _rf("\$clear_source_admin", _rs(name))
    pr = LK.lookupProcedure(_rs("\$clear_source_admin"), 1, sys)
    cl = LK.compileClause(gd, ld, head, nothing, pr, sys)
    LK.assertDefinition!(gd, pr.definition, cl, LK.CL_END)
    return nothing
end

@testset "clearSourceAdmin (pl-srcfile.c): halt.cleaning == CLN_DATA is true at once; else \$clear_source_admin/1 is called with the name" begin
    # during the data cleanup the database is being destroyed: `if ( GD->halt.cleaning == CLN_DATA ) return true;` — no call, so no predicate needed
    let db = _RDB_unbooted()
        db.gd.halt_cleaning = LK.CLN_DATA
        @test LK.clearSourceAdmin(db.gd, db.ld, _rs("/lr13/a")) === true
        @test db.gd.halt_cleaning == LK.CLN_DATA                                  # not changed
    end
    # the predicate runs on the name it is given: the only clause matches "/lr13/a", so the call answers true for it and false for another name
    let db = _RDB_unbooted()
        _sq_admin_fact!(db, "/lr13/a")
        @test db.gd.halt_cleaning == LK.CLN_NORMAL
        @test LK.clearSourceAdmin(db.gd, db.ld, _rs("/lr13/a")) === true
        @test LK.clearSourceAdmin(db.gd, db.ld, _rs("/lr13/b")) === false         # the predicate fails: rc is false
        @test LK.PL_exception(db.ld, 0) == 0                                      # failure, no exception left over
        # the foreign frame is discarded again: a second call behaves the same
        @test LK.clearSourceAdmin(db.gd, db.ld, _rs("/lr13/a")) === true
    end
    # the predicate undefined (the unbooted database has no boot/init.pl): not true; an existence error may be pending and is cleared here
    let db = _RDB_unbooted()
        @test LK.clearSourceAdmin(db.gd, db.ld, _rs("/lr13/a")) === false
        LK.PL_clear_exception(db.ld)
    end
end

# ===================================================================================================================
# pl-qlf.c: the writers of the state file's numbers (pl-qlf.c:590-594, 1175-1199, 2355-2405, 4826-4921)
# ===================================================================================================================

@testset "zigzag_encode (pl-qlf.c:590): ((uint64_t)n << 1) ^ (n >> 63)" begin
    # n >= 0: 2n; n < 0: -2n - 1 (the sign in the low bit)
    @test LK.zigzag_encode(Int64(0)) == 0x0000000000000000
    @test LK.zigzag_encode(Int64(-1)) == 0x0000000000000001
    @test LK.zigzag_encode(Int64(1)) == 0x0000000000000002
    @test LK.zigzag_encode(Int64(-2)) == 0x0000000000000003
    @test LK.zigzag_encode(Int64(2)) == 0x0000000000000004
    @test LK.zigzag_encode(Int64(63)) == 0x000000000000007e
    @test LK.zigzag_encode(Int64(-64)) == 0x000000000000007f
    @test LK.zigzag_encode(Int64(64)) == 0x0000000000000080
    @test LK.zigzag_encode(typemax(Int64)) == 0xfffffffffffffffe
    @test LK.zigzag_encode(typemin(Int64)) == 0xffffffffffffffff
    @test LK.zigzag_encode(Int64(3)) isa UInt64
end

@testset "qlfPutInt64 (pl-qlf.c:2355): 7 bits a byte, the LOW group first, 0x80 on the last byte" begin
    put(n) = _sq_bytes(w -> LK.qlfPutInt64(Int64(n), w))
    @test put(0) == UInt8[0x80]                 # zigzag 0: b = 0, i becomes 0, b |= 0x80
    @test put(-1) == UInt8[0x81]                # zigzag 1
    @test put(1) == UInt8[0x82]                 # zigzag 2
    @test put(-2) == UInt8[0x83]
    @test put(63) == UInt8[0xfe]                # zigzag 126 = 0x7e, last: 0xfe
    @test put(-64) == UInt8[0xff]               # zigzag 127: the largest value of one byte
    @test put(64) == UInt8[0x00, 0x81]          # zigzag 128: low group 0x00 (not last), then the group 1 with 0x80
    @test put(-65) == UInt8[0x01, 0x81]         # zigzag 129
    @test put(8191) == UInt8[0x7e, 0xff]        # zigzag 16382 = 0x3ffe: low 0x7e, high 0x7f|0x80
    @test put(8192) == UInt8[0x00, 0x00, 0x81]  # zigzag 16384 = 2^14: three bytes
    @test put(typemax(Int64)) == vcat(UInt8[0x7e], fill(0x7f, 8), UInt8[0x81])   # zigzag 2^64 - 2: ten bytes
    @test put(typemin(Int64)) == vcat(fill(0x7f, 9), UInt8[0x81])                 # zigzag 2^64 - 1: nine groups of 0x7f, then bit 63
    # one call returns nothing and writes only its bytes: two numbers follow each other
    @test _sq_bytes(w -> (LK.qlfPutInt64(Int64(0), w); LK.qlfPutInt64(Int64(-1), w))) ==
        UInt8[0x80, 0x81]
    r, _ = _sq_written(w -> LK.qlfPutInt64(Int64(5), w))
    @test r === nothing
end

@testset "qlfPutInt32 (pl-qlf.c:2402): qlfPutInt64 of the int" begin
    put(n) = _sq_bytes(w -> LK.qlfPutInt32(Int32(n), w))
    @test put(0) == UInt8[0x80]
    @test put(-1) == UInt8[0x81]
    @test put(64) == UInt8[0x00, 0x81]
    @test put(typemax(Int32)) == UInt8[0x7e, 0x7f, 0x7f, 0x7f, 0x8f]     # zigzag 2^32 - 2: 0x7e, three groups of 0x7f, the last 4 bits 0xf
    @test put(typemin(Int32)) == UInt8[0x7f, 0x7f, 0x7f, 0x7f, 0x8f]     # zigzag 2^32 - 1
    # the negative value is sign-extended, as a C `int` converted to int64_t is: the same bytes as qlfPutInt64 of the same number
    @test put(-12345) == _sq_bytes(w -> LK.qlfPutInt64(Int64(-12345), w))
    r, _ = _sq_written(w -> LK.qlfPutInt32(Int32(5), w))
    @test r === nothing
end

@testset "qlfPutDouble (pl-qlf.c:2382): the eight bytes, the least significant first (double_byte_order 0..7)" begin
    put(f) = _sq_bytes(w -> LK.qlfPutDouble(Float64(f), w))
    @test put(1.0) == UInt8[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0x3f]       # 0x3ff0000000000000
    @test put(0.0) == fill(0x00, 8)
    @test put(-0.0) == UInt8[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x80]      # the sign bit is the last byte's top bit
    @test put(2.0) == UInt8[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40]       # 0x4000000000000000
    @test put(-1.5) == UInt8[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf8, 0xbf]      # 0xbff8000000000000
    @test put(Inf) == UInt8[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0x7f]
    @test put(0.1) == UInt8[0x9a, 0x99, 0x99, 0x99, 0x99, 0x99, 0xb9, 0x3f]       # 0x3fb999999999999a
    r, bytes = _sq_written(w -> LK.qlfPutDouble(1.0, w))
    @test r === nothing && length(bytes) == 8
end

@testset "PL_qlf_put_int64 / int32 / double (pl-qlf.c:4861): the bytes of the writer; true when the stream has no error" begin
    r, bytes = _sq_written(w -> LK.PL_qlf_put_int64(Int64(64), w))
    @test r === true && bytes == UInt8[0x00, 0x81]
    r, bytes = _sq_written(w -> LK.PL_qlf_put_int32(Int32(-1), w))
    @test r === true && bytes == UInt8[0x81]
    r, bytes = _sq_written(w -> LK.PL_qlf_put_double(1.0, w))
    @test r === true && bytes == UInt8[0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xf0, 0x3f]
    # three calls follow each other on one stream
    r, bytes = _sq_written(
        w -> (
            LK.PL_qlf_put_int64(Int64(0), w), LK.PL_qlf_put_int32(Int32(1), w),
            LK.PL_qlf_put_double(0.0, w)
        )
    )
    @test r == (true, true, true) && bytes == vcat(UInt8[0x80, 0x82], fill(0x00, 8))
end

@testset "PL_qlf_put_atom / PL_qlf_get_atom (pl-qlf.c:4886): no write or read state: fatalError with upstream's text" begin
    gd, ld = _sq_db()
    @test ld.qlf_write_state === nothing
    a = _rs("lr13_atom")
    w = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w")
    err = try
        LK.PL_qlf_put_atom(ld, a, w)
        nothing
    catch e
        e
    end
    @test err isa ErrorException
    @test err.msg == "PL_qlf_put_atom() can only be used from a blob save function"
    LK.Sclose(w)

    s = LK.Sopen_string(Vector{UInt8}(codeunits("abc")), 3, "r")
    err = try
        LK.PL_qlf_get_atom(ld, s)
        nothing
    catch e
        e
    end
    @test err isa ErrorException
    @test err.msg ==
        "PL_qlf_get_atom() can only be used from a blob load function (at index -1)"  # `%ld` of Stell(s): Sopen_string's
    # Sstringfunctions has no seek function (pl-stream.c:4431) and the stream no `position`, so Stell64 is -1 (EINVAL) at the pin, whatever was read
    LK.Sgetc(s)
    @test LK.Stell(s) == -1
    s.position = s.posbuf                                                                              # a stream that keeps its position: Stell is byteno
    s.posbuf.byteno = 1
    err = try
        LK.PL_qlf_get_atom(ld, s)
        nothing
    catch e
        e
    end
    @test err isa ErrorException &&
        err.msg ==
          "PL_qlf_get_atom() can only be used from a blob load function (at index 1)"
    LK.Sclose(s)
end

@testset "qlfCleanup (pl-qlf.c:4826): nothing is half written, so nothing is removed and the state is left as found" begin
    gd, ld = _sq_db()
    @test LK.qlfCleanup(ld) === nothing
    @test ld.qlf_write_state === nothing
    @test LK.qlfCleanup(ld) === nothing                                           # idempotent
end

@testset "qlfCleanup (pl-qlf.c:4826-4857) with states open: each half-written file is removed, the parents are walked, the states are dropped" begin
    gd, ld = _sq_db()
    mktempdir() do d
        p1 = joinpath(d, "half1.qlf")
        p2 = joinpath(d, "half2.qlf")
        write(p1, "x")
        write(p2, "y")
        st1 = LK.wic_state{_R}()                    # the outer state: a file under construction
        st1.mkWicFile = p1
        st2 = LK.wic_state{_R}()                    # the inner state: none (a state over a stream, `$open_wic`)
        st2.parent = st1
        st3 = LK.wic_state{_R}()                    # the innermost: a file under construction
        st3.mkWicFile = p2
        st3.parent = st2
        ld.qlf_write_state = st3
        @test LK.qlfCleanup(ld) === nothing
        @test !isfile(p1) && !isfile(p2)
        @test st1.mkWicFile === nothing && st3.mkWicFile === nothing
        @test ld.qlf_write_state === nothing
        @test LK.PL_exception(ld, 0) == 0
        @test LK.qlfCleanup(ld) === nothing         # idempotent
    end
end

@testset "mp_cpsign / mpz_hdr_size (pl-qlf.c:1175-1199)" begin
    # mp_cpsign: `hdrsize >= 0 ? mpsize : -mpsize`
    @test LK.mp_cpsign(-3, 5) == -5
    @test LK.mp_cpsign(0, 5) == 5               # zero is not negative
    @test LK.mp_cpsign(3, 5) == 5
    @test LK.mp_cpsign(-1, 0) == 0
    @test LK.mp_cpsign(-1, -5) == 5             # -(-5): the C negates whatever it is given
    # mpz_hdr_size: size = |hdrsize|; limpsize = (size + 8 - 1) / 8; wsize = (limpsize * 8 + 8 - 1) / 8 (8-byte limbs and words)
    @test LK.mpz_hdr_size(0) == (0, 0)
    @test LK.mpz_hdr_size(1) == (1, 1)
    @test LK.mpz_hdr_size(8) == (1, 1)
    @test LK.mpz_hdr_size(9) == (2, 2)
    @test LK.mpz_hdr_size(17) == (3, 3)
    @test LK.mpz_hdr_size(-8) == (1, 1)         # the sign of hdrsize is dropped
    @test LK.mpz_hdr_size(-17) == (3, 3)
    @test LK.mpz_hdr_size(64) == (8, 8)
end
