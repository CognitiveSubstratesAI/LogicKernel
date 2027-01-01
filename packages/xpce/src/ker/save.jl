# UPSTREAM: swipl-devel packages/xpce/src/ker/save.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

"The variables of save.c."
mutable struct save_state
    objects_saved::Int
    classes_saved::Int
    save_nesting::Int              # depth of saved object
    saveTable::Union{Nothing, HashTable}
    saveClassTable::Union{Nothing, HashTable}
    saveNilRefTable::Union{Nothing, HashTable}
    candidateSaveRelations::Union{Nothing, Chain}
    savedClassTable::Union{Nothing, HashTable} # table with saved classes
    restoreTable::Union{Nothing, HashTable}    # restored objects table
    restoreMessages::Union{Nothing, Chain}     # messages for restoration
end
const S_save = save_state(
    0, 0, 0, nothing, nothing, nothing, nothing, nothing, nothing, nothing
)

# Binary saved state of PCE object (collection). File format:
#
# <file>	::= <magic>
#		    <version>
#		    <object>
#		    {'s' <object>}		(= support objects)
#		    {'n' <from> <slot> <to>}	(= nil-references)
#		    {'r' <from> <slot> {'R' <to>} 'x'} (= reference-chains)
#		    'x'
#
# <magic>	::= <string>			(= SAVEMAGIC)
# <version>	::= <word>			(= SAVEVERSION)
#
# <object>	::= ['C' <class_def>]		(a Class slot definition)
#		    'O'
#		    <class_id>
#		    <object_name>
#		    {<extension>} 'x'
#		    {<slot>}			(times according to class def)
#		  | 'd'				(@default)
#		  | 'n'				(@nil)
#		  | 'a'				(@on)
#		  | 'u'				(@off)
#		  | 'r'				(@receiver)
#		  | 'b'				(@block)
#		  | '1' ... '9'			(@arg1 ... @arg9)
#		  | '0'				(@arg10)
#		  | 'N' <string>		(a name)
#		  | 'S' <string> <string>	(HACK: a lisp_symbol)
#		  | 'I' <integer>		(an integer)
#		  | 'F' <double>		(any other num)
#		  | 'R' <object_name>		(reference to saved object)
#		  | 'A' <string>		(reference to exernal object)
#		  | 'D' <object>		(Descriptive object)
#
# <extension>	::= 'a' <Object>		(Attribute sheet)
#		  | 'c' <Object>		(Constraint-list)
#		  | 's' <Object>		(SendMethod-list)
#		  | 'g' <Object>		(GetMethod-list)
#		  | 'r' <Object>		(Recogniser-list)
#		  | 'h' <Object>		(Hyper-list)
#
# <object_name>	::= 'N' <string>		(name as reference)
#		  | 'I' <word>			(integer as reference)
# <abtract>	::= <slot>
# <slot>	::= <object>
#
# <class_def>	::= <class_name> <class_id>
#		    <slots>			(number of pce typed slots)
#		    {<slot_name>}		(<slots> times)
# <class_name>	::= <string>
# <class_id>	::= <word>
# <slots>	::= <word>
# <slot_name>	::= <string>
# <slot_offset>	::= <byte>			(offset of slot above struct `object')
#
# <string>	::= <size>{<char>}		(<size> times <char>)
# <char>	::= <byte>
#
# <byte>	::= (8 bits)
# <word>	::= (32 bits)

# PORT: save.c setSavedObj
@pce function setSavedObj(obj::PceAny)::PceInt
    S_save.objects_saved += 1

    appendHashTable(S_save.saveTable, obj, toInt(S_save.objects_saved))

    return toInt(S_save.objects_saved)
end

# PORT: save.c setSavedClass
@pce function setSavedClass(class::Class)::PceInt
    S_save.classes_saved += 1

    appendHashTable(S_save.saveClassTable, class, toInt(S_save.classes_saved))

    return toInt(S_save.classes_saved)
end

# PORT: save.c isSavedObject
@pce function isSavedObject(obj::PceAny)::PceInt
    return getMemberHashTable(S_save.saveTable, obj)
end

# PORT: save.c isSavedClass
@inline isSavedClass(class)::PceAny = getMemberHashTable(S_save.saveClassTable, class)

# PORT: save.c candidateSaveRelation
@pce function candidateSaveRelation(r::PceAny)::status
    if isSavedObject(r) === nothing
        if S_save.candidateSaveRelations === nothing
            S_save.candidateSaveRelations = newObject(GD.ClassChain, r)
        else
            appendChain(S_save.candidateSaveRelations, r)
        end
    end

    return SUCCEED
end

# PORT: save.c saveRelations
@pce function saveRelations(f::FileObj)::status
    while S_save.candidateSaveRelations !== nothing &&
          (r = getDeleteHeadChain(S_save.candidateSaveRelations)) !== nothing
        if isSavedObject(r) === nothing
            @TRY sendPCE(r, NAME_SaveRelation, f)
        end
    end

    return SUCCEED
end

# PORT: save.c saveNilRefs
@pce function saveNilRefs(f::FileObj)::status
    table = S_save.saveNilRefTable
    if table !== nothing
        @for_hash_table table s begin
            inst = s.name::instance
            var = Variable(s.value)
            to = inst.slots[valInt(var.offset) + 1]::PceAny

            if onDFlag(var, D_CLONE_REFCHAIN)
                ch = Chain(to)

                storeCharFile(f, 'r')
                storeIntFile(f, storeClass(classOfObject(inst), f))
                storeIdObject(inst, isSavedObject(inst), f)
                storeIntFile(f, var.offset)
                @for_cell cell ch begin
                    ref = isSavedObject(cell.value)
                    if ref !== nothing
                        storeCharFile(f, 'R')
                        storeIdObject(cell.value, ref, f)
                    end
                end
                storeCharFile(f, 'x')
            else
                ref = isSavedObject(to)
                if ref !== nothing
                    @DEBUG NAME_save Cprintf(
                        "storing nil-ref %s-%s->%s\n", pp(inst), pp(var.name), pp(to)
                    )
                    storeCharFile(f, 'n')
                    storeIntFile(f, storeClass(classOfObject(inst), f))
                    storeIdObject(inst, isSavedObject(inst), f)
                    storeIntFile(f, var.offset)
                    storeIdObject(to, ref, f)
                end
            end
        end

        freeHashTable(table)
        S_save.saveNilRefTable = nothing
    end

    return SUCCEED
end

# PORT: save.c saveInFileObject
@pce function saveInFileObject(obj::PceAny, file::FileObj)::status
    magic = PceString()

    @TRY sendPCE(file, NAME_kind, NAME_binary) && sendPCE(file, NAME_open, NAME_write)

    if GD.SaveMagic === nothing
        GD.SaveMagic = SAVEMAGIC
    end

    S_save.objects_saved = S_save.classes_saved = S_save.save_nesting = 0
    str_set_n_ascii(magic, sizeof(GD.SaveMagic), GD.SaveMagic)
    storeStringFile(file, magic)
    storeWordFile(file, SAVEVERSION)
    S_save.saveTable = createHashTable(toInt(256), NAME_none)
    S_save.saveClassTable = createHashTable(toInt(256), NAME_none)
    if S_save.candidateSaveRelations !== nothing
        clearChain(S_save.candidateSaveRelations)
    end
    result =
        storeObject(obj, file) &&
        saveRelations(file) &&
        saveNilRefs(file) &&
        storeCharFile(file, 'x')
    closeFile(file)
    if !result
        removeFile(file)
    end
    @DEBUG NAME_statistics Cprintf(
        "Saved %d objects of %d classes\n", S_save.objects_saved, S_save.classes_saved
    )
    freeHashTable(S_save.saveTable)
    freeHashTable(S_save.saveClassTable)

    return result ? SUCCEED : FAIL
end

# PORT: save.c storeObject
@pce function storeObject(obj::PceAny, file::FileObj)::status
    if isNum(obj)
        f = valNum(obj)

        if f >= typemin(Int32) && f <= typemax(Int32) && f == trunc(f)     # fits a word
            storeCharFile(file, 'I')
            storeIntFile(file, obj)
        else
            storeCharFile(file, 'F')
            storeDoubleFile(file, f)
        end
        return SUCCEED
    end

    @pceassert isObject(obj)

    if instanceOfObject(obj, GD.ClassVar)
        # C: the distance of the two addresses, in bytes
        a = (instance(obj).address - instance(Arg(1)).address) % Int

        a += 1                     # count 1..
        if a >= 1 && a <= 9
            return storeCharFile(file, '0' + a)
        elseif a == 10
            return storeCharFile(file, '0')
        elseif obj == GD.RECEIVER
            return storeCharFile(file, 'r')
        end
    elseif instanceOfObject(obj, GD.ClassConstant)
        if isNil(obj)
            return storeCharFile(file, 'n')
        elseif isDefault(obj)
            return storeCharFile(file, 'd')
        elseif isOn(obj)           # booleans are constants!
            return storeCharFile(file, 'a')
        elseif isOff(obj)
            return storeCharFile(file, 'u')
        end
    end

    class = classOfObject(obj)

    if isAClass(class, GD.ClassName)
        if class == GD.ClassName
            storeCharFile(file, 'N')
            storeNameFile(file, obj)
            return SUCCEED
        elseif class.name == NAME_lispSymbol       # HACK
            storeCharFile(file, 'S')
            storeNameFile(file, obj)
            storeNameFile(file, getPCE(obj, NAME_package))
            return SUCCEED
        end
    end

    @DEBUG NAME_save Cprintf(
        " [%3d] Storing %s from %ld\n", S_save.save_nesting, pp(obj), Stell(file.fd)
    )

    if class.saveStyle == NAME_nil
        return storeCharFile(file, 'n')
    elseif class.saveStyle == NAME_external && (name = getNameAssoc(obj)) !== nothing
        storeCharFile(file, 'A')
        storeNameFile(file, name)
        return SUCCEED
    else                           # if ( equalName(class->saveStyle, NAME_normal) )
        ref = isSavedObject(obj)
        if ref !== nothing
            @DEBUG NAME_save Cprintf("Storing reference\n")
            storeCharFile(file, 'R')
            return storeIdObject(obj, ref, file)
        end

        sref = qadGetv(obj, NAME_storageReference, 0, PceAny[])
        if sref !== nothing
            storeCharFile(file, 'D')
            storeNameFile(file, class.name)
            return storeObject(sref, file)
        end

        ref = setSavedObj(obj)

        classref = storeClass(class, file)
        @TRY classref !== nothing
        storeCharFile(file, 'O')
        storeIntFile(file, classref)
        storeIdObject(obj, ref, file)
        storeExtensionsObject(obj, file)
        S_save.save_nesting += 1
        saveFunction = class.saveFunction
        if saveFunction !== nothing
            @DEBUG NAME_save Cprintf("Using private function\n")
            rval = callSend(saveFunction, obj, file)
        else
            if allPceSlotsClass(class)
                rval = storeSlotsObject(obj, file)
            else
                errorPce(obj, NAME_cannotSaveObject, NAME_alienData)
                rval = storeObject(NIL, file)
            end
        end
        S_save.save_nesting -= 1

        return rval
    end
end

# PORT: save.c storeExtensionsObject
@pce function storeExtensionsObject(obj::PceAny, file::FileObj)::status
    if onFlag(
        obj,
        F_CONSTRAINT | F_ATTRIBUTE | F_SENDMETHOD | F_GETMETHOD | F_HYPER | F_RECOGNISER
    )
        if onFlag(obj, F_CONSTRAINT)
            storeCharFile(file, 'c')
            storeObject(getAllConstraintsObject(obj, ON), file)
        end
        if onFlag(obj, F_ATTRIBUTE)
            storeCharFile(file, 'a')
            storeObject(getAllAttributesObject(obj, ON), file)
        end
        if onFlag(obj, F_SENDMETHOD)
            storeCharFile(file, 's')
            storeObject(getAllSendMethodsObject(obj, ON), file)
        end
        if onFlag(obj, F_GETMETHOD)
            storeCharFile(file, 'g')
            storeObject(getAllGetMethodsObject(obj, ON), file)
        end
        if onFlag(obj, F_HYPER)
            hypers = Chain(getAllHypersObject(obj, ON))

            @for_cell cell hypers begin
                candidateSaveRelation(cell.value)
            end
        end
        if onFlag(obj, F_RECOGNISER)
            storeCharFile(file, 'r')
            storeObject(getAllRecognisersGraphical(obj, ON), file)
        end
    end

    return storeCharFile(file, 'x')
end

# PORT: save.c storeSlotObject
@pce function storeSlotObject(inst::Instance, var::Variable, file::FileObj)::status
    i = valInt(var.offset)

    # C reads `val` before the flags; here the slot is read where it is used: an alien slot (a chain's head, tail and current) holds a raw
    # `cell`, which is no `PceAny`
    if onDFlag(var, D_SAVE_NORMAL)
        return storeObject(inst.slots[i + 1]::PceAny, file)
    end

    if onDFlag(var, D_SAVE_NIL | D_CLONE_REFCHAIN)
        val = inst.slots[i + 1]::PceAny
        if isSavedObject(val) !== nothing
            return storeObject(val, file)
        end
        if S_save.saveNilRefTable === nothing
            S_save.saveNilRefTable = createHashTable(toInt(32), NAME_none)
        end
        appendHashTable(S_save.saveNilRefTable, inst, var)
        storeObject(NIL, file)
    end

    return SUCCEED
end

# PORT: save.c storeSlotsObject
@pce function storeSlotsObject(obj::PceAny, file::FileObj)::status
    class = classOfObject(obj)

    @for_vector class.instance_variables var begin
        storeSlotObject(obj, var, file)
    end

    return SUCCEED
end

# PORT: save.c storeIdObject
@pce function storeIdObject(obj::PceAny, id::PceInt, file::FileObj)::status
    name = getNameAssoc(obj)
    if name !== nothing
        storeCharFile(file, 'N')
        storeNameFile(file, name)
        return SUCCEED
    end
    storeCharFile(file, 'I')
    storeIntFile(file, id)
    return SUCCEED
end

# PORT: save.c storeClass
"""
StoreClass stores the instance layout, as far as PCE typed slots are concerned. Alien slots are taken care of by specialised
load/store functions defined on the class itself.
"""
@pce function storeClass(class::Class, file::FileObj)::PceInt
    ref = isSavedClass(class)
    if ref !== nothing
        return ref
    end

    ref = setSavedClass(class)
    storeCharFile(file, 'C')
    storeNameFile(file, class.name)
    storeIntFile(file, ref)
    storeIntFile(file, toInt(pceSlotsClass(class)))
    storeSlotsClass(class, file)

    return ref
end

# PORT: save.c pceSlotsClass
@pce function pceSlotsClass(class::Class)::Int
    pce_slots = 0
    slots = valInt(class.slots)

    for n in 0:(slots - 1)
        if isPceSlot(class, n)
            pce_slots += 1
        end
    end

    return pce_slots
end

# PORT: save.c storeSlotsClass
@pce function storeSlotsClass(class::Class, file::FileObj)::status
    @for_vector class.instance_variables v begin
        var = Variable(v)
        if var.type.kind != NAME_alien
            storeNameFile(file, var.name)
        end
    end

    return SUCCEED
end

# ── loading ─────────────────────────────────────────────────────────────────

# PORT: save.c classdef as ClassDef
"A saved class. A view and no struct of its own, because `savedClassTable` holds it as an `Any`."
@NewClass struct ClassDef
    class::Class                   # current class structure
    class_name::Name               # name of this class
    slots::Int                     # number of saved slots
    offset::Union{Nothing, Vector{Int}}                    # array of slot offsets
    name::Union{Nothing, Vector{Union{Nothing, Name}}}     # array of slot-names
end

# PORT: save.c loadWord
@pce function loadWord(fd::IOSTREAM)::Int
    cvrt = Sgetw(fd) % UInt32
    rval = ntoh(cvrt)              # the file has the high byte first
    @DEBUG NAME_byteOrder Cprintf("loadWord(0x%lx) --> %ld\n", Int(cvrt), Int(rval))
    return Int(rval % Int32)
end

# PORT: save.c double_byte_order as double_byte_order_save
const double_byte_order_save =
    ENDIAN_BOM == 0x04030201 ? (0, 1, 2, 3, 4, 5, 6, 7) : (7, 6, 5, 4, 3, 2, 1, 0)
# PORT: save.c BYTES_PER_DOUBLE as BYTES_PER_DOUBLE_save
const BYTES_PER_DOUBLE_save = length(double_byte_order_save)

# PORT: save.c loadDouble
@pce function loadDouble(fd::IOSTREAM)::Float64
    cl = zeros(UInt8, BYTES_PER_DOUBLE_save)

    for i in 1:BYTES_PER_DOUBLE_save
        c = Sgetc(fd)

        cl[double_byte_order_save[i] + 1] = c % UInt8
    end

    return only(reinterpret(Float64, cl))
end

# PORT: save.c loadStringFile
"loadStringFile() loads a string saved using storeStringFile(). See there for format details."
@pce function loadStringFile(fd::IOSTREAM, s::PceString)::status
    size = loadWord(fd)

    if size >= 0
        str_inithdr(s, false)
        s.s_size = size

        str_alloc(s)
        if Sfread(s.s_textA, 1, size, fd) != size
            return FAIL
        end
    else
        str_inithdr(s, true)
        s.s_size = -size
        str_alloc(s)

        oenc = fd.encoding
        fd.encoding = ENC_UTF8
        for i in 0:(s.s_size - 1)
            chr = Sgetcode(fd)

            if chr != EOF
                str_storeW(s, i, chr)
            else
                fd.encoding = oenc
                return FAIL
            end
        end
    end

    return SUCCEED
end

# PORT: save.c loadName
@pce function loadName(fd::IOSTREAM)::Union{Nothing, Name}
    s = PceString()

    if loadStringFile(fd, s)
        name = StringToName(s)
        str_unalloc(s)

        return name
    end

    return nothing
end

# PORT: save.c restoreMessage
@pce function restoreMessage(msg::PceAny)::Nothing
    if S_save.restoreMessages === nothing
        S_save.restoreMessages = newObject(GD.ClassChain)
    end

    appendChain(S_save.restoreMessages, msg)
end

# PORT: save.c loadNilRef
@pce function loadNilRef(fd::IOSTREAM)::status
    classid = toInt(loadWord(fd))
    r1 = loadNameObject(fd)
    offset = loadWord(fd)
    r2 = loadNameObject(fd)
    d = getMemberHashTable(S_save.savedClassTable, classid)
    f = getMemberHashTable(S_save.restoreTable, r1)
    t = getMemberHashTable(S_save.restoreTable, r2)

    if d === nothing
        return errorPce(GD.LoadFile, NAME_noSavedClassDef, classid)
    end
    if f === nothing
        return errorPce(GD.LoadFile, NAME_referencedObjectNotLoaded, r1)
    end
    if t === nothing
        return errorPce(GD.LoadFile, NAME_referencedObjectNotLoaded, r2)
    end

    def = ClassDef(d)
    if (def.offset::Vector{Int})[offset + 1] >= 0
        @DEBUG NAME_save Cprintf(
            "Restoring (nil)ref %s-%s --> %s\n", pp(f), pp(def.name[offset + 1]), pp(t)
        )
        assignField(f, (def.offset::Vector{Int})[offset + 1], t)
    end
    # else slot is gone; no problem I think

    return SUCCEED
end

# PORT: save.c loadReferenceChain
@pce function loadReferenceChain(fd::IOSTREAM)::status
    classid = toInt(loadWord(fd))
    r1 = loadNameObject(fd)
    offset = loadWord(fd)
    d = getMemberHashTable(S_save.savedClassTable, classid)
    f = getMemberHashTable(S_save.restoreTable, r1)

    if d === nothing
        return errorPce(GD.LoadFile, NAME_noSavedClassDef, classid)
    end
    if f === nothing
        return errorPce(GD.LoadFile, NAME_referencedObjectNotLoaded, r1)
    end

    def = ClassDef(d)
    if (def.offset::Vector{Int})[offset + 1] >= 0
        ch = newObject(GD.ClassChain)

        assignField(f, (def.offset::Vector{Int})[offset + 1], ch)
        while true
            c = Sgetc(fd)
            if c == Int('R')
                r2 = loadNameObject(fd)
                o2 = getMemberHashTable(S_save.restoreTable, r2)

                if o2 === nothing
                    return errorPce(GD.LoadFile, NAME_referencedObjectNotLoaded, r2)
                end
                appendChain(ch, o2)
            elseif c == Int('x')
                break
            else
                errorPce(f, NAME_illegalCharacter, toInt(c), toInt(Stell(fd)))
                return FAIL
            end
        end
    end
    # else slot is gone; no problem I think

    return SUCCEED
end

# PORT: save.c checkObjectMagic
@pce function checkObjectMagic(fd::IOSTREAM)::status
    if GD.SaveMagic === nothing
        GD.SaveMagic = SAVEMAGIC
    end

    magic = codeunits(GD.SaveMagic)
    ls = length(magic)

    l = loadWord(fd)
    if l == ls
        tmp = zeros(UInt8, LINESIZE)

        Sfread(tmp, 1, sizeof(SAVEMAGIC), fd)
        tmp[ls + 1] = EOS
        @DEBUG NAME_save Cprintf(
            "magic = ``%s''; SaveMagic = ``%s''\n", String(tmp[1:ls]), GD.SaveMagic
        )
        rval = view(tmp, 1:(ls - 1)) == view(magic, 1:(ls - 1)) ? SUCCEED : FAIL
    else
        rval = FAIL
        @DEBUG NAME_save Cprintf("First word = %ld, should be %d\n", l, ls)
    end

    return rval
end

# PORT: save.c getObjectSourceSink
@pce function getObjectSourceSink(f::SourceSink)::PceAny
    fd = Sopen_object(f, "rbr")
    if fd === nothing
        return nothing
    end

    GD.LoadFile = f                # TBD: pass as argument

    if !checkObjectMagic(fd)
        Sclose(fd)

        errorPce(f, NAME_badFile, NAME_object)
        return nothing
    end

    GD.restoreVersion = loadWord(fd)
    if GD.restoreVersion != SAVEVERSION
        errorPce(f, NAME_newSaveVersion, toInt(GD.restoreVersion), toInt(SAVEVERSION))
    end

    S_save.savedClassTable = createHashTable(toInt(128), NAME_none)
    S_save.restoreTable = createHashTable(toInt(256), NAME_none)
    if S_save.restoreMessages !== nothing
        clearChain(S_save.restoreMessages)
    end
    result = loadObject(fd)
    if result !== nothing
        addCodeReference(result)
    end
    if GD.restoreVersion >= 13
        while true
            c = Int(Sgetc(fd) % Int8)     # C: a `char`, which is signed
            if c == Int('s')       # support (relation) objects
                if loadObject(fd) === nothing
                    return nothing # TBD
                end
            elseif c == Int('n')
                if !loadNilRef(fd)
                    return nothing
                end
            elseif c == Int('r')
                if !loadReferenceChain(fd)
                    return nothing
                end
            elseif c == Int('x')
                break
            else
                errorPce(f, NAME_illegalCharacter, toInt(c), toInt(Stell(fd)))
                return nothing
            end
        end
    end

    freeHashTable(S_save.restoreTable)
    freeHashTable(S_save.savedClassTable)
    Sclose(fd)

    if result !== nothing
        messages = S_save.restoreMessages
        if messages !== nothing
            while (msg = getDeleteHeadChain(messages)) !== nothing
                forwardCodev(msg, 0, PceAny[])
            end
        end

        delCodeReference(result)
        pushAnswerObject(result)
    end

    GD.LoadFile = nothing

    return result
end

# PORT: save.c updateFlagsObject
@pce function updateFlagsObject(obj::PceAny)::Nothing
    if instanceOfObject(obj, GD.ClassFunction)
        setFlag(obj, F_ACTIVE | F_NOTANY)
    end
end

# PORT: save.c loadExtensionsObject
@pce function loadExtensionsObject(obj::Instance, fd::IOSTREAM)::status
    if GD.restoreVersion <= 7
        return SUCCEED             # extensions in interceptor
    end

    while true
        if GD.restoreVersion == 8
            c = Int(Sgetc(fd) % Int8)     # C: a `char`, which is signed
            if c != Int('e')
                Sungetc(c, fd)
                return SUCCEED
            end
        end

        c = Int(Sgetc(fd) % Int8)
        if c == Int('x')
            return SUCCEED
        elseif c == Int('a')
            setFlag(obj, F_ATTRIBUTE)
            ext = loadObject(fd)
            appendHashTable(GD.ObjectAttributeTable, obj, ext)
            addRefObj(ext)
        elseif c == Int('c')
            setFlag(obj, F_CONSTRAINT)
            ext = loadObject(fd)
            appendHashTable(GD.ObjectConstraintTable, obj, ext)
            addRefObj(ext)
        elseif c == Int('s')
            setFlag(obj, F_SENDMETHOD)
            ext = loadObject(fd)
            appendHashTable(GD.ObjectSendMethodTable, obj, ext)
            addRefObj(ext)
        elseif c == Int('g')
            setFlag(obj, F_GETMETHOD)
            ext = loadObject(fd)
            appendHashTable(GD.ObjectGetMethodTable, obj, ext)
            addRefObj(ext)
        elseif c == Int('r')
            setFlag(obj, F_RECOGNISER)
            ext = loadObject(fd)
            appendHashTable(GD.ObjectRecogniserTable, obj, ext)
            addRefObj(ext)
        elseif c == Int('h')
            setFlag(obj, F_HYPER)
            ext = loadObject(fd)
            appendHashTable(GD.ObjectHyperTable, obj, ext)
            addRefObj(ext)
        else
            errorPce(GD.LoadFile, NAME_illegalCharacter, toInt(c), toInt(Stell(fd)))
            return FAIL
        end
    end
end

# PORT: save.c loadObject
@pce function loadObject(fd::IOSTREAM)::PceAny
    start = 0

    @DEBUG NAME_save (start = Stell(fd))

    c = Sgetc(fd)
    if c == Int('d')
        return DEFAULT
    elseif c == Int('n')
        return NIL
    elseif c == Int('a')
        return ON
    elseif c == Int('u')
        return OFF
    elseif c == Int('r')
        return GD.RECEIVER
    elseif Int('1') <= c <= Int('9')
        return Arg(c - Int('0'))
    elseif c == Int('0')
        return Arg(10)
    elseif c == Int('N')
        return loadName(fd)
    elseif c == Int('I')
        return toInt(loadWord(fd))
    elseif c == Int('F')
        return toNum(loadDouble(fd))
    elseif c == Int('R')
        ref = loadNameObject(fd)

        r = getMemberHashTable(S_save.restoreTable, ref)
        if r === nothing
            errorPce(GD.LoadFile, NAME_referencedObjectNotLoaded, ref)
            return nothing
        end
        return r
    elseif c == Int('A')
        name = loadName(fd)

        r = getObjectFromReferencePce(GD.PCE, name)
        if r === nothing
            errorPce(NIL, NAME_noAssoc, name)
            return nothing
        end
        return r
    elseif c == Int('D')
        classname = loadName(fd)
        t = nameToType(classname)
        sref = loadObject(fd)

        if !isClassType(t)
            errorPce(t, NAME_notClassType)
            return NIL
        end

        rval = checkType(sref, t, NIL)
        if rval !== nothing
            return rval
        end

        errorPce(classname, NAME_cannotConvert, sref)
        return NIL
    elseif c == Int('C') || c == Int('O')
        if c == Int('C')
            restoreClass(fd)
            c = Sgetc(fd)
            if c != Int('O')
                errorPce(GD.LoadFile, NAME_illegalCharacter, toInt(c), toInt(Stell(fd)))
                return nothing
            end
        end

        classid = toInt(loadWord(fd))

        d = getMemberHashTable(S_save.savedClassTable, classid)
        if d === nothing
            errorPce(GD.LoadFile, NAME_noSavedClassDef, classid)
            return nothing
        end
        def = ClassDef(d)

        name = loadNameObject(fd)
        class = def.class
        if class !== nothing
            obj = allocObject(class, false)

            if isName(name)
                newAssoc(name, obj)
            end
            addCodeReference(obj)

            @DEBUG NAME_save Cprintf("Loading %s from %ld\n", pp(obj), start)

            appendHashTable(S_save.restoreTable, name, obj)
            loadExtensionsObject(obj, fd)

            loadFunction = class.loadFunction
            if loadFunction !== nothing
                callSend(loadFunction, obj, fd, def)
            else
                loadSlotsObject(obj, fd, def)
            end
            updateFlagsObject(obj)

            if SAVEVERSION != GD.restoreVersion || GD.PCEdebugging
                checkConvertedObject(obj, def) || return nothing
            end

            createdClass(class, obj, NAME_loaded)

            @DEBUG NAME_save CheckObject(obj, OFF, DEFAULT, DEFAULT)
            delCodeReference(obj)

            return obj
        else                       # no class; load into sheet
            sh = createObjectv(isName(name) ? name : NIL, GD.ClassSheet, 0, PceAny[])

            valueSheet(sh, NAME_className, def.class_name)
            @DEBUG NAME_save Cprintf("Loading %s from %ld\n", pp(sh), start)
            appendHashTable(S_save.restoreTable, name, sh)
            loadExtensionsObject(sh, fd)

            for i in 1:(def.slots)
                slotValue = loadObject(fd)
                if slotValue === nothing
                    return nothing
                end
                valueSheet(sh, (def.name::Vector{Union{Nothing, Name}})[i], slotValue)
            end

            @DEBUG NAME_save CheckObject(sh, OFF, DEFAULT, DEFAULT)
            return sh
        end
    elseif c == Int('S')           # lisp-symbol hack
        ns = PceString()
        ps = PceString()

        if loadStringFile(fd, ns) && loadStringFile(fd, ps)
            name = StringToName(ns)
            package = StringToName(ps)
            symbol_class = getConvertClass(GD.ClassClass, NAME_lispSymbol)
            symbol = newObject(symbol_class, name, package)

            str_unalloc(ns)
            str_unalloc(ps)

            return symbol
        end

        return nothing
    else
        index = Stell(fd) - 1
        errorPce(GD.LoadFile, NAME_illegalCharacter, toInt(c), toInt(index))
        return nothing
    end
end

# PORT: save.c loadNameObject
@pce function loadNameObject(fd::IOSTREAM)::PceAny
    c = Sgetc(fd)
    if c == Int('I')
        return toInt(loadWord(fd))
    elseif c == Int('N')
        return loadName(fd)
    else
        errorPce(GD.LoadFile, NAME_illegalCharacter, toInt(c), toInt(Stell(fd) - 1))
        return nothing
    end
end

# PORT: save.c restoreClass
@pce function restoreClass(fd::IOSTREAM)::status
    name = loadName(fd)
    classid = toInt(loadWord(fd))
    slots = loadWord(fd)

    if GD.restoreVersion == 1
        slots += 1
    end

    def = ClassDef(instance(UInt(0), UInt(0), UInt(0), slotcount(ClassDef)))
    def.class_name = name
    def.offset = zeros(Int, slots)
    def.name = Vector{Union{Nothing, Name}}(nothing, slots)

    class = checkType(name, GD.TypeClass, NIL)
    def.class = class
    if class !== nothing
        realiseClass(def.class)
    else
        errorPce(GD.LoadFile, NAME_loadNoClass, name)
    end
    def.slots = slots
    appendHashTable(S_save.savedClassTable, classid, def)

    for i in 1:slots
        slot_name = loadName(fd)

        (def.name::Vector{Union{Nothing, Name}})[i] = slot_name
        if def.class !== nothing
            (def.offset::Vector{Int})[i] = offsetVariable(def.class, slot_name)
            if (def.offset::Vector{Int})[i] < 0
                errorPce(GD.LoadFile, NAME_loadOldSlot, def.class, slot_name)
            end
        end
    end

    return SUCCEED
end

# PORT: save.c definedSlotClassDef
@pce function definedSlotClassDef(def::ClassDef, slot::Name)::status
    for i in 1:(def.slots)
        if (def.name::Vector{Union{Nothing, Name}})[i] == slot
            return SUCCEED
        end
    end

    return FAIL
end

# PORT: save.c offsetVariable
@pce function offsetVariable(class::Class, name::Name)::Int
    var = getInstanceVariableClass(class, name)
    if var !== nothing && var.type.kind != NAME_alien
        return valInt(var.offset)
    end

    return -1
end

# PORT: save.c loadSlotsObject
@pce function loadSlotsObject(obj::PceAny, fd::IOSTREAM, def::ClassDef)::status
    inst = instance(obj)

    for i in 1:(def.slots)
        slotValue = loadObject(fd)
        if slotValue === nothing
            return FAIL
        end
        slot = (def.offset::Vector{Int})[i]
        if slot < 0                # slot out of use
            if hasSendMethodObject(inst, NAME_convertOldSlot)
                sendPCE(
                    inst,
                    NAME_convertOldSlot,
                    (def.name::Vector{Union{Nothing, Name}})[i],
                    slotValue
                )
            end
            continue
        end
        if GD.restoreVersion != SAVEVERSION || GD.PCEdebugging
            var = Variable(
                (def.class.instance_variables.elements::Vector{PceAny})[slot + 1]
            )

            converted = checkType(slotValue, var.type, inst)
            if converted !== nothing
                slotValue = converted
            end
        end
        assignField(inst, slot, slotValue)
    end

    return SUCCEED
end

# PORT: save.c checkConvertedObject
@pce function checkConvertedObject(obj::PceAny, def::ClassDef)::status
    class = def.class
    slots = valInt(class.slots)
    inst = instance(obj)

    if hasSendMethodObject(inst, NAME_convertLoadedObject)
        sendPCE(
            inst, NAME_convertLoadedObject, toInt(GD.restoreVersion), toInt(SAVEVERSION)
        )
    end

    for i in 0:(slots - 1)
        if isPceSlot(class, i)
            var = getInstanceVariableClass(class, toInt(i))
            value = inst.slots[i + 1]::PceAny

            if var === nothing
                Cprintf("Can't find variable %d of %s\n", i, pp(class))
                continue
            end

            if isDefault(value) && getClassVariableClass(class, var.name) !== nothing
                continue
            end

            if hasSendMethodObject(inst, NAME_initialiseNewSlot) &&
                !definedSlotClassDef(def, var.name)
                sendPCE(inst, NAME_initialiseNewSlot, var)
            end
            value = inst.slots[i + 1]::PceAny

            if checkType(value, var.type, inst) === nothing &&
                !(isNil(value) && onDFlag(var, D_SAVE_NIL))
                errorPce(inst, NAME_badSlotValue, var.name, value)
            end
        end
    end

    return SUCCEED
end
