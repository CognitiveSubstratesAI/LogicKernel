# UPSTREAM: swipl-devel packages/xpce/src/txt/textbuffer.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# C's `tb->tb_bufferA` and `tb->tb_bufferW` (text.h) are `tb.buffer.s_textA` and `tb.buffer.s_textW`; the header `tb->buffer` starts
# at offset 0 of its vector. An address in the buffer is an index into that vector, from 0 as in C.

# PORT: textbuffer.c ALLOC
const ALLOC = 256                  # increment allocation by this amount
# PORT: textbuffer.c ROUND
@inline ROUND(n::Int, r::Int)::Int = ((n + r - 1) ÷ r) * r
# PORT: textbuffer.c NormaliseIndex
@inline NormaliseIndex(tb::TextBuffer, i::Int)::Int =
    if i < 0
        0
    elseif i > tb.size
        tb.size
    else
        i
    end
# PORT: textbuffer.c Before_i as Before_i_textbuffer
@inline Before_i_textbuffer(x::Int, y::Int)::Tuple{Int, Int} = x > y ? (y, x) : (x, y)
# PORT: textbuffer.c fetch as fetchPCE
"C's macro takes `tb` from the function it stands in."
@inline fetchPCE(tb::TextBuffer, i::Int)::Int = fetch_textbuffer(tb, i)
# PORT: textbuffer.c istbA as istbA_textbuffer
@inline istbA_textbuffer(tb::TextBuffer)::Bool = isstrA(tb.buffer)
# PORT: textbuffer.c Address
"C's `memmove(Address(tb, to), Address(tb, from), n * width)`: `n` characters inside the buffer; the areas may overlap."
function Address(tb::TextBuffer, to::Int, from::Int, n::Int)::Nothing
    if istbA_textbuffer(tb)
        copyto!(tb.buffer.s_textA, to + 1, tb.buffer.s_textA, from + 1, n)
    else
        copyto!(tb.buffer.s_textW, to + 1, tb.buffer.s_textW, from + 1, n)
    end
    return nothing
end
# PORT: textbuffer.c Index
@inline Index(tb::TextBuffer, p::Int)::Int =
    tb.gap_start <= p ? tb.gap_end + (p - tb.gap_start) : p
# PORT: textbuffer.c tb_normalise_index
"The index is a `size_t`, so a negative one is a very big one and ends at the end of the text."
@inline tb_normalise_index(tb::TextBuffer, i::UInt)::Int =
    Int(maxPCE(UInt(0), minPCE(tb.size % UInt, i)))

# PORT: textbuffer.c initialiseTextBuffer
@pce function initialiseTextBuffer(tb::TextBuffer, ca::CharArray)::status
    initialiseSourceSink(tb)

    @assign tb first_fragment NIL
    @assign tb last_fragment NIL
    @assign tb editors newObject(GD.ClassChain)
    @assign tb generation ZERO
    @assign tb lsp_changes NIL
    obtainClassVariablesObject(tb)                     # dubious: subclassing?

    tb.undo_buffer = nothing
    tb.buffer.s_textA = nothing
    if notDefault(ca)
        str_cphdr(tb.buffer, ca.data)
    else
        str_cphdr(tb.buffer, str_nl(nothing))          # ASCII
    end

    clear_textbuffer(tb)                               # (re)initialise buffer

    notDefault(ca) && insertTextBuffer(tb, ZERO, ca, ONE)
    @assign tb modified OFF

    return SUCCEED
end

# PORT: textbuffer.c unlinkTextBuffer
@pce function unlinkTextBuffer(tb::TextBuffer)::status
    if notNil(tb.editors)                              # NIL if ->initialise failed
        @for_chain tb.editors editor begin
            sendPCE(ReceiverOfEditor(editor), NAME_lostTextBuffer)
        end
        clearChain(tb.editors)
    end

    while notNil(tb.first_fragment)                    # destroy fragments
        freeObject(tb.first_fragment)
    end

    if tb.buffer.s_text !== nothing                    # deallocate the buffer
        tb.buffer.s_textA = nothing
    end

    if tb.undo_buffer !== nothing
        destroyUndoBuffer(tb.undo_buffer)
        tb.undo_buffer = nothing
    end

    return SUCCEED
end

# PORT: textbuffer.c getConvertTextBuffer
@pce function getConvertTextBuffer(ctx::PceAny, e::Editor)::Union{Nothing, TextBuffer}
    return e.text_buffer
end

# PORT: textbuffer.c storeTextBuffer
@pce function storeTextBuffer(tb::TextBuffer, file::FileObj)::status
    oenc = file.fd.encoding

    @TRY storeSlotsObject(tb, file)
    storeIntFile(file, toInt(tb.size))

    file.fd.encoding = ENC_UTF8
    for i in 0:(tb.size - 1)
        Sputcode(fetch_textbuffer(tb, i), file.fd)
    end
    file.fd.encoding = oenc

    return checkErrorFile(file)
end

# PORT: textbuffer.c loadTextBuffer
@pce function loadTextBuffer(tb::TextBuffer, fd::IOSTREAM, def::ClassDef)::status
    oenc = fd.encoding
    chr = 0

    @TRY loadSlotsObject(tb, fd, def)
    obtainClassVariablesObject(tb)

    if isNil(tb.syntax)
        @assign tb syntax getClassVariableValueObject(tb, NAME_syntax)
    end
    if !isName(tb.encoding)
        @assign tb encoding NAME_text
    end

    @assign tb editors newObject(GD.ClassChain)
    tb.size = loadWord(fd)
    tb.allocated = ROUND(tb.size, ALLOC)

    str_cphdr(tb.buffer, str_nl(nothing))
    tb.buffer.s_textA = zeros(charA, tb.allocated)

    if GD.restoreVersion <= 17                         # PRE Unicode
        Sfread(tb.buffer.s_textA, 1, tb.size, fd)
    else
        end_ = tb.size
        a = tb.buffer.s_textA

        fd.encoding = ENC_UTF8

        i = 0
        while i < end_
            chr = Sgetcode(fd)

            if chr <= 0xff
                a[i + 1] = chr % charA
            else
                break
            end
            i += 1
        end

        if i < end_                                    # non-ISO characters: promote
            w = zeros(charW, tb.allocated)
            copyto!(w, 1, a, 1, i)

            tb.buffer.s_textW = w
            tb.buffer.s_iswide = true
            w[i + 1] = chr % charW
            i += 1

            while i < end_
                chr = Sgetcode(fd)

                w[i + 1] = chr % charW
                i += 1
            end
        end
        fd.encoding = oenc
    end

    tb.gap_start = tb.size
    tb.gap_end = tb.allocated

    if tb.lines == 0
        tb.lines = -1                                  # indicate invalid
        tb.lines = count_lines_textbuffer(tb, 0, tb.size)
    end

    tb.changed_start = tb.size
    tb.changed_end = 0
    CmodifiedTextBuffer(tb, OFF)
    @assign tb generation ZERO

    return SUCCEED
end

# PORT: textbuffer.c cloneTextBuffer
@pce function cloneTextBuffer(tb::TextBuffer, clone::TextBuffer)::status
    clonePceSlots(tb, clone)

    clone.undo_buffer = nothing
    clone.buffer = assignString(PceString(), tb.buffer)    # C copies the struct; a record of its own here
    if istbA_textbuffer(tb)
        clone.buffer.s_textA = tb.buffer.s_textA[1:(clone.allocated)]
    else
        clone.buffer.s_textW = tb.buffer.s_textW[1:(clone.allocated)]
    end
    clone.changed_start = clone.size
    clone.changed_end = 0

    return SUCCEED
end

# ── EDITOR ───────────────────────────────────────────────────────────────────────────────────────────────

# PORT: textbuffer.c attachTextBuffer
@pce function attachTextBuffer(tb::TextBuffer, e::Editor)::status
    return appendChain(tb.editors, e)
end

# PORT: textbuffer.c detachTextBuffer
@pce function detachTextBuffer(tb::TextBuffer, e::Editor)::status
    deleteChain(tb.editors, e)

    return SUCCEED
end

# ── REPORT ERRORS ────────────────────────────────────────────────────────────────────────────────────────

# PORT: textbuffer.c reportTextBuffer
@pce function reportTextBuffer(
    tb::TextBuffer, kind::Name, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    to = getPCE(tb, NAME_reportTo)
    if to !== nothing && notNil(to)
        av = Vector{PceAny}(undef, argc + 2)

        av[1] = kind
        av[2] = fmt
        copyArgs(argc, argv, @view av[3:end])

        editor = getPCE(to, NAME_container, GD.ClassEditor)
        if editor !== nothing
            sendv(editor, NAME_report, argc + 2, av)
        else
            sendv(to, NAME_report, argc + 2, av)
        end

        return SUCCEED
    end

    return printReportObject(tb, kind, fmt, argc, argv)
end

# ── FORWARDING CHANGES ───────────────────────────────────────────────────────────────────────────────────

# PORT: textbuffer.c changedTextBuffer
@pce function changedTextBuffer(tb::TextBuffer)::status
    if tb.changed_start <= tb.changed_end
        av = PceAny[toInt(tb.changed_start), toInt(tb.changed_end)]

        @for_cell cell tb.editors begin
            qadSendv(cell.value, NAME_ChangedRegion, 2, av)
        end
    end

    tb.changed_start = tb.size
    tb.changed_end = 0

    return SUCCEED
end

# PORT: textbuffer.c ChangedRegionTextBuffer
@pce function ChangedRegionTextBuffer(tb::TextBuffer, start::PceInt, end_::PceInt)::status
    s = valInt(start)
    e = valInt(end_)

    if s > e
        tmp = s
        s = e
        e = tmp
    end
    start_change(tb, s)
    end_change(tb, e)

    return changedTextBuffer(tb)
end

# PORT: textbuffer.c ChangedFragmentListTextBuffer
@pce function ChangedFragmentListTextBuffer(tb::TextBuffer)::status
    @for_cell cell tb.editors begin
        qadSendv(cell.value, NAME_ChangedFragmentList, 0, PceAny[])
    end

    return SUCCEED
end

# ── OBJECT LEVEL OPERATIONS ──────────────────────────────────────────────────────────────────────────────

# PORT: textbuffer.c clearTextBuffer
@pce function clearTextBuffer(tb::TextBuffer)::status
    clear_textbuffer(tb)

    return changedTextBuffer(tb)
end

# PORT: textbuffer.c insertFileTextBuffer
@pce function insertFileTextBuffer(
    tb::TextBuffer, where_::PceInt, file::SourceSink, times::PceInt
)::status
    isDefault(times) && (times = ONE)

    valInt(times) <= 0 && return SUCCEED

    if insert_file_textbuffer(tb, valInt(where_), valInt(times), file)
        return changedTextBuffer(tb)
    end

    return FAIL
end

# PORT: textbuffer.c insertTextBuffer
@pce function insertTextBuffer(
    tb::TextBuffer, where_::PceInt, ca::CharArray, times::PceInt
)::status
    isDefault(times) && (times = ONE)

    insert_textbuffer(tb, valInt(where_), valInt(times), ca.data)

    return changedTextBuffer(tb)
end

# PORT: textbuffer.c CAppendTextBuffer
@pce function CAppendTextBuffer(tb::TextBuffer, text::String)::status
    s = PceString()

    str_set_ascii(s, text)
    insert_textbuffer_shift(tb, tb.size, 1, s, false)

    return changedTextBuffer(tb)
end

# PORT: textbuffer.c appendTextBuffer
@pce function appendTextBuffer(tb::TextBuffer, ca::CharArray, times::PceInt)::status
    isDefault(times) && (times = ONE)

    insert_textbuffer_shift(tb, tb.size, valInt(times), ca.data, false)    # don't shift fragments!

    return changedTextBuffer(tb)
end

# PORT: textbuffer.c formatTextBuffer
@pce function formatTextBuffer(
    tb::TextBuffer, fmt::CharArray, argc::Int, argv::AbstractVector{PceAny}
)::status
    s = PceString()

    @TRY str_writefv(s, fmt, argc, argv)
    insert_textbuffer_shift(tb, tb.size, 1, s, false)  # don't shift fragments!
    str_unalloc(s)

    return changedTextBuffer(tb)
end

# PORT: textbuffer.c deleteTextBuffer
@pce function deleteTextBuffer(tb::TextBuffer, where_::PceInt, times::PceInt)::status
    isDefault(times) && (times = ONE)

    delete_textbuffer(tb, valInt(where_), valInt(times))

    return changedTextBuffer(tb)
end

# PORT: textbuffer.c saveTextBuffer
@pce function saveTextBuffer(
    tb::TextBuffer, file::SourceSink, from::PceInt, len::PceInt
)::status
    clear_modified = isDefault(from) && isDefault(len)

    isDefault(from) && (from = ZERO)
    isDefault(len) && (len = toInt(tb.size))

    if save_textbuffer(tb, valInt(from), valInt(len), file)
        clear_modified && CmodifiedTextBuffer(tb, OFF)
        return SUCCEED
    end

    return FAIL
end

# PORT: textbuffer.c getSizeTextBuffer
@pce function getSizeTextBuffer(tb::TextBuffer)::PceInt
    return toInt(tb.size)
end

# PORT: textbuffer.c CmodifiedTextBuffer
@pce function CmodifiedTextBuffer(tb::TextBuffer, val::BoolObj)::status
    tb.modified != val && sendv(tb, NAME_modified, 1, PceAny[val])

    if val == ON
        tb.generation = toInt(valInt(tb.generation) + 1)
    end

    return SUCCEED
end

# PORT: textbuffer.c modifiedTextBuffer
@pce function modifiedTextBuffer(tb::TextBuffer, val::BoolObj)::status
    if tb.modified != val
        @assign tb modified val

        val == OFF && checkpointUndoTextBuffer(tb)

        @for_cell cell tb.editors begin
            forwardModifiedEditor(cell.value, val)
        end
    end

    return SUCCEED
end

# PORT: textbuffer.c getCharacterTextBuffer
@pce function getCharacterTextBuffer(tb::TextBuffer, where_::PceInt)::PceInt
    c = fetch_textbuffer(tb, valInt(where_))

    c >= 0 && return toInt(c)

    return nothing
end

# PORT: textbuffer.c characterTextBuffer
@pce function characterTextBuffer(tb::TextBuffer, where_::PceInt, c::PceInt)::status
    @TRY store_textbuffer(tb, valInt(where_), valInt(c) % uchar_t)

    return changedTextBuffer(tb)
end

# PORT: textbuffer.c transposeTextBuffer
@pce function transposeTextBuffer(
    tb::TextBuffer, f1::PceInt, t1::PceInt, f2::PceInt, t2::PceInt
)::status
    transpose_textbuffer(tb, valInt(f1), valInt(t1), valInt(f2), valInt(t2))

    return changedTextBuffer(tb)
end

# PORT: textbuffer.c downcaseTextBuffer
@pce function downcaseTextBuffer(tb::TextBuffer, from::PceInt, len::PceInt)::status
    downcase_textbuffer(tb, valInt(from), valInt(len))

    return changedTextBuffer(tb)
end

# PORT: textbuffer.c upcaseTextBuffer
@pce function upcaseTextBuffer(tb::TextBuffer, from::PceInt, len::PceInt)::status
    upcase_textbuffer(tb, valInt(from), valInt(len))

    return changedTextBuffer(tb)
end

# PORT: textbuffer.c capitaliseTextBuffer
@pce function capitaliseTextBuffer(tb::TextBuffer, from::PceInt, len::PceInt)::status
    capitalise_textbuffer(tb, valInt(from), valInt(len))

    return changedTextBuffer(tb)
end

# PORT: textbuffer.c getScanTextBuffer
@pce function getScanTextBuffer(
    tb::TextBuffer, from::PceInt, unit::Name, amount::PceInt, az::Name
)::PceInt
    isDefault(amount) && (amount = ONE)
    if isDefault(az)
        az = valInt(amount) >= 0 ? NAME_end : NAME_start
    end

    return toInt(
        scan_textbuffer(
            tb, valInt(from), unit, valInt(amount), az == NAME_start ? Int('a') : Int('z')
        )
    )
end

# PORT: textbuffer.c contentsTextBuffer
@pce function contentsTextBuffer(tb::TextBuffer, ca::CharArray)::status
    clearTextBuffer(tb)
    return appendTextBuffer(tb, ca, ONE)
end

# PORT: textbuffer.c getSubTextBuffer
@pce function getSubTextBuffer(
    tb::TextBuffer, from::PceInt, to::PceInt
)::Union{Nothing, StringObj}
    s = PceString()
    f = isDefault(from) ? 0 : valInt(from)
    t = isDefault(to) ? tb.size : valInt(to)

    str_sub_text_buffer(tb, s, f, t - f)
    return StringToString(s)
end

# PORT: textbuffer.c getContentsTextBuffer
@pce function getContentsTextBuffer(
    tb::TextBuffer, from::PceInt, length::PceInt
)::Union{Nothing, StringObj}
    isDefault(from) && (from = ZERO)

    return getSubTextBuffer(tb, from, isDefault(length) ? DEFAULT : add(from, length))
end

# PORT: textbuffer.c forAllFragmentsTextBuffer
@pce function forAllFragmentsTextBuffer(tb::TextBuffer, msg::Code)::status
    size = 0
    rc = SUCCEED

    f = tb.first_fragment
    while notNil(f)
        size += 1
        f = f.next
    end
    argv = Vector{PceAny}(undef, size)

    i = 0
    f = tb.first_fragment
    while notNil(f)
        argv[i + 1] = f
        i += 1
        f = f.next
    end

    for i in 0:(size - 1)
        if !isFreedObj(argv[i + 1])
            if !forwardCodev(msg, 1, @view argv[(i + 1):(i + 1)])
                rc = FAIL
                break
            end
        end
    end

    return rc
end

# PORT: textbuffer.c getFindAllFragmentsTextBuffer
@pce function getFindAllFragmentsTextBuffer(
    tb::TextBuffer, msg::Code
)::Union{Nothing, Chain}
    result::Chain = answerObject(GD.ClassChain)

    f = tb.first_fragment
    while notNil(f)
        if isDefault(msg) || forwardCodev(msg, 1, PceAny[f])
            appendChain(result, f)
        end
        f = f.next
    end

    return result
end

# PORT: textbuffer.c getFindFragmentTextBuffer
@pce function getFindFragmentTextBuffer(tb::TextBuffer, msg::Code)::Union{Nothing, Fragment}
    f = tb.first_fragment
    while notNil(f)
        forwardCodev(msg, 1, PceAny[f]) && return f
        f = f.next
    end

    return nothing
end

# PORT: textbuffer.c getFindTextBuffer
@pce function getFindTextBuffer(
    tb::TextBuffer,
    from::PceInt,
    str::StringObj,
    times::PceInt,
    start::Name,
    exactcase::BoolObj,
    wordmode::BoolObj
)::PceInt
    isDefault(times) && (times = ONE)

    az = if isDefault(start)
        valInt(times) >= 0 ? Int('z') : Int('a')
    else
        start == NAME_start ? Int('a') : Int('z')
    end
    ec = exactcase == ON || isDefault(exactcase)
    wm = !(wordmode == OFF || isDefault(wordmode))

    result = find_textbuffer(tb, valInt(from), str.data, valInt(times), az, ec, wm)
    result < 0 && return nothing

    return toInt(result)
end

# ── SCANNING ─────────────────────────────────────────────────────────────────────────────────────────────

# Find a position by scanning the text. The scan starts at `from' and returns the index resulting from skipping `amount' `units'. A
# unit consists of the unit itself and a separator (with the exception of characters that have a zero length separator between them).
# One can scan for the start of a unit or for the end of the unit. The start of the unit returns the first index of the unit. The end
# returns the first index of the separator between this unit and the next. Below are the definitions of the units recognised currently.
#
#   NAME_character  A character unit has no start, nor an end.
#   NAME_word       A word consists of a contiguous string of `alNum' characters (digits + letters + _). A separator is a contiguous
#                   string of 'non-alNum' characters.
#   NAME_line       A line consists of a (possible empty) string of non-'\n' characters. A separator is exactly one '\n'.
#   NAME_sentence   A sentence separator is a seqence [.!?], followed by a non-empty sequence of blank characters. The sentence
#                   separator is a sequence of any character except for the sentence separator sequence.
#   NAME_paragraph  A paragraph separator is sequence of blank lines.
#   NAME_term       A term if either: a) a series of alnum characters, b) a quoted string, c) a string with matching brackets at its
#                   start end end, d) case a), immediately followed by case c).
#
# Negative amount scans backwards. The returned index is in the range [0, size).

# PORT: textbuffer.c ends_sentence
@pce function ends_sentence(tb::TextBuffer, here::Int)::status
    return matchRegex(tb.syntax.sentence_end, tb, toInt(here), DEFAULT)
end

# PORT: textbuffer.c parsep_line_textbuffer
@pce function parsep_line_textbuffer(tb::TextBuffer, here::Int)::status
    rval = matchRegex(tb.syntax.paragraph_end, tb, toInt(here), DEFAULT)

    @DEBUG NAME_paragraph Cprintf(
        "parsep_line_textbuffer(%s, %d) --> %s\n", pp(tb), here, rval ? "yes" : "no"
    )

    return rval
end

# PORT: textbuffer.c all_layout
@pce function all_layout(tb::TextBuffer, from::Int, to::Int)::Bool
    syntax = tb.syntax

    while from < to && tislayout(syntax, fetchPCE(tb, from))
        from += 1
    end

    return from == to
end

# PORT: textbuffer.c forward_skip_par_textbuffer
@pce function forward_skip_par_textbuffer(tb::TextBuffer, here::Int)::Int
    size = tb.size

    while here < size && parsep_line_textbuffer(tb, here)
        h = scan_textbuffer(tb, here, NAME_line, 1, Int('a'))
        all_layout(tb, here, h) || return h
        here = h
    end
    while here < size && !parsep_line_textbuffer(tb, here)
        here = scan_textbuffer(tb, here, NAME_line, 1, Int('a'))
    end

    return here
end

# PORT: textbuffer.c backward_skip_par_textbuffer
@pce function backward_skip_par_textbuffer(tb::TextBuffer, here::Int)::Int
    here = scan_textbuffer(tb, here, NAME_line, -1, Int('a'))

    while here > 0 && parsep_line_textbuffer(tb, here)
        h = scan_textbuffer(tb, here, NAME_line, -1, Int('a'))
        all_layout(tb, h, here) || return h
        here = h
    end
    while here > 0 && !parsep_line_textbuffer(tb, here)
        here = scan_textbuffer(tb, here, NAME_line, -1, Int('a'))
    end

    return here
end

# PORT: textbuffer.c scan_textbuffer
@pce function scan_textbuffer(
    tb::TextBuffer, from::Int, unit::Name, amount::Int, az::Int
)::Int
    size = tb.size
    syntax = tb.syntax

    @DEBUG NAME_scan Cprintf(
        "scan_textbuffer(%s, %d, %s, %d, %c)\n", pp(tb), from, pp(unit), amount, az
    )

    here = from

    if unit == NAME_character
        here = from + amount                           # 'az' does not count (no separator)
        return NormaliseIndex(tb, here)
    elseif unit == NAME_word
        if az == Int('a')
            if amount <= 0
                while here > 0 && amount <= 0
                    while !tisalnum(syntax, fetchPCE(tb, here)) && here > 0
                        here -= 1
                    end
                    while tisalnum(syntax, fetchPCE(tb, here)) && here > 0
                        here -= 1
                    end
                    amount += 1
                end
                return here == 0 ? here : here + 1
            else
                while here < size && amount > 0
                    while tisalnum(syntax, fetchPCE(tb, here)) && here < size
                        here += 1
                    end
                    while !tisalnum(syntax, fetchPCE(tb, here)) && here < size
                        here += 1
                    end
                    amount -= 1
                end
                return here
            end
        else                                           # 'z' mode
            if amount >= 0
                while here < size && amount >= 0
                    while !tisalnum(syntax, fetchPCE(tb, here)) && here < size
                        here += 1
                    end
                    while tisalnum(syntax, fetchPCE(tb, here)) && here < size
                        here += 1
                    end
                    amount -= 1
                end
                return here
            else
                while here > 0 && amount < 0
                    while tisalnum(syntax, fetchPCE(tb, here)) && here > 0
                        here -= 1
                    end
                    while !tisalnum(syntax, fetchPCE(tb, here)) && here > 0
                        here -= 1
                    end
                    amount -= 1                        # as in C
                end
                return here == 0 ? here : here + 1
            end
        end
    elseif unit == NAME_line
        if az == Int('a')                              # return first char of line
            if amount <= 0
                while here >= 0 && amount <= 0
                    tisendsline(syntax, fetchPCE(tb, here)) && (here -= 1)
                    while here >= 0 && !tisendsline(syntax, fetchPCE(tb, here))
                        here -= 1
                    end
                    amount += 1
                end
                return here < 0 ? 0 : here + 1
            else
                while here <= size && amount > 0
                    while here <= size && !tisendsline(syntax, fetchPCE(tb, here))
                        here += 1
                    end
                    here += 1
                    amount -= 1
                end
                return here >= size ? size : here
            end
        else                                           # 'z' case
            if amount >= 0
                while true
                    while here <= size && !tisendsline(syntax, fetchPCE(tb, here))
                        here += 1
                    end
                    (here >= size || amount == 0) && return here > size ? size : here
                    here += 1
                    amount -= 1
                end
            else
                while true
                    while here > 0 && !tisendsline(syntax, fetchPCE(tb, here))
                        here -= 1
                    end
                    (here <= 0 || amount == 0) && return here < 0 ? 0 : here
                    here -= 1
                    amount += 1
                end
            end
        end
    elseif unit == NAME_sentence
        if az == Int('z')
            if amount >= 0
                while here < size && amount >= 0
                    here += 1
                    while here < size && !ends_sentence(tb, here)
                        here += 1
                    end
                    amount -= 1
                end
                return here
            else
                while here > 0 && !ends_sentence(tb, here)
                    here -= 1
                end
                while here > 0 && amount < 0
                    here -= 1
                    while here > 0 && !ends_sentence(tb, here)
                        here -= 1
                    end
                    amount += 1
                end
                return here
            end
        else                                           # 'a' case
            if amount <= 0
                while here > 0 && amount <= 0
                    here -= 1
                    while here > 0 && tislayout(syntax, fetchPCE(tb, here))
                        here -= 1
                    end
                    while here > 0 && !ends_sentence(tb, here)
                        here -= 1
                    end
                    amount += 1
                end
                while here < size && tislayout(syntax, fetchPCE(tb, here))
                    here += 1
                end
                return here
            else
                while here < size && amount > 0
                    here += 1
                    while here < size && !ends_sentence(tb, here)
                        here += 1
                    end
                    amount -= 1
                end
                while here < size && tislayout(syntax, fetchPCE(tb, here))
                    here += 1
                end
                return here
            end
        end
    elseif unit == NAME_paragraph
        if az == Int('z')
            if amount >= 0
                here = scan_textbuffer(tb, here, NAME_line, 0, Int('a'))
                while here < size && amount >= 0
                    here = forward_skip_par_textbuffer(tb, here)
                    amount -= 1
                end
                return here
            else
                while here > 0 && amount < 0
                    here -= 1
                    here = backward_skip_par_textbuffer(tb, here)
                    amount += 1
                end
                return here
            end
        else                                           # the 'a' case
            if amount > 0
                while here < size && amount > 0
                    here = forward_skip_par_textbuffer(tb, here)
                    amount -= 1
                end
                return here
            else
                while here > 0 && amount <= 0
                    here = backward_skip_par_textbuffer(tb, here)
                    amount += 1
                end
                if parsep_line_textbuffer(tb, here)
                    here = scan_textbuffer(tb, here, NAME_line, 1, Int('a'))
                end
                return here
            end
        end
    elseif unit == NAME_term
        if amount > 0                                  # forwards
            while here < size && amount > 0
                while here < size && !tischtype(syntax, fetchPCE(tb, here), AN | OB | QT)
                    here += 1
                end
                amount == 1 && az == Int('a') && return here
                while here < size && tisalnum(syntax, fetchPCE(tb, here))
                    here += 1
                end
                if tisquote(syntax, fetchPCE(tb, here))
                    h = getMatchingQuoteTextBuffer(tb, toInt(here), NAME_forward)
                    h === nothing && return here
                    here = valInt(h) + 1
                elseif tisopenbrace(syntax, fetchPCE(tb, here))
                    h = getMatchingBracketTextBuffer(tb, toInt(here), DEFAULT)
                    h === nothing && return here
                    here = valInt(h) + 1
                end
                amount -= 1
            end
            return here
        elseif amount < 0                              # backwards
            while here > 0 && amount < 0
                here -= 1
                while here > 0 && !tischtype(syntax, fetchPCE(tb, here), AN | CB | QT)
                    here -= 1
                end
                amount == -1 && az == Int('z') && return here + 1
                if tisquote(syntax, fetchPCE(tb, here))
                    h = getMatchingQuoteTextBuffer(tb, toInt(here), NAME_backward)
                    h === nothing && return here
                    here = valInt(h)
                elseif tisclosebrace(syntax, fetchPCE(tb, here))
                    h = getMatchingBracketTextBuffer(tb, toInt(here), DEFAULT)
                    h === nothing && return here
                    here = valInt(h)
                end
                if tisalnum(syntax, fetchPCE(tb, here - 1))
                    while here > 0 && tisalnum(syntax, fetchPCE(tb, here - 1))
                        here -= 1
                    end
                end
                amount += 1
            end
            return here
        end
        return here
    else
        return 0                                       # C: fail
    end
end

# PORT: textbuffer.c getMatchingQuoteTextBuffer
@pce function getMatchingQuoteTextBuffer(
    tb::TextBuffer, idx::PceInt, direction::Name
)::PceInt
    i = valInt(idx)
    c = fetchPCE(tb, i)
    syntax = tb.syntax

    tisquote(tb.syntax, c) || return nothing           # must start on quote

    if direction == NAME_forward
        i0 = i
        quoteisescape = tisstringescape(syntax, c, c)

        i += 1
        while i < tb.size
            c2 = fetchPCE(tb, i)

            if c2 == c
                if quoteisescape && i + 1 < tb.size && fetchPCE(tb, i + 1) == c
                    i += 1                             # Prolog 'Can''t' syntax!
                    @goto next
                end
                if i - 1 > i0 && (c2 = fetchPCE(tb, i - 1)) != c &&
                    tisstringescape(syntax, c, c2)
                    @goto next
                end

                return toInt(i)
            end
            @label next
            i += 1
        end
    else                                               # if ( direction == NAME_backward )
        i -= 1
        while i >= 0
            c2 = fetchPCE(tb, i)

            if c2 == c
                i == 0 && return toInt(i)
                if tisstringescape(syntax, c, fetchPCE(tb, i - 1))
                    tisstringescape(syntax, c, c) && (i -= 1)    # Prolog 'Can''t' syntax!
                else
                    return toInt(i)
                end
            end
            i -= 1
        end
    end

    return nothing
end

# ── SYNTAX HANDLING ──────────────────────────────────────────────────────────────────────────────────────

# PORT: textbuffer.c SST_PLAIN
const SST_PLAIN = 0x0100 % Int     # syntax-state
# PORT: textbuffer.c SST_COMMENT1
const SST_COMMENT1 = 0x0200 % Int  # 1-character comment-string
# PORT: textbuffer.c SST_COMMENT2
const SST_COMMENT2 = 0x0400 % Int  # 2-character comment-string
# PORT: textbuffer.c SST_STRING
const SST_STRING = 0x0800 % Int    # string (low-order is start)
# PORT: textbuffer.c SST_QQ
const SST_QQ = 0x1000 % Int        # Quasi quotation

"C's `s[i]` of a `const char *`: signed, 0 after the last one."
@inline charat(s::AbstractVector{UInt8}, i::Int)::Int =
    i < length(s) ? Int(s[i + 1] % Int8) : 0

# PORT: textbuffer.c match_syntax
"`here` stays where it is, as in C."
@pce function match_syntax(tb::TextBuffer, here::Int, s::AbstractVector{UInt8})::Bool
    for i in 0:(length(s) - 1)
        if fetchPCE(tb, here) != charat(s, i)
            return false
        end
    end

    return true
end

# PORT: textbuffer.c scan_syntax_textbuffer
@pce function scan_syntax_textbuffer(
    tb::TextBuffer, from::Int, to::Int, flags::Int, start::Union{Nothing, Ref{Int}}
)::Int
    here = from                                        # current position
    syntax = tb.syntax                                 # syntax-table
    state = SST_PLAIN                                  # initial/current state
    tokenstart = from
    qq_start = nothing

    if notNil(syntax.qq_start)
        qq_start = codeunits(strName(syntax.qq_start))
    end

    while here < to
        c = fetchPCE(tb, here)
        # strings
        if tisquote(syntax, c)
            quoteisescape = tisstringescape(syntax, c, c)

            # Prolog 0'char syntax
            if c == Int('\'') && syntax.language == NAME_prolog && here > 0
                c0 = fetchPCE(tb, here - 1)
                if iswdigit(c0)                        # or <digit><number>
                    if c0 == Int('0')
                        here += 1                      # ignore this char
                        if here >= to
                            tokenstart = here - 2
                            state = SST_STRING
                            break
                        end
                    end
                    @goto cont
                end
            end

            state = SST_STRING | c
            tokenstart = here
            here += 1
            while here < to
                c2 = fetchPCE(tb, here)

                if c2 == c
                    if quoteisescape && here + 1 < tb.size && fetchPCE(tb, here + 1) == c
                        here += 1
                        @goto next
                    end
                    if here - 1 > tokenstart &&
                        (c2 = fetchPCE(tb, here - 1)) != c &&
                        tisstringescape(syntax, c, c2)
                        @goto next
                    end
                    state = SST_PLAIN
                    @goto cont
                elseif c2 == Int('\\')
                    here += 1                          # skip next
                end
                @label next
                here += 1
            end
        elseif tiscommentstart(syntax, c)              # COMMENT (1)
            tokenstart = here
            here += 1
            while here < to
                c1 = fetchPCE(tb, here)
                tiscommentend(syntax, c1) && @goto cont
                here += 1
            end
            state = SST_COMMENT1
            break
        elseif tiscommentstart1(syntax, c) &&
            tiscommentstart2(syntax, fetchPCE(tb, here + 1))
            tokenstart = here
            here += 4
            while here < to
                c1 = fetchPCE(tb, here - 1)
                if tiscommentend2(syntax, c1)
                    c1 = fetchPCE(tb, here - 2)
                    tiscommentend1(syntax, c1) && @goto cont
                end
                here += 1
            end
            state = SST_COMMENT2
            break
        elseif qq_start !== nothing &&
            c == charat(qq_start, 0) &&
            match_syntax(tb, here + 1, @view qq_start[2:end])
            if notNil(syntax.qq_end)
                qq_end = codeunits(strName(syntax.qq_end))
            else
                @goto cont                             # no end. Warning?
            end
            tokenstart = here
            here += length(qq_start)
            while here < to
                c1 = fetchPCE(tb, here)

                if c1 == charat(qq_end, 0) &&
                    match_syntax(tb, here + 1, @view qq_end[2:end])
                    here += length(qq_end)
                    @goto cont
                end
                here += 1
            end
            state = SST_QQ
            break
        end

        @label cont
        here += 1
    end

    start !== nothing && (start[] = tokenstart)

    return state
end

# PORT: textbuffer.c getScanSyntaxTextBuffer
@pce function getScanSyntaxTextBuffer(
    tb::TextBuffer, f::PceInt, t::PceInt
)::Union{Nothing, PceTuple}
    from = NormaliseIndex(tb, valInt(f))
    to = NormaliseIndex(tb, valInt(t))
    start = Ref{Int}(0)

    to == tb.size && (to -= 1)
    s = scan_syntax_textbuffer(tb, from, to, 0, start)
    s &= 0xff00
    if s == SST_PLAIN
        class = NAME_code
    elseif s == SST_COMMENT1 || s == SST_COMMENT2
        class = NAME_comment
    elseif s == SST_STRING
        class = NAME_string
    elseif s == SST_QQ
        class = NAME_quasiQuotation
    else
        @pceassert false
        return nothing
    end

    return answerObject(GD.ClassTuple, class, toInt(start[]))
end

# PORT: textbuffer.c inStringTextBuffer
@pce function inStringTextBuffer(tb::TextBuffer, pos::PceInt, from::PceInt)::status
    idx = valInt(pos)
    here = isDefault(from) ? 0 : valInt(from)
    syntax = tb.syntax

    while here <= idx
        c = fetchPCE(tb, here)

        if tisquote(syntax, c)
            @DEBUG NAME_inString Cprintf("here = %ld (idx = %ld)\n", here, idx)

            # Prolog 0'char syntax
            if c == Int('\'') && syntax.name == NAME_prolog && here > 0
                c0 = fetchPCE(tb, here - 1)

                if iswdigit(c0)
                    c0 == Int('0') && idx == here + 1 && return SUCCEED
                    here += 1
                    continue
                end
            end

            match = getMatchingQuoteTextBuffer(tb, toInt(here), NAME_forward)
            if match !== nothing
                @DEBUG NAME_inString Cprintf("Matching: %ld\n", valInt(match))
                here = valInt(match)
                here >= idx && return SUCCEED
            else
                return SUCCEED
            end
        end
        here += 1
    end

    return FAIL
end

# PORT: textbuffer.c MAXBRACKETS
const MAXBRACKETS = 1000           # ???

# PORT: textbuffer.c getMatchingBracketTextBuffer
@pce function getMatchingBracketTextBuffer(
    tb::TextBuffer, idx::PceInt, bracket::PceInt
)::PceInt
    i = valInt(idx)
    stack = zeros(Int, MAXBRACKETS)                    # grows if there are more
    depth = 1
    syntax = tb.syntax

    c = notDefault(bracket) ? valInt(bracket) : fetchPCE(tb, i)
    stack[1] = c

    if tisopenbrace(syntax, c)
        ic = 1
    elseif tisclosebrace(syntax, c)
        ic = -1
    else
        return nothing
    end

    i += ic
    while i >= 0 && i < tb.size
        c = fetchPCE(tb, i)

        depth < length(stack) || append!(stack, zeros(Int, MAXBRACKETS))
        if tisopenbrace(syntax, c)
            ic > 0 && (stack[depth + 1] = c)
            depth += ic

            if ic < 0 && !tismatching(syntax, c, stack[depth + 1])
                errorPce(tb, NAME_mismatchedBracket)
                return nothing
            end
        elseif tisclosebrace(syntax, c)
            ic < 0 && (stack[depth + 1] = c)
            depth -= ic

            if ic > 0 && !tismatching(syntax, c, stack[depth + 1])
                errorPce(tb, NAME_mismatchedBracket)
                return nothing
            end
        elseif tisquote(syntax, c)
            mb = getMatchingQuoteTextBuffer(
                tb, toInt(i), ic > 0 ? NAME_forward : NAME_backward
            )
            if mb !== nothing
                i = valInt(mb)
            else
                return nothing
            end
        end
        depth == 0 && return toInt(i)
        i += ic
    end

    return nothing
end

# PORT: textbuffer.c getSkipBlanksTextBuffer
@pce function getSkipBlanksTextBuffer(
    tb::TextBuffer, where_::PceInt, direction::Name, skipnl::BoolObj
)::PceInt
    pos = valInt(where_)
    size = tb.size

    pos = NormaliseIndex(tb, pos)
    isDefault(skipnl) && (skipnl = ON)
    isDefault(direction) && (direction = NAME_forward)

    if direction == NAME_forward
        if skipnl == OFF
            while pos < size && tisblank(tb.syntax, fetchPCE(tb, pos))
                pos += 1
            end
        else
            while pos < size && tislayout(tb.syntax, fetchPCE(tb, pos))
                pos += 1
            end
        end
    else
        if skipnl == OFF
            while pos > 0 && tisblank(tb.syntax, fetchPCE(tb, pos - 1))
                pos -= 1
            end
        else
            while pos > 0 && tislayout(tb.syntax, fetchPCE(tb, pos - 1))
                pos -= 1
            end
        end
    end

    return toInt(pos)
end

# PORT: textbuffer.c getSkipCommentTextBuffer
@pce function getSkipCommentTextBuffer(
    tb::TextBuffer, where_::PceInt, to::PceInt, layouttoo::BoolObj
)::PceInt
    pos = valInt(where_)
    end_ = isDefault(to) ? tb.size : valInt(to)
    fwd = end_ >= pos

    pos = NormaliseIndex(tb, pos)
    end_ = NormaliseIndex(tb, end_)

    if fwd                                             # forward
        while true
            pos < 0 && return toInt(tb.size)

            if layouttoo != OFF
                while pos < end_ && tislayout(tb.syntax, fetchPCE(tb, pos))
                    pos += 1
                end
            end
            if tiscommentstart(tb.syntax, fetchPCE(tb, pos))
                while pos < end_
                    c = fetchPCE(tb, pos)
                    tiscommentend(tb.syntax, c) && break
                    pos += 1
                end
                continue
            end
            if tiscommentstart1(tb.syntax, fetchPCE(tb, pos)) &&
                tiscommentstart2(tb.syntax, fetchPCE(tb, pos + 1))
                pos += 4
                while pos < end_
                    c = fetchPCE(tb, pos - 1)
                    if tiscommentend2(tb.syntax, c)
                        c = fetchPCE(tb, pos - 2)
                        tiscommentend1(tb.syntax, c) && break
                    end
                    pos += 1
                end
                continue
            end
            break
        end
    else                                               # backwards
        while true
            @label again
            pos < end_ && break

            if layouttoo != OFF
                while pos >= end_
                    c = fetchPCE(tb, pos)
                    tislayout(tb.syntax, c) && !tiscommentend(tb.syntax, c) || break
                    pos -= 1
                end
            end
            c = fetchPCE(tb, pos)
            if tiscommentend(tb.syntax, c)
                possave = pos

                pos -= 1
                while pos >= end_
                    c = fetchPCE(tb, pos)
                    tiscommentstart(tb.syntax, c) && break
                    if tiscommentend(tb.syntax, c)
                        pos = possave
                        if tislayout(tb.syntax, fetchPCE(tb, pos))
                            pos -= 1
                            @goto again
                        else
                            @goto next
                        end
                    end
                    pos -= 1
                end
                if pos < end_
                    pos = possave
                    if tislayout(tb.syntax, fetchPCE(tb, pos))
                        pos -= 1
                        @goto again
                    else
                        @goto next
                    end
                end
                pos -= 1
                continue
            end
            @label next
            if tiscommentend2(tb.syntax, fetchPCE(tb, pos)) &&
                tiscommentend1(tb.syntax, fetchPCE(tb, pos - 1))
                pos -= 4
                while pos >= end_ && !(
                    tiscommentstart1(tb.syntax, fetchPCE(tb, pos + 1)) &&
                    tiscommentstart2(tb.syntax, fetchPCE(tb, pos + 2))
                )
                    pos -= 1
                end
                continue
            end
            break
        end
    end

    if (fwd && pos > end_) || (!fwd && pos < end_)
        pos = end_
    end

    return toInt(NormaliseIndex(tb, pos))
end

# PORT: textbuffer.c inCommentTextBuffer
@pce function inCommentTextBuffer(tb::TextBuffer, pos::PceInt, from::PceInt)::status
    idx = valInt(pos)
    here = isDefault(from) ? 0 : valInt(from)
    syntax = tb.syntax

    while here <= idx
        c = fetchPCE(tb, here)

        if tisquote(syntax, c)
            h = getMatchingQuoteTextBuffer(tb, toInt(here), NAME_forward)

            h === nothing && return SUCCEED
            here = valInt(h) + 1
            continue
        end
        if tiscommentstart(syntax, c) ||
            (tiscommentstart1(syntax, c) && tiscommentstart2(syntax, fetchPCE(tb, here + 1)))
            here = valInt(getSkipCommentTextBuffer(tb, toInt(here), DEFAULT, OFF))
            here >= idx && return SUCCEED
        end
        here += 1
    end

    return FAIL
end

# PORT: textbuffer.c kw_char
@pce function kw_char(kwd::Name, i::Int)::Int
    s = kwd.data

    return i < s.s_size ? Int(str_fetch(s, i)) : 0
end

# PORT: textbuffer.c match_keyword
@pce function match_keyword(tb::TextBuffer, here::Int, end_::Ref{Int})::Union{Nothing, Name}
    syntax = tb.syntax
    v = syntax.keywords

    if v !== nothing
        a = 0
        z = valInt(v.size) - 1
        i = 0
        mina = a
        maxz = z

        while a <= z
            chr = fetchPCE(tb, here + i)
            m = (a + z) ÷ 2
            kwd = Name((v.elements::Vector{PceAny})[m + 1])
            kc = kw_char(kwd, i)

            tiscsym(syntax, chr) || return nothing

            if kc == chr
                s = kwd.data

                if i == s.s_size - 1 &&
                    (here + i + 1 >= tb.size || !tiscsym(syntax, fetchPCE(tb, here + i + 1)))
                    end_[] = here + i + 1
                    return kwd
                else                                   # matched one letter; go to next
                    if a < z
                        a = m
                        while a > mina && kw_char((v.elements::Vector{PceAny})[a], i) == chr
                            a -= 1
                        end
                        z = m
                        while z < maxz &&
                              kw_char((v.elements::Vector{PceAny})[z + 2], i) == chr
                            z += 1
                        end
                        mina = a
                        maxz = z
                    end
                    i += 1
                end
            elseif a == z
                return nothing
            elseif chr > kc
                a = m + 1
            elseif chr < kc
                z = m - 1
            end
        end
    end

    return nothing
end

# PORT: textbuffer.c callSyntaxTextBuffer
@pce function callSyntaxTextBuffer(
    tb::TextBuffer, msg::Code, type::Name, start::PceInt, end_::PceInt, types::Chain
)::status
    if isDefault(types) || memberChain(types, type)
        return forwardReceiverCode(msg, tb, start, end_, type)
    end

    return SUCCEED
end

# PORT: textbuffer.c forAllSyntaxTextBuffer
@pce function forAllSyntaxTextBuffer(
    tb::TextBuffer, msg::Code, from::PceInt, to::PceInt, types::Chain
)::status
    here = isDefault(from) ? 0 : valInt(from)
    end_ = isDefault(to) ? tb.size : valInt(to)
    syntax = tb.syntax
    lc_start =
        notNil(syntax.line_comment) ? codeunits(strName(syntax.line_comment)) : nothing
    match_keywords =
        notNil(syntax.keywords) && (isDefault(types) || memberChain(types, NAME_keyword))

    here < 0 && (here = 0)                             # normalise the indices
    end_ > tb.size && (end_ = tb.size)

    while here < end_
        c = fetchPCE(tb, here)

        if tisquote(syntax, c)
            endc = getMatchingQuoteTextBuffer(tb, toInt(here), NAME_forward)
            endc === nothing && return SUCCEED
            callSyntaxTextBuffer(tb, msg, NAME_quoted, toInt(here), add(endc, ONE), types)
            here = valInt(endc) + 1
            continue
        end
        if tiscommentstart(syntax, c) ||
            (tiscommentstart1(syntax, c) && tiscommentstart2(syntax, fetchPCE(tb, here + 1)))
            e = valInt(getSkipCommentTextBuffer(tb, toInt(here), DEFAULT, OFF))
            callSyntaxTextBuffer(tb, msg, NAME_comment, toInt(here), toInt(e), types)
            here = e + 1
            continue
        end
        if lc_start !== nothing &&
            c == charat(lc_start, 0) &&
            match_syntax(tb, here + 1, @view lc_start[2:end])
            e = here
            while e < end_
                tisendsline(syntax, fetchPCE(tb, e)) && break
                e += 1
            end
            callSyntaxTextBuffer(tb, msg, NAME_comment, toInt(here), toInt(e), types)
            here = e + 1
            continue
        end
        if match_keywords &&
            tiscsym(syntax, c) &&
            (here == 0 || !tiscsym(syntax, fetchPCE(tb, here - 1)))
            r = Ref{Int}(0)
            kwd = match_keyword(tb, here, r)

            if kwd !== nothing
                callSyntaxTextBuffer(tb, msg, NAME_keyword, toInt(here), toInt(r[]), types)
                here = r[]
            end
        end
        here += 1
    end

    return SUCCEED
end

# PORT: textbuffer.c getLineNumberTextBuffer
@pce function getLineNumberTextBuffer(tb::TextBuffer, i::PceInt)::PceInt
    e = isDefault(i) ? tb.size : valInt(i)

    return toInt(count_lines_textbuffer(tb, 0, e) + 1)
end

# PORT: textbuffer.c getCountLinesTextBuffer
@pce function getCountLinesTextBuffer(tb::TextBuffer, from::PceInt, to::PceInt)::PceInt
    f = isDefault(from) ? 0 : valInt(from)
    t = isDefault(to) ? tb.size : valInt(to)

    return toInt(count_lines_textbuffer(tb, f, t))
end

# PORT: textbuffer.c find_textbuffer
@pce function find_textbuffer(
    tb::TextBuffer, here::Int, str::PceString, times::Int, az::Int, ec::Bool, wm::Bool
)::Int
    hit = false
    where_ = here

    if times < 0
        while here >= 0 && times < 0
            while here >= 0
                if match_textbuffer(tb, here, str, ec, wm)
                    hit = true
                    where_ = here
                    break
                end
                here -= 1
            end
            times += 1
        end
    elseif times > 0
        size = tb.size

        while here < size && times > 0
            while here < size
                if match_textbuffer(tb, here, str, ec, wm)
                    hit = true
                    where_ = here
                    break
                end
                here += 1
            end
            times -= 1
        end
    else
        return here
    end

    return hit ? (az == Int('a') ? where_ : where_ + str.s_size) : -1
end

# PORT: textbuffer.c match_textbuffer
@pce function match_textbuffer(
    tb::TextBuffer, here::Int, s::PceString, ec::Bool, wm::Bool
)::Bool
    l = s.s_size

    if wm && (
        tisalnum(tb.syntax, fetchPCE(tb, here - 1)) ||
        tisalnum(tb.syntax, fetchPCE(tb, here + l))
    )
        return false
    end

    if ec
        for i in 0:(l - 1)
            fetchPCE(tb, here) != Int(str_fetch(s, i)) && return false
            here += 1
        end
    else
        for i in 0:(l - 1)
            c1 = fetchPCE(tb, here)
            c2 = str_fetch(s, i)
            here += 1
            tolower(c1) != tolower(c2) && return false
        end
    end

    return true
end

# ── FILLING ──────────────────────────────────────────────────────────────────────────────────────────────

# Fill a line. The text starts at `from' (possibly holding blanks) the first non-blank character is at column sc and rm is the right
# margin. The return value is the start position of the next line in the textbuffer. Characters after to are always left untouched.

# PORT: textbuffer.c MAX_WORDS
const MAX_WORDS = 1000

# PORT: textbuffer.c distribute_spaces
@pce function distribute_spaces(
    tb::TextBuffer, spaces::Int, nbreaks::Int, breaks::Vector{Int}
)::Nothing
    s = nbreaks > 1 ? spaces ÷ (nbreaks - 1) : 1
    extra = Vector{Int}(undef, nbreaks)
    space = str_spc(tb.buffer)

    @DEBUG NAME_justify Cprintf("%d spaces (each %d)\n", spaces, s)

    for n in 0:(nbreaks - 2)                           # give them equal size
        extra[n + 1] = s
    end
    extra[nbreaks] = 0                                 # not in last (is the newline)
    # distribute from the center
    spaces -= s * (nbreaks - 1)
    m = nbreaks ÷ 2
    n = 0
    while spaces > 0
        i = m + (n % 2 == 0 ? n ÷ 2 : -(n ÷ 2))

        i >= nbreaks - 1 && (i = nbreaks - 2)
        i < 0 && (i = 0)
        extra[i + 1] += 1
        @DEBUG NAME_justify Cprintf("\tadding one at break %d\n", i)
        n += 1
        spaces -= 1
    end

    m = 0
    for n in 0:(nbreaks - 1)
        breaks[n + 1] += m
        if extra[n + 1] != 0
            insert_textbuffer(tb, breaks[n + 1], extra[n + 1], space)
            m += extra[n + 1]
        end
    end
end

# PORT: textbuffer.c fill_line_textbuffer
@pce function fill_line_textbuffer(
    tb::TextBuffer, here::Int, to::Int, sc::Int, rm::Int, justify::Bool
)::Int
    col = sc
    breaks = zeros(Int, MAX_WORDS)
    nbreaks = 0
    last_break_col = 0
    nl = str_nl(tb.buffer)
    space = str_spc(tb.buffer)

    @DEBUG NAME_fill Cprintf("fill_line(tb, %ld, %ld, %d, %d)\n", here, to, sc, rm)

    # delete leading white space
    i = here
    while i < to && tislayout(tb.syntax, fetchPCE(tb, i))
        i += 1
    end
    if i - here > 0
        delete_textbuffer(tb, here, i - here)
        to -= i - here
        @DEBUG NAME_fill Cprintf("deleted %ld leading blanks\n", i - here)
    end

    while true                                         # copy string of non-blanks
        while here < to && !tislayout(tb.syntax, fetchPCE(tb, here))
            col += 1
            here += 1
        end
        @DEBUG NAME_fill Cprintf(
            "Word to %ld; col = %d; here-1 = %c, here = %d, to=%ld\n",
            here, col, fetchPCE(tb, here - 1), fetchPCE(tb, here), to
        )
        if col > rm                                    # trapped margin
            if nbreaks > 0
                store_textbuffer(tb, breaks[nbreaks], UInt32('\n'))
                if justify && last_break_col < rm
                    distribute_spaces(tb, rm - last_break_col, nbreaks, breaks)
                end
                return breaks[nbreaks] + 1
            else
                if here == to                          # end of buffer: add a newline
                    insert_textbuffer(tb, here, 1, nl)
                else
                    store_textbuffer(tb, here, UInt32('\n'))
                end
                return here + 1
            end
        end

        here >= to && return here

        breaks[nbreaks + 1] = here
        nbreaks < MAX_WORDS - 1 && (nbreaks += 1)      # avoid crash
        last_break_col = col
        fetchPCE(tb, here) != Int(' ') && store_textbuffer(tb, here, UInt32(' '))
        here += 1
        col += 1
        if ends_sentence(tb, here - 2)                 # sentence: one more space
            @DEBUG NAME_fill Cprintf("End-sentence at %ld\n", here - 2)
            if fetchPCE(tb, here) != Int(' ')
                insert_textbuffer(tb, here, 1, space)
                to += 1
            end
            here += 1
            col += 1
        end
        i = here
        while i < to && tislayout(tb.syntax, fetchPCE(tb, i))
            i += 1
        end
        if i - here > 0
            delete_textbuffer(tb, here, i - here)
            to -= i - here
            @DEBUG NAME_fill Cprintf("deleted %ld blanks\n", i - here)
        end
        here >= to && return here
    end
end

# ── SORTING ──────────────────────────────────────────────────────────────────────────────────────────────

# PORT: textbuffer.c compare_lines
"C's strcmp() of two lines, as the bytes before their end."
compare_lines(s::AbstractVector{UInt8}, t::AbstractVector{UInt8})::Int = cmp(s, t)

# PORT: textbuffer.c sortTextBuffer
@pce function sortTextBuffer(tb::TextBuffer, from::PceInt, to::PceInt)::status
    isDefault(from) && (from = ZERO)
    isDefault(to) && (to = toInt(tb.size))

    from = getScanTextBuffer(tb, from, NAME_line, ZERO, NAME_start)
    to = getScanTextBuffer(tb, to, NAME_line, ZERO, NAME_start)
    f = valInt(from)
    t = valInt(to)
    ln = count_lines_textbuffer(tb, f, t + 1)          # <=t below

    if ln > 1                                          # TBD (16B)
        bufsize = t - f + 1

        buf = Vector{UInt8}(undef, bufsize)
        starts = Int[0]                                # C: `char **lines`, as positions in buf
        bp = 0
        for i in f:t
            chr = fetch_textbuffer(tb, i) % Int8
            buf[bp + 1] = chr % UInt8
            if tisendsline(tb.syntax, chr)
                buf[bp + 1] = EOS
                push!(starts, bp + 1)
            end
            bp += 1
        end
        lines = [
            (
                e=findnext(==(EOS % UInt8), buf, p + 1);
                @view buf[(p + 1):(e === nothing ? bufsize : e - 1)]
            )
            for p in @view starts[1:ln]
        ]
        sort!(lines; lt=(s, t) -> compare_lines(s, t) < 0)
        delete_textbuffer(tb, f, t - f)
        for n in 0:(ln - 1)
            nl = str_nl(tb.buffer)
            s = PceString()

            str_set_ascii(s, String(copy(lines[n + 1])))
            insert_textbuffer(tb, f, 1, s)
            f += s.s_size
            insert_textbuffer(tb, f, 1, nl)
            f += 1
        end
    end

    return changedTextBuffer(tb)
end

# ── LINE COUNTS ──────────────────────────────────────────────────────────────────────────────────────────

# Counting lines and finding lines. This is in some applications done quite often on long buffers and therefore we have written this
# at a rather low level.
#
# count_lines_textbuffer() finds the number of newlines in a region. start_of_line_n_textbuffer() finds the character index of the
# nth-1 line.

# PORT: textbuffer.c count_lines_textbuffer
@pce function count_lines_textbuffer(tb::TextBuffer, f::Int, t::Int)::Int
    lines = 0
    syntax = tb.syntax

    f = NormaliseIndex(tb, f)
    t = NormaliseIndex(tb, t)

    if f == 0 && t == tb.size && tb.lines >= 0
        return tb.lines                                # use the total count
    end

    end1 = minPCE(tb.gap_start, t)
    gap = tb.gap_end - tb.gap_start
    if istbA_textbuffer(tb)
        b = tb.buffer.s_textA

        while f < end1
            tisendsline(syntax, b[f + 1]) && (lines += 1)
            f += 1
        end
        while f < t
            tisendsline(syntax, b[gap + f + 1]) && (lines += 1)
            f += 1
        end
    else
        w = tb.buffer.s_textW

        while f < end1
            tisendsline(syntax, w[f + 1]) && (lines += 1)
            f += 1
        end
        while f < t
            tisendsline(syntax, w[gap + f + 1]) && (lines += 1)
            f += 1
        end
    end

    return lines
end

# PORT: textbuffer.c start_of_line_n_textbuffer
@pce function start_of_line_n_textbuffer(tb::TextBuffer, lineno::Int)::Int
    syntax = tb.syntax

    lineno -= 1
    lineno <= 0 && return 0

    gap = tb.gap_end - tb.gap_start
    i = 0
    if istbA_textbuffer(tb)
        b = tb.buffer.s_textA

        while i < tb.gap_start
            if tisendsline(syntax, b[i + 1])
                lineno -= 1
                lineno <= 0 && return i + 1
            end
            i += 1
        end
        while i < tb.size
            if tisendsline(syntax, b[gap + i + 1])
                lineno -= 1
                lineno <= 0 && return i + 1
            end
            i += 1
        end
    else
        w = tb.buffer.s_textW

        while i < tb.gap_start
            if tisendsline(syntax, w[i + 1])
                lineno -= 1
                lineno <= 0 && return i + 1
            end
            i += 1
        end
        while i < tb.size
            if tisendsline(syntax, w[gap + i + 1])
                lineno -= 1
                lineno <= 0 && return i + 1
            end
            i += 1
        end
    end

    return tb.size
end

"C's `b[i]` in update_lsp_pos_text_buffer(): positions of the storage, also of the gap; 0 outside of it."
@inline storedat(b::Vector, i::Int)::uchar_t =
    0 <= i < length(b) ? b[i + 1] % uchar_t : UInt32(0)
"C's `--` of an `unsigned int`."
@inline lsp_decr(i::Int)::Int = (i - 1) & 0xffffffff

# PORT: textbuffer.c update_lsp_pos_text_buffer
"""
Update LSP compatible position if `pos` is correct at `from` when it is moved to `to`. `to` can be before or after `from`.
"""
@pce function update_lsp_pos_text_buffer(
    tb::TextBuffer, from::Int, to::Int, pos::lsp_pos
)::Nothing
    syntax = tb.syntax
    gap = tb.gap_end - tb.gap_start
    isA = istbA_textbuffer(tb)
    b = tb.buffer.s_text

    if to > from
        off = 0                                        # C moves `b`
        i = from
        end_ = tb.gap_start

        for segment in 0:2
            while i < end_
                i == to && return nothing
                chr = storedat(b, off + i)
                if tisendsline(syntax, chr)
                    pos.line += 1
                    pos.pos = 0
                else
                    pos.pos += 1
                    !isA && chr > 0xffff && (pos.pos += 1)
                end
                i += 1
            end
            off = gap
            end_ = tb.size
        end
    elseif to < from
        off = gap
        i = from
        start = tb.gap_end
        pos_valid = true

        for segment in 0:2
            while i >= start
                i == to && pos_valid && return nothing
                if tisendsline(syntax, storedat(b, off + i))
                    if i <= to
                        pos.pos = 0
                        update_lsp_pos_text_buffer(tb, i, to, pos)
                        return nothing
                    end
                    pos.line = lsp_decr(pos.line)
                    pos_valid = false
                elseif pos_valid
                    pos.pos = lsp_decr(pos.pos)
                end
                i -= 1
            end
            off = 0
            start = 0
        end
    end
end

# PORT: textbuffer.c u16_range_length
@pce function u16_range_length(tb::TextBuffer, where_::Int, len::Int)::Int
    if istbA_textbuffer(tb)
        return len
    else
        # charW now holds one Unicode code point per slot on every platform. Each SMP code point takes two UTF-16 units, so the UTF-16
        # length is the code-point count plus the SMP count in the range.
        b = tb.buffer.s_textW
        ulen = len

        for i in where_:(where_ + len - 1)
            storedat(b, i) > 0xffff && (ulen += 1)
        end

        return ulen
    end
end

# ── PRIMITIVE OPERATIONS ─────────────────────────────────────────────────────────────────────────────────

# PORT: textbuffer.c fetch_textbuffer
@pce function fetch_textbuffer(tb::TextBuffer, where_::Int)::Int
    if where_ < 0 || where_ >= tb.size
        return EOB
    end
    idx = Index(tb, where_)
    s = tb.buffer
    return isstrA(s) ? Int(s.s_textA[idx + 1]) : Int(s.s_textW[idx + 1])
end

# PORT: textbuffer.c store_textbuffer
@pce function store_textbuffer(tb::TextBuffer, where_::Int, c::uchar_t)::status
    if where_ < 0 || where_ >= tb.size
        return FAIL
    end

    idx = Index(tb, where_)
    istbA_textbuffer(tb) && c > 0xff && promoteTextBuffer(tb)

    if istbA_textbuffer(tb)
        old = tb.buffer.s_textA[idx + 1] % uchar_t
    else
        old = tb.buffer.s_textW[idx + 1] % uchar_t
    end

    old == c && return SUCCEED

    tisendsline(tb.syntax, old) && (tb.lines -= 1)
    tisendsline(tb.syntax, c) && (tb.lines += 1)

    start_change(tb, where_)
    register_change_textbuffer(tb, where_, 1)
    if istbA_textbuffer(tb)
        tb.buffer.s_textA[idx + 1] = c % charA
    else
        tb.buffer.s_textW[idx + 1] = c % charW
    end
    end_change(tb, where_ + 1)
    CmodifiedTextBuffer(tb, ON)

    return SUCCEED
end

# PORT: textbuffer.c change_textbuffer
@pce function change_textbuffer(tb::TextBuffer, where_::Int, s::PceString)::status
    if s.s_size < 0 || where_ < 0 || where_ + s.s_size > tb.size
        return FAIL
    end

    istbA_textbuffer(tb) && str_iswide(s) && promoteTextBuffer(tb)

    register_change_textbuffer(tb, where_, s.s_size)
    if istbA_textbuffer(tb)
        b = tb.buffer.s_textA
        for n in 0:(s.s_size - 1)
            i = Index(tb, where_ + n)
            new_ = str_fetch(s, n)

            if b[i + 1] != new_
                tisendsline(tb.syntax, b[i + 1]) && (tb.lines -= 1)
                tisendsline(tb.syntax, new_) && (tb.lines += 1)
                b[i + 1] = new_ % charA
            end
        end
    else
        w = tb.buffer.s_textW
        for n in 0:(s.s_size - 1)
            i = Index(tb, where_ + n)
            new_ = str_fetch(s, n) % charW

            if w[i + 1] != new_
                tisendsline(tb.syntax, w[i + 1]) && (tb.lines -= 1)
                tisendsline(tb.syntax, new_) && (tb.lines += 1)
                w[i + 1] = new_
            end
        end
    end

    start_change(tb, where_)
    end_change(tb, where_ + s.s_size)
    CmodifiedTextBuffer(tb, ON)

    return SUCCEED
end

# PORT: textbuffer.c mirror_textbuffer
@pce function mirror_textbuffer(tb::TextBuffer, f::Int, t::Int)::Nothing
    if istbA_textbuffer(tb)
        b = tb.buffer.s_textA
        while f < t
            b[f + 1], b[t + 1] = b[t + 1], b[f + 1]
            f += 1
            t -= 1
        end
    else
        w = tb.buffer.s_textW
        while f < t
            w[f + 1], w[t + 1] = w[t + 1], w[f + 1]
            f += 1
            t -= 1
        end
    end
end

# PORT: textbuffer.c transpose_textbuffer
@pce function transpose_textbuffer(
    tb::TextBuffer, f1::Int, t1::Int, f2::Int, t2::Int
)::status
    f1, t1 = Before_i_textbuffer(f1, t1)
    f2, t2 = Before_i_textbuffer(f2, t2)

    f1 = NormaliseIndex(tb, f1)
    t1 = NormaliseIndex(tb, t1)
    f2 = NormaliseIndex(tb, f2)
    t2 = NormaliseIndex(tb, t2)

    if f1 > f2
        f1, f2 = f2, f1
        t1, t2 = t2, t1
    end

    t1 > f2 && return FAIL

    register_change_textbuffer(tb, f1, t2 - f1)

    room_text_buffer(tb, t2, 0)                        # move gap out of the way
    t1 -= 1
    t2 -= 1

    mirror_textbuffer(tb, f1, t2)
    mirror_textbuffer(tb, f1, f1 + t2 - f2)
    mirror_textbuffer(tb, t2 + f1 - t1, t2)
    mirror_textbuffer(tb, f1 + t2 - f2 + 1, t2 + f1 - t1 - 1)

    start_change(tb, f1)
    end_change(tb, t2 + 1)
    CmodifiedTextBuffer(tb, ON)

    return SUCCEED
end

# PORT: textbuffer.c downcase_textbuffer
@pce function downcase_textbuffer(tb::TextBuffer, from::Int, len::Int)::status
    while from < tb.size && len > 0
        c = fetchPCE(tb, from)

        iswupper(c) && store_textbuffer(tb, from, towlower(c) % uchar_t)
        len -= 1
        from += 1
    end
    return SUCCEED
end

# PORT: textbuffer.c upcase_textbuffer
@pce function upcase_textbuffer(tb::TextBuffer, from::Int, len::Int)::status
    while from < tb.size && len > 0
        c = fetchPCE(tb, from)

        iswlower(c) && store_textbuffer(tb, from, towupper(c) % uchar_t)
        len -= 1
        from += 1
    end
    return SUCCEED
end

# PORT: textbuffer.c capitalise_textbuffer
@pce function capitalise_textbuffer(tb::TextBuffer, from::Int, len::Int)::status
    b = UInt32(' ')

    while from < tb.size && len > 0
        c = fetchPCE(tb, from)

        c2 = (!iswalnum(b) ? towupper(c) : towlower(c)) % uchar_t
        c2 != c % uchar_t && store_textbuffer(tb, from, c2)
        b = c % uchar_t
        len -= 1
        from += 1
    end

    return SUCCEED
end

# PORT: textbuffer.c streamError
@pce function streamError(fd::IOSTREAM)::PceAny
    message = fd.message
    message !== nothing && return cToPceStringA(NIL, message, ncodeunits(message), false)

    return getOsErrorPce(GD.PCE)
end

# PORT: textbuffer.c save_textbuffer
@pce function save_textbuffer(tb::TextBuffer, from::Int, len::Int, file::SourceSink)::status
    room_text_buffer(tb, tb.size, 0)                   # move the gap to the end

    fd = Sopen_object(file, "wr")
    if fd === nothing
        return errorPce(file, NAME_openFile, NAME_write, getOsErrorPce(GD.PCE))
    end

    from = NormaliseIndex(tb, from)
    from + len > tb.size && (len = tb.size - from)

    if istbA_textbuffer(tb)
        f = tb.buffer.s_textA

        for i in from:(from + len - 1)
            Sputcode(Int(f[i + 1]), fd) < 0 && @goto error
        end
    else
        w = tb.buffer.s_textW

        for i in from:(from + len - 1)
            Sputcode(Int(w[i + 1]), fd) < 0 && @goto error
        end
    end

    if Sclose(fd) < 0
        return errorPce(file, NAME_ioError, getOsErrorPce(GD.PCE))
    end

    return SUCCEED

    @label error
    msg = streamError(fd)
    Sclose(fd)
    return errorPce(file, NAME_ioError, msg)
end

# PORT: textbuffer.c str_sub_text_buffer
@pce function str_sub_text_buffer(
    tb::TextBuffer, s::PceString, start::Int, len::Int
)::status
    if start < 0
        start = 0
    elseif start > tb.size
        start = tb.size - 1
    end

    if len < 0
        len = 0
    elseif start + len > tb.size
        len = tb.size - start
    end

    if start < tb.gap_start && start + len > tb.gap_start
        room_text_buffer(tb, start + len, 1)
    end

    str_cphdr(s, tb.buffer)
    s.s_size = len
    if start < tb.gap_start
        idx = start
    else
        idx = tb.gap_end + (start - tb.gap_start)
    end

    s.offset = idx
    if isstrA(s)
        s.s_textA = tb.buffer.s_textA
    else
        s.s_textW = tb.buffer.s_textW
    end

    return SUCCEED
end

# The promoteTextBuffer() function transforms an 8-bit textbuffer into a wide character one. Otherwise nothing is changed.

# PORT: textbuffer.c promoteTextBuffer
@pce function promoteTextBuffer(tb::TextBuffer)::status
    if istbA_textbuffer(tb)
        w = Vector{charW}(undef, tb.allocated)
        copyto!(w, 1, tb.buffer.s_textA, 1, tb.allocated)

        tb.buffer.s_textW = w
        tb.buffer.s_iswide = true
    end

    return SUCCEED
end

# PORT: textbuffer.c fits_iso_latin_1
"C's result, for the characters `s`: it succeeds if one of them is above 0xff."
@pce function fits_iso_latin_1(s::AbstractVector{charW}, len::Int)::status
    for i in 1:len
        s[i] > 0xff && return SUCCEED
    end

    return FAIL
end

# PORT: textbuffer.c demoteTextBuffer
@pce function demoteTextBuffer(tb::TextBuffer)::status
    if !istbA_textbuffer(tb)
        w = tb.buffer.s_textW
        if fits_iso_latin_1(w, tb.gap_start) &&
            fits_iso_latin_1((@view w[(tb.gap_end + 1):end]), tb.allocated - tb.gap_end)
            s = Vector{charA}(undef, tb.allocated)
            for i in 1:(tb.allocated)
                s[i] = w[i] % charA
            end

            tb.buffer.s_textA = s
            tb.buffer.s_iswide = false
        else
            return FAIL
        end
    end

    return SUCCEED
end

# insert_file_textbuffer()
#
# Insert the contents of file `file' into the text buffer at position `where' `times' times. Returns SUCCEED if everything was ok,
# FAIL otherwise.
#
# The most common case for this function is to read an entire file simply once into the buffer. The simplest approach is to read the
# file into a string and use the string insertion function below, but the price is a potential duplication of memory usage.

# PORT: textbuffer.c insert_file_textbuffer
@pce function insert_file_textbuffer(
    tb::TextBuffer, where_::Int, times::Int, file::SourceSink
)::Bool
    times <= 0 && return SUCCEED

    fd = Sopen_object(file, "rr")
    fd === nothing && return FAIL

    size = Int(Ssize(fd))                              # size in bytes
    room_text_buffer(tb, where_, size)                 # always enough
    where_ = tb.gap_start                              # normalised
    start_change(tb, tb.gap_start)

    if istbA_textbuffer(tb)
        while true
            c = Sgetcode(fd)

            c == EOF && @goto done

            if c > 0xff
                promoteTextBuffer(tb)
                tb.buffer.s_textW[tb.gap_start + 1] = c % charW
                tb.gap_start += 1
                tb.size += 1
                break
            end

            tb.buffer.s_textA[tb.gap_start + 1] = c % charA
            tb.gap_start += 1
            tb.size += 1
        end
    end

    # promoted or already the case
    if !istbA_textbuffer(tb) && Sfeof(fd) == 0
        while true
            c = Sgetcode(fd)

            c == EOF && @goto done

            tb.buffer.s_textW[tb.gap_start + 1] = c % charW
            tb.gap_start += 1
            tb.size += 1
        end
    end

    @label done

    if Sferror(fd) != 0
        tb.gap_start = where_                          # forget about it
        Sclose(fd)
        return errorPce(file, NAME_ioError, getOsErrorPce(GD.PCE))
    end

    if instanceOfObject(file, GD.ClassFile)
        f = FileObj(instance(file))

        if fd.newline == SIO_NL_POSIX || fd.newline == SIO_NL_DETECT
            @assign f newline_mode NAME_posix
        elseif fd.newline == SIO_NL_DOS
            @assign f newline_mode NAME_dos
        end
    end
    Sclose(fd)

    size = tb.gap_start - where_
    grow = times * size
    register_insert_textbuffer(tb, where_, grow)

    times -= 1
    room_text_buffer(tb, tb.gap_start, times * size)   # enough for the copies
    while times > 0
        Address(tb, tb.gap_start, where_, size)
        tb.gap_start += size
        tb.size += size
        times -= 1
    end

    end_change(tb, tb.gap_start)

    for here in where_:(where_ + grow - 1)             # update <-lines
        tisendsline(tb.syntax, fetchPCE(tb, here)) && (tb.lines += 1)
    end

    shift_fragments(tb, where_, grow)

    CmodifiedTextBuffer(tb, ON)

    return SUCCEED
end

# Insert a string into a textbuffer. If the textbuffer is ISO Latin-1 and the string is wide, the textbuffer is promoted.

# PORT: textbuffer.c insert_textbuffer_shift
@pce function insert_textbuffer_shift(
    tb::TextBuffer, where_::Int, times::Int, s::PceString, shift::Bool
)::status
    if s.s_size == 0 || times == 0
        return SUCCEED
    end

    istbA_textbuffer(tb) && str_iswide(s) && promoteTextBuffer(tb)

    grow = times * s.s_size
    where_ = NormaliseIndex(tb, where_)
    room_text_buffer(tb, where_, grow)
    register_insert_textbuffer(tb, where_, grow)
    start_change(tb, tb.gap_start)

    while times > 0
        times -= 1
        n = s.s_size
        if tb.buffer.s_iswide == s.s_iswide
            if isstrA(s)
                copyto!(tb.buffer.s_textA, tb.gap_start + 1, s.s_textA, s.offset + 1, n)
            else
                copyto!(tb.buffer.s_textW, tb.gap_start + 1, s.s_textW, s.offset + 1, n)
            end
        elseif isstrA(s)                               # insert A in W
            d = tb.buffer.s_textW
            for i in 0:(n - 1)
                d[tb.gap_start + i + 1] = str_fetchA(s, i) % charW
            end
        else                                           # insert W in A
            a = tb.buffer.s_textA
            for i in 0:(n - 1)
                a[tb.gap_start + i + 1] = str_fetchW(s, i) % charA
            end
        end
        tb.gap_start += n
        tb.size += n
    end
    end_change(tb, tb.gap_start)

    for here in where_:(where_ + grow - 1)
        tisendsline(tb.syntax, fetchPCE(tb, here)) && (tb.lines += 1)
    end

    shift && shift_fragments(tb, where_, grow)

    CmodifiedTextBuffer(tb, ON)

    return SUCCEED
end

# PORT: textbuffer.c insert_textbuffer
@pce function insert_textbuffer(
    tb::TextBuffer, where_::Int, times::Int, s::PceString
)::status
    return insert_textbuffer_shift(tb, where_, times, s, true)
end

# PORT: textbuffer.c clear_textbuffer
# SYNC 11.0.4: 19a6065a9
@pce function clear_textbuffer(tb::TextBuffer)::status
    oldsize = tb.size

    register_delete_textbuffer(tb, 0, tb.size)

    if tb.buffer.s_text !== nothing
        tb.buffer.s_textA = nothing
    end

    start_change(tb, 0)
    end_change(tb, tb.size)

    tb.size = 0
    tb.lines = 0
    tb.allocated = ALLOC
    if istbA_textbuffer(tb)
        tb.buffer.s_textA = zeros(charA, ALLOC)
    else
        tb.buffer.s_textW = zeros(charW, ALLOC)
    end
    tb.gap_start = 0
    tb.gap_end = tb.allocated

    while notNil(tb.first_fragment)                    # destroy fragments
        freeObject(tb.first_fragment)
    end
    oldsize > 0 && shift_fragments(tb, 0, -oldsize)    # update the editors

    CmodifiedTextBuffer(tb, ON)

    return SUCCEED
end

# PORT: textbuffer.c delete_textbuffer
@pce function delete_textbuffer(tb::TextBuffer, where_::Int, length::Int)::status
    if length < 0                                      # delete backwards
        if where_ + length < 0                         # passed start: normalise
            length = -where_
        end
        where_ += length
        length = -length
    end

    if where_ > tb.size
        s = where_ - tb.size
        where_ -= s
        length -= s

        length <= 0 && return SUCCEED
    end

    if where_ + length > tb.size                       # normalise on end
        length = tb.size - where_
    end

    length <= 0 && return SUCCEED                      # out of bounds: ignore

    room_text_buffer(tb, where_, 0)                    # move the gap here
    register_delete_textbuffer(tb, where_, length)

    start_change(tb, where_)
    tb.gap_end += length
    tb.size -= length
    end_change(tb, tb.size)

    shift_fragments(tb, where_, -length)

    CmodifiedTextBuffer(tb, ON)

    return SUCCEED
end

# Shift the fragments after an insert/delete. Insert is easy as this occurs either before, inside or after the fragment. Delete is
# more complicated. The cases are:
#
# Text: +++++++++++++++++++++++++++++++++++++++++++++++++++++
# Frag:                    -------
#    1)           11111
#    2)                 2222
#    3)                      333
#    4)                 44444444444
#    5)                       5555555
#    6)                              6666666

# PORT: textbuffer.c shift_fragments
@pce function shift_fragments(tb::TextBuffer, from::Int, shift::Int)::status
    @DEBUG NAME_shift Cprintf("Start shift: from = %ld, shift = %ld\n", from, shift)

    f = tb.first_fragment
    if shift > 0                                       # insert
        while notNil(f)
            if from < f.start ||
                (from == f.start && f.attributes & FRAG_INCLUDES_START == 0)
                f.start += shift
            elseif from < f.start + f.length ||
                (from == f.start + f.length && f.attributes & FRAG_INCLUDES_END != 0)
                f.length += shift
            end
            f = f.next
        end
    else                                               # delete
        to = from - shift

        while notNil(f)
            oldlen = f.length
            next = f.next

            @DEBUG NAME_shift Cprintf(
                "%s: start = %ld, length = %ld --> ", pp(f), f.start, f.length
            )

            if to < f.start                            # 1
                f.start += shift
            else
                if from > f.start                      # 3,5,6
                    if from < f.start + f.length       # 3,5
                        if to < f.start + f.length     # 3
                            f.length += shift
                        else                           # 5
                            f.length += (to - (f.start + f.length)) + shift
                        end
                    end
                    # 6
                else                                   # 2,4
                    if to < f.start + f.length         # 2
                        reduce = to - f.start

                        f.length -= reduce
                        f.start -= -shift - reduce
                    else                               # 4
                        f.length = 0
                        f.start = from
                    end
                end
            end

            @DEBUG NAME_shift Cprintf("start = %ld, length = %ld\n", f.start, f.length)
            if f.length == 0 && oldlen != 0
                @DEBUG NAME_shift Cprintf("Invoking %s->emptied\n", pp(f))
                sendPCE(f, NAME_emptied)
            end
            f = next
        end
    end

    @for_cell cell tb.editors begin
        sendPCE(cell.value, NAME_InsertEditor, toInt(from), toInt(shift))
    end

    return SUCCEED
end

# PORT: textbuffer.c start_change
@pce function start_change(tb::TextBuffer, where_::Int)::Nothing
    if tb.changed_start > where_
        tb.changed_start = where_
    end
    if where_ < tb.lsp_sol             # SYNC: 11.1.0 xpce 691b348c4.  <-lsp_offset cache is invalid
        tb.lsp_line = 0
        tb.lsp_sol = 0
    end
end

# PORT: textbuffer.c end_change
@pce function end_change(tb::TextBuffer, where_::Int)::Nothing
    if tb.changed_end < where_
        tb.changed_end = where_
    end
end

# Ensures the gap starts at `where' and is at least `grow' bytes long.
#
# ** Tue Apr  4 17:23:28 1989  jan@swivax.UUCP (Jan Wielemaker)

# PORT: textbuffer.c room_text_buffer
@pce function room_text_buffer(tb::TextBuffer, where_::Int, grow::Int)::Nothing
    if grow + tb.size > tb.allocated
        s = ROUND(tb.size + grow, ALLOC)
        ag = tb.allocated - tb.gap_end

        shift = s - tb.allocated
        if istbA_textbuffer(tb)
            resize!(tb.buffer.s_textA, s)
        else
            resize!(tb.buffer.s_textW, s)
        end
        tb.allocated = s
        Address(tb, tb.gap_end + shift, tb.gap_end, ag)
        tb.gap_end += shift
    end

    shift = where_ - tb.gap_start
    if shift < 0                                       # move gap towards start
        Address(tb, tb.gap_end + shift, where_, -shift)
    elseif shift > 0                                   # move gap towards end
        Address(tb, tb.gap_start, tb.gap_end, shift)
    end
    tb.gap_start += shift                              # move the gap pointers
    tb.gap_end += shift
end

# ── ASFILE INTERFACE ─────────────────────────────────────────────────────────────────────────────────────

# PORT: textbuffer.c writeAsFileTextBuffer
@pce function writeAsFileTextBuffer(tb::TextBuffer, where_::PceInt, txt::CharArray)::status
    isDefault(where_) && (where_ = toInt(tb.size))

    return insertTextBuffer(tb, where_, txt, ONE)
end

# PORT: textbuffer.c truncateAsFileTextBuffer
@pce function truncateAsFileTextBuffer(tb::TextBuffer)::status
    return clearTextBuffer(tb)
end

# PORT: textbuffer.c getSizeAsFileTextBuffer
@pce function getSizeAsFileTextBuffer(tb::TextBuffer)::PceInt
    return toInt(tb.size)
end

# PORT: textbuffer.c getReadAsFileTextBuffer
@pce function getReadAsFileTextBuffer(
    tb::TextBuffer, from::PceInt, size::PceInt
)::Union{Nothing, StringObj}
    return getContentsTextBuffer(tb, from, size)
end

# ── LSP CHANGE TRACKING ──────────────────────────────────────────────────────────────────────────────────

# PORT: textbuffer.c lspChangesTextBuffer
@pce function lspChangesTextBuffer(tb::TextBuffer, enable::BoolObj)::status
    if enable == ON
        @assign tb lsp_changes DEFAULT
    else
        @assign tb lsp_changes NIL
    end

    return SUCCEED
end

# PORT: textbuffer.c getLspChangesTextBuffer
@pce function getLspChangesTextBuffer(tb::TextBuffer, clear::BoolObj)::Union{Nothing, Chain}
    if instanceOfObject(tb.lsp_changes, GD.ClassChain)
        ch = tb.lsp_changes

        if clear != OFF
            addCodeReference(ch)
            @assign tb lsp_changes DEFAULT
            setAnswerObj(ch)
            delCodeReference(ch)
        end

        return ch
    end

    if isNil(tb.lsp_changes)
        return tb.lsp_changes
    end

    return nothing
end

# PORT: textbuffer.c getLspColumnTextBuffer
@pce function getLspColumnTextBuffer(tb::TextBuffer, where_::PceInt)::PceInt
    here = tb_normalise_index(tb, valInt(where_) % UInt)
    sol = scan_textbuffer(tb, here, NAME_line, 0, Int('a'))
    pos = lsp_pos(0, 0)
    update_lsp_pos_text_buffer(tb, sol, here, pos)
    return toInt(pos.pos)
end

# PORT: textbuffer.c getLspOffsetTextBuffer
# SYNC: 11.1.0 xpce 691b348c4
"""
<-lsp_offset remembers the line it found and the start of that line (lsp_line, lsp_sol), so a series of lookups that moves towards the end of
the buffer, such as for semantic tokens or diagnostics, scans each line once. 0,0 is always a valid pair. A change before lsp_sol resets it
(start_change()). A result at the end of the buffer is not remembered, as the scan stops there if `line` is beyond the last line.
"""
@pce function getLspOffsetTextBuffer(
    tb::TextBuffer, line::PceInt, character::PceInt
)::PceInt
    pos = isDefault(character) ? 0 : valInt(character)
    ln = maxPCE(0, valInt(line))
    from = from_line = 0

    if ln >= tb.lsp_line
        from = tb.lsp_sol
        from_line = tb.lsp_line
    end
    off = scan_textbuffer(tb, from, NAME_line, ln - from_line, Int('a'))
    if off < tb.size
        tb.lsp_line = ln
        tb.lsp_sol = off
    end

    i = 0
    while i < pos
        # LSP advances `pos` in UTF-16 units; each SMP code point in the buffer corresponds to two UTF-16 units, so consume the second
        # UTF-16 unit by skipping ahead in i.
        fetchPCE(tb, off) > 0xffff && (i += 1)
        i += 1
        off += 1
    end
    return toInt(off)
end

# ── CLASS DECLARATION ────────────────────────────────────────────────────────────────────────────────────

# Type declarations

# PORT: textbuffer.c T_writeAsFile as T_writeAsFile_textbuffer
const T_writeAsFile_textbuffer = ["at=[int]", "text=char_array"]
# PORT: textbuffer.c T_character as T_character_textbuffer
const T_character_textbuffer = ["at=int", "character=char"]
# PORT: textbuffer.c T_delete as T_delete_textbuffer
const T_delete_textbuffer = ["at=int", "characters=[int]"]
# PORT: textbuffer.c T_insertFile as T_insertFile_textbuffer
const T_insertFile_textbuffer = ["at=int", "data=source_sink", "times=[int]"]
# PORT: textbuffer.c T_insert as T_insert_textbuffer
const T_insert_textbuffer = ["at=int", "text=char_array", "times=[int]"]
# PORT: textbuffer.c T_format as T_format_textbuffer
const T_format_textbuffer = ["format=char_array", "argument=any ..."]
# PORT: textbuffer.c T_transpose as T_transpose_textbuffer
const T_transpose_textbuffer = ["from1=int", "to1=int", "from2=int", "to2=int"]
# PORT: textbuffer.c T_contents as T_contents_textbuffer
const T_contents_textbuffer = ["from=[int]", "size=[int]"]
# PORT: textbuffer.c T_fromADintD_toADintD as T_fromADintD_toADintD_textbuffer
const T_fromADintD_toADintD_textbuffer = ["from=[int]", "to=[int]"]
# PORT: textbuffer.c T_matchingBracket as T_matchingBracket_textbuffer
const T_matchingBracket_textbuffer = ["from=int", "bracket=[char]"]
# PORT: textbuffer.c T_matchingQuote as T_matchingQuote_textbuffer
const T_matchingQuote_textbuffer = ["from=int", "direction={forward,backward}"]
# PORT: textbuffer.c T_find as T_find_textbuffer
const T_find_textbuffer = [
    "from=int", "for=string", "times=[int]", "return=[{start,end}]", "exact_case=[bool]",
    "word=[bool]"
]
# PORT: textbuffer.c T_fromAint_sizeAint as T_fromAint_sizeAint_textbuffer
const T_fromAint_sizeAint_textbuffer = ["from=int", "size=int"]
# PORT: textbuffer.c T_skipComment as T_skipComment_textbuffer
const T_skipComment_textbuffer = ["from=int", "to=[int]", "skip_layout=[bool]"]
# PORT: textbuffer.c T_skipLayout as T_skipLayout_textbuffer
const T_skipLayout_textbuffer = [
    "from=int", "direction=[{forward,backward}]", "skip_newline=[bool]"
]
# PORT: textbuffer.c T_scan as T_scan_textbuffer
const T_scan_textbuffer = [
    "from=int", "unit={character,word,line,sentence,paragraph,term}", "times=[int]",
    "return=[{start,end}]"
]
# PORT: textbuffer.c T_save as T_save_textbuffer
const T_save_textbuffer = ["in=file", "from=[int]", "size=[int]"]
# PORT: textbuffer.c T_forAllSyntax as T_forAllSyntax_textbuffer
const T_forAllSyntax_textbuffer = [
    "message=code", "from=[int]", "to=[int]", "types=[chain]"
]
# PORT: textbuffer.c T_indexAint_startADintD as T_indexAint_startADintD_textbuffer
const T_indexAint_startADintD_textbuffer = ["index=int", "start=[int]"]
# PORT: textbuffer.c T_append as T_append_textbuffer
const T_append_textbuffer = ["text=char_array", "times=[int]"]
# PORT: textbuffer.c T_lsp_offset as T_lsp_offset_textbuffer
const T_lsp_offset_textbuffer = ["line=0..", "character=[0..]"]

# Instance Variables

# PORT: textbuffer.c var_textBuffer
const var_textBuffer = vardecl[
    IV(NAME_firstFragment, "fragment*", IV_GET,
        NAME_fragment, "First fragment (lowest start index)"),
    IV(NAME_lastFragment, "fragment*", IV_GET,
        NAME_fragment, "Last fragment (highest start index)"),
    IV(NAME_editors, "chain", IV_GET,
        NAME_organisation, "Editors displaying this buffer"),
    SV(NAME_modified, "bool", IV_GET | IV_STORE, modifiedTextBuffer,
        NAME_modified, "Has buffer been modified"),
    SV(NAME_undoBufferSize, "bytes=int", IV_GET | IV_STORE,
        @later(undoBufferSizeTextBuffer),
        NAME_modified, "Size of the undo-buffer in characters"),
    IV(NAME_syntax, "syntax_table", IV_BOTH,
        NAME_language, "Description of the used syntax"),
    IV(NAME_indentTabs, "bool", IV_BOTH,
        NAME_indentation, "Re-indent using tabs (true) or spaces (false)"),
    IV(NAME_generation, "0..", IV_GET,
        NAME_modified, "Indicate change-generation"),
    IV(NAME_lspChanges, "[chain]*", IV_NONE,
        NAME_modified, "Collect LSP change events"),
    IV(NAME_changedStart, "alien:int", IV_NONE,
        NAME_repaint, "Start of changes since last repaint"),
    IV(NAME_changedEnd, "alien:int", IV_NONE,
        NAME_repaint, "End of changes since last repaint"),
    IV(NAME_gapStart, "alien:int", IV_NONE,
        NAME_storage, "Start of gap in buffer"),
    IV(NAME_gapEnd, "alien:int", IV_NONE,
        NAME_storage, "End of gap in buffer"),
    IV(NAME_size, "alien:int", IV_NONE,
        NAME_cardinality, "Number of valid characters in buffer"),
    IV(NAME_lines, "alien:int", IV_NONE,
        NAME_cardinality, "Number of newlines in the buffer"),
    IV(NAME_allocated, "alien:int", IV_NONE,
        NAME_storage, "Total size of buffer"),
    IV(NAME_undoBuffer, "alien:UndoBuffer", IV_NONE,
        NAME_storage, "Record undo information here"),
    IV(NAME_stringHeader, "alien:str_h", IV_NONE,
        NAME_storage, "Encoding description"),
    IV(NAME_buffer, "alien:char *", IV_NONE,
        NAME_storage, "Actual storage bin"),
    # SYNC: 11.1.0 xpce 691b348c4
    IV(NAME_lspLine, "alien:int", IV_NONE,
        NAME_lsp, "Line of the last <-lsp_offset lookup"),
    IV(NAME_lspSol, "alien:int", IV_NONE,
        NAME_lsp, "Start of <-lsp_line")
]

# Send Methods

# PORT: textbuffer.c send_textBuffer
const send_textBuffer = senddecl[
    SM(NAME_initialise, 1, "contents=[char_array]", initialiseTextBuffer,
        DEFAULT, "Create from initial contents"),
    SM(NAME_unlink, 0, nothing, unlinkTextBuffer,
        DEFAULT, "Destroy the text"),
    SM(NAME_capitalise, 2, T_fromAint_sizeAint_textbuffer, capitaliseTextBuffer,
        NAME_case, "Capitalise (start, length)"),
    SM(NAME_downcase, 2, T_fromAint_sizeAint_textbuffer, downcaseTextBuffer,
        NAME_case, "Bring (start, length) to lowercase"),
    SM(NAME_upcase, 2, T_fromAint_sizeAint_textbuffer, upcaseTextBuffer,
        NAME_case, "Bring (start, length) to uppercase"),
    SM(NAME_append, 2, T_append_textbuffer, appendTextBuffer,
        NAME_edit, "Append string (n-times)"),
    SM(NAME_character, 2, T_character_textbuffer, characterTextBuffer,
        NAME_edit, "Change character at index to ASCII value"),
    SM(NAME_clear, 0, nothing, clearTextBuffer,
        NAME_edit, "Delete all contents (and fragments)"),
    SM(NAME_contents, 1, "char_array", contentsTextBuffer,
        NAME_edit, "Set the contents (deletes fragments)"),
    SM(NAME_delete, 2, T_delete_textbuffer, deleteTextBuffer,
        NAME_edit, "Delete characters from index"),
    SM(NAME_insert, 3, T_insert_textbuffer, insertTextBuffer,
        NAME_edit, "Insert string at index (n-times)"),
    SM(NAME_transpose, 4, T_transpose_textbuffer, transposeTextBuffer,
        NAME_edit, "Transpose [from1, to1) with [from2, to2)"),
    SM(NAME_insertFile, 3, T_insertFile_textbuffer, insertFileTextBuffer,
        NAME_file, "Insert file at index (n-times)"),
    SM(NAME_save, 3, T_save_textbuffer, saveTextBuffer,
        NAME_file, "Save (from, length) to file"),
    SM(NAME_format, 2, T_format_textbuffer, formatTextBuffer,
        NAME_format, "Append formatted text"),
    SM(NAME_forAllFragments, 1, "code", forAllFragmentsTextBuffer,
        NAME_iterate, "Iterate code over all fragments"),
    SM(NAME_inComment, 2, T_indexAint_startADintD_textbuffer, inCommentTextBuffer,
        NAME_language, "Test if first index is in comment"),
    SM(NAME_forAllSyntax, 4, T_forAllSyntax_textbuffer, forAllSyntaxTextBuffer,
        NAME_iterate, "Iterate code over extends with recognised syntax"),
    SM(NAME_inString, 2, T_indexAint_startADintD_textbuffer, inStringTextBuffer,
        NAME_language, "Test if first index is in string constant"),
    SM(NAME_checkPointUndo, 0, nothing, @later(checkpointUndoTextBuffer),
        NAME_modified, "Set `no-change' checkpoint in undo buffer"),
    SM(NAME_markUndo, 0, nothing, @later(markUndoTextBuffer),
        NAME_modified, "Mark undo point"),
    SM(NAME_resetUndo, 0, nothing, @later(resetUndoTextBuffer),
        NAME_modified, "Clear the undo-buffer"),
    SM(NAME_undo, 0, nothing, @later(undoTextBuffer),
        NAME_modified, "Undo operations backto last mark"),
    SM(NAME_attach, 1, "editor", attachTextBuffer,
        NAME_organisation, "Attach the given editor"),
    SM(NAME_detach, 1, "editor", detachTextBuffer,
        NAME_organisation, "Detach the given editor"),
    SM(NAME_report, 3, T_report, reportTextBuffer,
        NAME_report, "Report message (send to <-editors)"),
    SM(NAME_sort, 2, T_fromADintD_toADintD_textbuffer, sortTextBuffer,
        NAME_sort, "Sort [from, to) alphabetically by line"),
    SM(NAME_truncateAsFile, 0, nothing, truncateAsFileTextBuffer,
        NAME_stream, "Implements handling a buffer as a file"),
    SM(NAME_writeAsFile, 2, T_writeAsFile_textbuffer, writeAsFileTextBuffer,
        NAME_stream, "Implements handling a buffer as a file"),
    SM(NAME_iso_latin_1, 0, nothing, demoteTextBuffer,
        NAME_encoding, "Try to represent text as ISO Latin-1"),
    SM(NAME_lspChanges, 1, "bool", lspChangesTextBuffer,
        NAME_modified, "Do/don't collect LSP changes")
]

# Get Methods

# PORT: textbuffer.c get_textBuffer
const get_textBuffer = getdecl[
    GM(NAME_convert, 1, "text_buffer", "editor", getConvertTextBuffer,
        DEFAULT, "Return `editor <-text_buffer'"),
    GM(NAME_length, 0, "int", nothing, getSizeTextBuffer,
        NAME_cardinality, "Equivalent to <-size (# characters)"),
    GM(NAME_size, 0, "int", nothing, getSizeTextBuffer,
        NAME_cardinality, "Number of characters in buffer"),
    GM(NAME_findAllFragments, 1, "matching=chain", "test=[code]",
        getFindAllFragmentsTextBuffer,
        NAME_fragment, "New chain holding fragments accepted by code"),
    GM(NAME_findFragment, 1, "fragment", "test=code", getFindFragmentTextBuffer,
        NAME_fragment, "First fragment that accepts code"),
    GM(NAME_matchingBracket, 2, "index=int", T_matchingBracket_textbuffer,
        getMatchingBracketTextBuffer,
        NAME_language, "Find bracket matching bracket at index"),
    GM(NAME_matchingQuote, 2, "index=int", T_matchingQuote_textbuffer,
        getMatchingQuoteTextBuffer,
        NAME_language, "Find matching string-quote"),
    GM(NAME_skipComment, 3, "index=int", T_skipComment_textbuffer, getSkipCommentTextBuffer,
        NAME_language, "Skip comments and optionally white space"),
    GM(NAME_skipLayout, 3, "index=int", T_skipLayout_textbuffer, getSkipBlanksTextBuffer,
        NAME_language, "Skip white-space in either direction"),
    GM(NAME_lineNumber, 1, "line=int", "index=[int]", getLineNumberTextBuffer,
        NAME_line, "Get line number (1-based) for character index"),
    GM(NAME_scan, 4, "index=int", T_scan_textbuffer, getScanTextBuffer,
        NAME_parse, "Scan textual units"),
    GM(NAME_character, 1, "char", "at=int", getCharacterTextBuffer,
        NAME_read, "Unicode value of character at index"),
    GM(NAME_contents, 2, "string", T_contents_textbuffer, getContentsTextBuffer,
        NAME_read, "New string holding text (from, length)"),
    GM(NAME_sub, 2, "string", T_fromADintD_toADintD_textbuffer, getSubTextBuffer,
        NAME_read, "New string holding text [from, to)"),
    GM(NAME_find, 6, "index=int", T_find_textbuffer, getFindTextBuffer,
        NAME_search, "Search for a string"),
    GM(NAME_readAsFile, 2, "string", T_fromAint_sizeAint_textbuffer,
        getReadAsFileTextBuffer,
        NAME_stream, "Implement reading as a file"),
    GM(NAME_sizeAsFile, 0, "characters=int", nothing, getSizeAsFileTextBuffer,
        NAME_stream, "Implement seek when using as a file"),
    GM(NAME_scanSyntax, 2, "tuple", T_fromADintD_toADintD_textbuffer,
        getScanSyntaxTextBuffer,
        NAME_language, "Find syntactical state of position"),
    GM(NAME_countLines, 2, "int", T_fromADintD_toADintD_textbuffer, getCountLinesTextBuffer,
        NAME_line, "Count lines in character range"),
    GM(NAME_lspChanges, 1, "chain*", "[bool]", getLspChangesTextBuffer,
        NAME_lsp, "Get pending changes"),
    GM(NAME_lspColumn, 1, "0..", "int", getLspColumnTextBuffer,
        NAME_lsp, "Get UTF-16 column from index"),
    GM(NAME_lspOffset, 2, "0..", T_lsp_offset_textbuffer, getLspOffsetTextBuffer,
        NAME_lsp, "Translate LSP line+character to index")
]

# Resources

# PORT: textbuffer.c rc_textBuffer
const rc_textBuffer = classvardecl[
    RC(NAME_syntax, "[syntax_table]", "default",
        "Syntax definition"),
    RC(NAME_undoBufferSize, "int", "10000",
        "Memory allocated to store undo"),
    RC(NAME_indentTabs, "bool", "@on", nothing)
]

# Class Declaration

# PORT: textbuffer.c textBuffer_termnames
const textBuffer_termnames = [NAME_string]

# PORT: textbuffer.c textBuffer_decls
const textBuffer_decls = ClassDecl(
    var_textBuffer, send_textBuffer, get_textBuffer, rc_textBuffer, 0, textBuffer_termnames
)

# PORT: textbuffer.c makeClassTextBuffer
@pce function makeClassTextBuffer(class::Class)::status
    declareClass(class, textBuffer_decls)

    setLoadStoreFunctionClass(class, SendFunc(loadTextBuffer), SendFunc(storeTextBuffer))
    saveStyleVariableClass(class, NAME_editors, NAME_nil)
    setCloneFunctionClass(class, SendFunc(cloneTextBuffer))
    cloneStyleVariableClass(class, NAME_editors, NAME_referenceChain)

    return SUCCEED
end
