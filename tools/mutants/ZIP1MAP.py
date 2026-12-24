# ORIGINAL: ZIP1MAP's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/ZIP1MAP.py - the mutation battery of ZIP1's mapping (pl-zip.c `map_file`, `unmap_file`, `mapped_file`, `MAP_FAILED`:
# src/pl-zip.jl). It is a file of its own because tools/mutants/ZIP1.py is the battery of the zip predicates' argument checks.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`, and `equivalent=` for a mutant
# no test can tell from the original. KILL names the testsets of test/core_lang/test_zip1.jl EXPECTED to fail: nothing was
# compiled or run, the verdicts are the battery's. Every `old` was counted to occur exactly once in its file (python3 -I).
# TARGETS (audit D-0238): the two functions have no caller in the kernel (the zipper that would hold the mapping is a named refusal), so
# the only test that reaches them is test_zip1.jl; test_zip1_swipl.jl does not call them. Since S13-ZIP2 the list also holds the
# ZIP1MAP-ZE-* rows for the entry streams (the `Sfilter_*` methods of `ZipEntry`), which the same test file alone reaches.
# NOT MUTATED, on purpose: an alteration that would make a test READ unmapped or wrongly bounded memory (the order of `mapped_file`'s fields,
# `mapped_file(stop, start)`, `PROT_READ` as 0, the descriptor handed to `mmap` or to `fstat`, `munmap` of the end address): the verdict
# of such a mutant is a signal from the test process, not a failed row. The loops of the file: none.
T = ["test/core_lang/test_zip1.jl"]
TARGETS = T                                    # the baseline's (mutate_ci.py plan reads TARGETS)
P = "src/pl-zip.jl"


def m(i, old, new, equivalent=None):
    d = dict(id=i, file=P, targets=T, old=old, new=new)
    if equivalent:
        d["equivalent"] = equivalent
    return d


# the sites (map_file)
MF_FD = "    if fd >= 0\n        size = api.fstat(fd)\n"
MF_SIZE = "        if size >= 0                                    # `fstat(fd, &buf) == 0`\n"
MF_MMAP = "            start = api.mmap(size, fd)\n"
MF_STOP = "            stop = start + size                         # `mf->end = mf->start + st_size`\n"
MF_CLOSE = "        end\n        api.close(fd)\n    end\n    start == MAP_FAILED && return nothing\n"
MF_FAILED = "    start == MAP_FAILED && return nothing\n"
MF_INIT = "    start = MAP_FAILED                                  # `mf->start = MAP_FAILED`\n"
MF_STOP0 = "    stop = Ptr{UInt8}(C_NULL)                           # `memset(mf, 0, sizeof(*mf))`\n"
MF_OPEN = "    fd = api.open(name)\n"

# the sites (unmap_file)
UM_IF = "    mf.start != Ptr{UInt8}(C_NULL) && api.munmap(mf.start, Int(mf.stop - mf.start))\n"

# the sites (libc's calls and constants)
C_MAPFAILED = "const MAP_FAILED = Ptr{UInt8}(typemax(UInt))\n"
C_RDONLY = "const MAPFILE_O_RDONLY = Cint(0)\n"
C_PROT = "const MAPFILE_PROT_READ = Cint(1)\n"
C_SHARED = "const MAPFILE_MAP_SHARED = Cint(1)\n"
L_OFFSET = "        C_NULL, size % Csize_t, MAPFILE_PROT_READ, MAPFILE_MAP_SHARED, fd, 0\n"
L_CLOSE = "Int(ccall((:close, LIBC), Cint, (Cint,), fd))"
L_MUNMAP = "Int(ccall((:munmap, LIBC), Cint, (Ptr{Cvoid}, Csize_t), start, len % Csize_t))"
L_CATCH = "        e isa Base.IOError || rethrow()\n        return Int64(-1)\n"
L_SIZE = "    return st.ioerrno == 0 ? Int64(st.size) : Int64(-1)\n"

MUTANTS = [
    # map_file: the open
    m("ZIP1MAP-open-fd-zero-refused (KILL map_file injected calls: descriptor 0 is valid, `fd >= 0`)",
      MF_FD, "    if fd > 0\n        size = api.fstat(fd)\n"),
    m("ZIP1MAP-open-test-inverted (KILL map_file real files; injected calls)",
      MF_FD, "    if fd < 0\n        size = api.fstat(fd)\n"),
    m("ZIP1MAP-open-other-name (KILL map_file real files, injected calls: the name `open` gets)",
      MF_OPEN, "    fd = api.open(name * \"x\")\n"),
    # map_file: the size
    m("ZIP1MAP-fstat-size-zero-refused (KILL map_file injected calls: a size 0 still reaches mmap, 1239-1244)",
      MF_SIZE, "        if size > 0                                     # `fstat(fd, &buf) == 0`\n"),
    m("ZIP1MAP-fstat-test-inverted (KILL map_file real files, injected calls)",
      MF_SIZE, "        if size < 0                                     # `fstat(fd, &buf) == 0`\n"),
    # map_file: the mapping
    m("ZIP1MAP-mmap-length-one-more (KILL map_file injected calls: mmap(st_size, fd))",
      MF_MMAP, "            start = api.mmap(size + 1, fd)\n"),
    m("ZIP1MAP-end-is-start (KILL map_file real files, injected calls: `end = start + st_size`)",
      MF_STOP, "            stop = start                                # `mf->end = mf->start + st_size`\n"),
    m("ZIP1MAP-end-one-past (KILL map_file real files, injected calls: `end = start + st_size`)",
      MF_STOP, "            stop = start + size + 1                     # `mf->end = mf->start + st_size`\n"),
    # map_file: the close and the verdict
    m("ZIP1MAP-descriptor-not-closed (KILL map_file real files: no descriptor kept; injected calls)",
      MF_CLOSE, "        end\n    end\n    start == MAP_FAILED && return nothing\n"),
    m("ZIP1MAP-close-only-after-fstat-success (KILL map_file injected calls: fstat fails, the descriptor is closed all the same)",
      MF_CLOSE, "            api.close(fd)\n        end\n    end\n    start == MAP_FAILED && return nothing\n"),
    m("ZIP1MAP-failure-test-inverted (KILL map_file real files and failures, injected calls)",
      MF_FAILED, "    start != MAP_FAILED && return nothing\n"),
    m("ZIP1MAP-failure-is-null (KILL map_file real failures, injected calls: mmap answers MAP_FAILED, not NULL)",
      MF_FAILED, "    start == Ptr{UInt8}(C_NULL) && return nothing\n"),
    m("ZIP1MAP-start-before-open-is-null (KILL map_file injected calls: open fails, the answer is NULL)",
      MF_INIT, "    start = Ptr{UInt8}(C_NULL)                          # `mf->start = MAP_FAILED`\n"),
    m("ZIP1MAP-end-initial-not-null",
      MF_STOP0, "    stop = Ptr{UInt8}(UInt(1))                          # `memset(mf, 0, sizeof(*mf))`\n",
      equivalent="src/pl-zip.jl map_file: the initial `stop` is read only by `mapped_file(start, stop)`, which is reached only when "
                 "`start != MAP_FAILED`; `start` leaves MAP_FAILED only inside the `size >= 0` branch, which assigns `stop` first"),
    # unmap_file
    m("ZIP1MAP-unmap-test-inverted (KILL unmap_file: the call with a start; no call without)",
      UM_IF, "    mf.start == Ptr{UInt8}(C_NULL) && api.munmap(mf.start, Int(mf.stop - mf.start))\n"),
    m("ZIP1MAP-unmap-tests-end-not-start (KILL unmap_file: a NULL start with an end is not unmapped, `if (mf->start)`)",
      UM_IF, "    mf.stop != Ptr{UInt8}(C_NULL) && api.munmap(mf.start, Int(mf.stop - mf.start))\n"),
    m("ZIP1MAP-unmap-or-not-and (KILL unmap_file: the call happens when start is set)",
      UM_IF, "    mf.start != Ptr{UInt8}(C_NULL) || api.munmap(mf.start, Int(mf.stop - mf.start))\n"),
    m("ZIP1MAP-unmap-length-negated (KILL unmap_file: the length is end - start; map_file real files: the region is gone)",
      UM_IF, "    mf.start != Ptr{UInt8}(C_NULL) && api.munmap(mf.start, Int(mf.start - mf.stop))\n"),
    # libc's calls and the constants
    m("ZIP1MAP-MAP_FAILED-not-minus-one (KILL pins; map_file real failures: an empty file, a directory)",
      C_MAPFAILED, "const MAP_FAILED = Ptr{UInt8}(typemax(UInt) - 1)\n"),
    m("ZIP1MAP-O_RDONLY-is-O_WRONLY (KILL pins; map_file real files: a write-only descriptor cannot be mapped for reading)",
      C_RDONLY, "const MAPFILE_O_RDONLY = Cint(1)\n"),
    m("ZIP1MAP-PROT_READ-with-write (KILL pins; map_file real files: a shared writable mapping of a read-only descriptor is refused)",
      C_PROT, "const MAPFILE_PROT_READ = Cint(3)\n"),
    m("ZIP1MAP-MAP_SHARED-neither-shared-nor-private (KILL pins; map_file real files: mmap refuses flags 0)",
      C_SHARED, "const MAPFILE_MAP_SHARED = Cint(0)\n"),
    m("ZIP1MAP-MAP_SHARED-is-MAP_PRIVATE",
      C_SHARED, "const MAPFILE_MAP_SHARED = Cint(2)\n",
      equivalent="src/pl-zip.jl map_file: the mapping is read-only (PROT_READ) and nothing writes the file while it is mapped, and a "
                 "shared and a private read-only mapping read the same bytes; they differ only for stores and for later alterations of the file"),
    m("ZIP1MAP-mmap-offset-one (KILL _mapfile_* libc calls; map_file real files: an offset that is no page is EINVAL)",
      L_OFFSET, "        C_NULL, size % Csize_t, MAPFILE_PROT_READ, MAPFILE_MAP_SHARED, fd, 1\n"),
    m("ZIP1MAP-close-does-nothing (KILL _mapfile_* libc calls; map_file real files: a descriptor is kept)",
      L_CLOSE, "0"),
    m("ZIP1MAP-munmap-does-nothing (KILL map_file real files, unmap_file: the region is still in /proc/self/maps)",
      L_MUNMAP, "0"),
    m("ZIP1MAP-fstat-failure-answers-zero (KILL _mapfile_* libc calls: a descriptor that is not open answers -1)",
      L_CATCH, "        e isa Base.IOError || rethrow()\n        return Int64(0)\n"),
    m("ZIP1MAP-fstat-size-one-more (KILL _mapfile_* libc calls; map_file real files: `stop - start` is st_size)",
      L_SIZE, "    return st.ioerrno == 0 ? Int64(st.size) + 1 : Int64(-1)\n"),
    m("ZIP1MAP-fstat-status-error-ignored",
      L_SIZE, "    return Int64(st.size)\n",
      equivalent="src/pl-zip.jl _mapfile_fstat: `stat` of a descriptor returns a status with `ioerrno != 0` only for ENOENT, ENOTDIR "
                 "and EINVAL (Base.checkstat); every other failure of fstat(2), EBADF included, raises the IOError the `catch` above "
                 "answers -1 for, and fstat(2) of a descriptor does not give those three"),
    # S13-ZIP2: the entry streams (pl-zip.c Sread_zip_entry, Swrite_zip_entry, Sclose_zip_entry, Scontrol_zip_entry as the Sfilter_* methods of
    # ZipEntry). Targets: test_zip1.jl reaches them directly (since S13AM zipper_open_new_file_in_zip/4 opens an entry stream from Prolog; rows ke of test_zip1_swipl.jl reach the write side too). KILL names
    # the testsets of test_zip1.jl ("Swrite_zip_entry, Sclose_zip_entry", "Sclose_zip_entry: the three ways out", "Sread_zip_entry",
    # "Scontrol_zip_entry", "ZipEntry: the record"). BLIND, no row sees them, no claim: the stderr line `Failed to get size` of
    # SIO_GETSIZE (the failure branch is not reached), and `errno = EPERM` (no twin).
    m("ZIP1MAP-ZE-read-no-reader-check-dropped (KILL Sread_zip_entry: no reader answers -1)",
      "    r === nothing && return -1\n    length(e.buf) < size && resize!(e.buf, size)\n",
      "    length(e.buf) < size && resize!(e.buf, size)\n"),
    m("ZIP1MAP-ZE-read-copies-to-index-one (KILL Sread_zip_entry: mem at index 11 gets the bytes)",
      "    n > 0 && copyto!(mem, from, e.buf, 1, n)\n",
      "    n > 0 && copyto!(mem, 1, e.buf, 1, n)\n"),
    m("ZIP1MAP-ZE-read-copy-skipped (KILL Sread_zip_entry: the bytes read)",
      "    n > 0 && copyto!(mem, from, e.buf, 1, n)\n",
      "    n > typemax(Int) && copyto!(mem, from, e.buf, 1, n)\n"),
    m("ZIP1MAP-ZE-read-copy-of-zero-bytes-allowed",
      "    n > 0 && copyto!(mem, from, e.buf, 1, n)\n",
      "    n >= 0 && copyto!(mem, from, e.buf, 1, n)\n",
      equivalent="src/pl-zip.jl Sfilter_read: `copyto!(mem, from, e.buf, 1, 0)` copies no element, so the guard `n > 0` and `n >= 0` do the same "
                 "for n == 0, and n < 0 is excluded by both"),
    m("ZIP1MAP-ZE-read-scratch-never-grown (KILL Sread_zip_entry: the first read needs a scratch vector of `size` bytes)",
      "    length(e.buf) < size && resize!(e.buf, size)\n",
      "    length(e.buf) > size && resize!(e.buf, size)\n"),
    m("ZIP1MAP-ZE-read-one-byte-short (KILL Sread_zip_entry: 100 bytes, 800 then 0)",
      "    n = Int(unzReadCurrentFile(r, e.buf, UInt(size)))\n",
      "    n = Int(unzReadCurrentFile(r, e.buf, UInt(size - 1)))\n"),
    m("ZIP1MAP-ZE-write-no-writer-check-dropped",
      "    w === nothing && return -1\n    buf = from == 1",
      "    buf = from == 1",
      equivalent="src/pl-zip.jl Sfilter_write: with no writer `zipWriteInFileInZip(nothing, buf, size)` answers ZIP_PARAMERROR "
                 "(src/minizip/zip.jl:664, `file == NULL`), so the next line answers -1 as the dropped check does"),
    m("ZIP1MAP-ZE-write-from-ignored (KILL Swrite_zip_entry: the write from index 4 of a padded vector)",
      "    buf = from == 1 ? mem : mem[from:(from + size - 1)]\n",
      "    buf = mem\n"),
    m("ZIP1MAP-ZE-write-slice-shifted (KILL Swrite_zip_entry: the write from index 4)",
      "    buf = from == 1 ? mem : mem[from:(from + size - 1)]\n",
      "    buf = from == 1 ? mem : mem[(from + 1):(from + size)]\n"),
    m("ZIP1MAP-ZE-write-one-byte-short (KILL Swrite_zip_entry: the archive holds both writes whole)",
      "    rc = zipWriteInFileInZip(w, buf, UInt(size))\n",
      "    rc = zipWriteInFileInZip(w, buf, UInt(size - 1))\n"),
    m("ZIP1MAP-ZE-write-failure-answers-size (KILL Swrite_zip_entry: a write after the close answers -1)",
      "    return rc == ZIP_OK ? size : -1\n",
      "    return rc == ZIP_OK ? size : size\n"),
    m("ZIP1MAP-ZE-write-failure-answers-zero (KILL Swrite_zip_entry: a write after the close answers -1)",
      "    return rc == ZIP_OK ? size : -1\n",
      "    return rc == ZIP_OK ? size : 0\n"),
    m("ZIP1MAP-ZE-write-success-answers-minus-one (KILL Swrite_zip_entry: the count)",
      "    return rc == ZIP_OK ? size : -1\n",
      "    return rc != ZIP_OK ? size : -1\n"),
    m("ZIP1MAP-ZE-close-code-starts-at-zero (KILL Sclose_zip_entry: a zipper with neither side answers -1)",
      "    rc = -1\n    w = z.writer\n",
      "    rc = 0\n    w = z.writer\n"),
    m("ZIP1MAP-ZE-close-writer-entry-left-open (KILL Sclose_zip_entry: a write after the close answers -1)",
      "        rc = Int(_zip_on_member(zipCloseFileInZip, w, ()))\n",
      "        rc = 0\n"),
    m("ZIP1MAP-ZE-close-reader-entry-left-open (KILL Sclose_zip_entry: the reader's current entry is closed)",
      "        rc = Int(unzCloseCurrentFile(r))\n",
      "        rc = 0\n"),
    m("ZIP1MAP-ZE-close-delayed-test-inverted (KILL Sclose_zip_entry: the three ways out)",
      "    if z.state == ZIP_CLOSE\n",
      "    if z.state != ZIP_CLOSE\n"),
    m("ZIP1MAP-ZE-close-delayed-no-release (KILL Sclose_zip_entry: state idle and owner 0 after a delayed close)",
      "        ld = e.ld\n        zrelease(z)\n",
      "        ld = e.ld\n"),
    m("ZIP1MAP-ZE-close-delayed-no-close-zipper (KILL Sclose_zip_entry: the archive is closed and the zipper cleared)",
      "        close_zipper(z, ld)\n",
      "        nothing\n"),
    m("ZIP1MAP-ZE-close-release-flag-inverted (KILL Sclose_zip_entry: release(true) gives up the owner, the plain close keeps it)",
      "    elseif (z.flags & ZIP_RELEASE_ON_CLOSE) != 0\n",
      "    elseif (z.flags & ZIP_RELEASE_ON_CLOSE) == 0\n"),
    m("ZIP1MAP-ZE-close-release-flag-no-release (KILL Sclose_zip_entry: release(true) gives up the owner)",
      "    elseif (z.flags & ZIP_RELEASE_ON_CLOSE) != 0\n        zrelease(z)\n",
      "    elseif (z.flags & ZIP_RELEASE_ON_CLOSE) != 0\n        z.state = ZIP_IDLE\n"),
    m("ZIP1MAP-ZE-close-plain-leaves-state (KILL Sclose_zip_entry: the zipper is idle after the close)",
      "        z.state = ZIP_IDLE\n    end\n    return rc\n",
      "        z.state = ZIP_CLOSE\n    end\n    return rc\n"),
    m("ZIP1MAP-ZE-control-getsize-other-action (KILL Scontrol_zip_entry: SIO_GETSIZE)",
      "    if op == SIO_GETSIZE\n",
      "    if op == SIO_GETFILENO\n"),
    m("ZIP1MAP-ZE-control-getsize-reader-test-inverted (KILL Scontrol_zip_entry: a reader answers the size, a writer -1)",
      "        r = e.z.reader\n        if r !== nothing\n",
      "        r = e.z.reader\n        if r === nothing\n"),
    m("ZIP1MAP-ZE-control-getsize-compressed (KILL Scontrol_zip_entry: 450 uncompressed bytes)",
      "                arg[] = reinterpret(Int64, info.uncompressed_size)\n",
      "                arg[] = reinterpret(Int64, info.compressed_size)\n"),
    m("ZIP1MAP-ZE-control-getsize-info-test-inverted (KILL Scontrol_zip_entry: the size of the current entry)",
      "            ) == UNZ_OK\n",
      "            ) != UNZ_OK\n"),
    m("ZIP1MAP-ZE-control-getsize-answers-minus-one (KILL Scontrol_zip_entry: SIO_GETSIZE answers 0)",
      "                return 0\n            end\n            print(_std_io",
      "                return -1\n            end\n            print(_std_io"),
    m("ZIP1MAP-ZE-control-no-reader-answers-zero (KILL Scontrol_zip_entry: a zipper with no reader answers -1)",
      "        return -1\n    elseif op == SIO_FLUSHOUTPUT",
      "        return 0\n    elseif op == SIO_FLUSHOUTPUT"),
    m("ZIP1MAP-ZE-control-flush-refused (KILL Scontrol_zip_entry: SIO_FLUSHOUTPUT answers 0)",
      "    elseif op == SIO_FLUSHOUTPUT || op == SIO_SETENCODING\n",
      "    elseif op == SIO_SETENCODING\n"),
    m("ZIP1MAP-ZE-control-encoding-refused (KILL Scontrol_zip_entry: SIO_SETENCODING answers 0)",
      "    elseif op == SIO_FLUSHOUTPUT || op == SIO_SETENCODING\n",
      "    elseif op == SIO_FLUSHOUTPUT\n"),
    m("ZIP1MAP-ZE-control-flush-and-encoding-both-needed (KILL Scontrol_zip_entry: either one alone answers 0)",
      "    elseif op == SIO_FLUSHOUTPUT || op == SIO_SETENCODING\n",
      "    elseif op == SIO_FLUSHOUTPUT && op == SIO_SETENCODING\n"),
    m("ZIP1MAP-ZE-control-other-actions-accepted (KILL Scontrol_zip_entry: the other actions answer -1)",
      "        return 0\n    end\n    return -1\nend\n",
      "        return 0\n    end\n    return 0\nend\n"),
    m("ZIP1MAP-ZE-record-scratch-not-empty (KILL ZipEntry: the record starts with an empty scratch vector)",
      "ZipEntry(z::zipper{LD}) where {LD} = ZipEntry{LD}(z, UInt8[], nothing)\n",
      "ZipEntry(z::zipper{LD}) where {LD} = ZipEntry{LD}(z, UInt8[0x00], nothing)\n"),
]
