# UPSTREAM: swipl-devel packages/xpce/src/ker/error.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2025, University of Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: error.c initialiseError
@pce function initialiseError(
    e::Error, id::Name, format::StringObj, kind::Name, feedback::Name
)::status
    if isDefault(kind)
        kind = NAME_warning
    end
    if isDefault(feedback)
        feedback = NAME_report
    end

    @assign e id id
    @assign e format format
    @assign e kind kind
    @assign e feedback feedback

    lockObject(e, ON)
    appendHashTable(GD.ErrorTable, e.id, e)

    return SUCCEED
end

# PORT: error.c getConvertError
# DIVERGES: `id` is any object: chain.c's `errorPce(NAME_noMember, obj)` hands an element in the place of the name.
@pce function getConvertError(class::PceAny, id::PceAny)::Union{Nothing, Error}
    if !isdefined(GD, :ErrorTable)
        if GD.inBoot
            return nothing
        end
        realiseClass(GD.ClassError)
        if !isdefined(GD, :ErrorTable)
            return nothing
        end
    end

    e = getMemberHashTable(GD.ErrorTable, id)
    if e !== nothing
        return e
    end

    exceptionPce(GD.PCE, NAME_undefinedError, id)

    return getMemberHashTable(GD.ErrorTable, id)
end

# PORT: error.c displayError
@pce function displayError(e::Error, argc::Int, argv::AbstractVector{PceAny})::status
    if e.feedback == NAME_report
        av = Vector{PceAny}(nothing, argc + 2)

        av[1] = e.kind
        av[2] = e.format
        for i in 1:argc
            av[i + 2] = argv[i]
        end

        sendv(argv[1], NAME_report, argc + 2, av)
    else
        s = PceString()

        str_writefv(s, e.format, argc, argv)

        if e.kind == NAME_inform || e.kind == NAME_status
            Cprintf("[PCE: ")
        else
            Cprintf("[PCE %s: ", strName(e.kind))
        end

        Cputstr(s)
        str_unalloc(s)

        if e.kind == NAME_fatal ||
            e.feedback == NAME_backtrace ||
            (
                e.feedback == NAME_print &&
                e.kind != NAME_inform &&
                e.kind != NAME_status &&
                e.kind != NAME_warning
            )
            Cprintf("\n\tin: ")
            pceWriteErrorGoal()
            if e.feedback == NAME_backtrace
                pceBackTrace(nothing, 20)
            else
                Cprintf(
                    "Use `?- send(error(%s), feedback, backtrace).` to force a backtrace\n",
                    pp(e.id)
                )
            end
            Cputchar(7)            # ^G: ASCII bell
            debuggingPce(GD.PCE, ON)
        end
        Cprintf("]\n")
    end

    return SUCCEED
end

# PORT: error.c getFormatError
@pce function getFormatError(
    e::Error, argc::Int, argv::AbstractVector{PceAny}
)::Union{Nothing, StringObj}
    s = PceString()

    str_writefv(s, e.format, argc, argv)

    sobj = StringToString(s)
    str_unalloc(s)

    return sobj
end

# ── class declaration ───────────────────────────────────────────────────────

# Type declarations

# PORT: error.c T_initialise as T_initialise_error
const T_initialise_error = String[
    "name=name",
    "format=string",
    "kind=[{status,inform,warning,error,fatal,ignored}]",
    "feedback=[{report,throw,print,backtrace}]"
]

# Instance variables

# PORT: error.c var_error
const var_error = vardecl[
    IV(NAME_id, "name", IV_GET, NAME_name, "Unique identifier"),
    IV(NAME_format, "string", IV_GET, NAME_report, "Format used to print the message"),
    IV(
        NAME_kind,
        "{status,inform,warning,error,fatal,ignored}",
        IV_BOTH,
        NAME_report,
        "Kind of message"
    ),
    IV(
        NAME_feedback,
        "{report,throw,print,backtrace}",
        IV_BOTH,
        NAME_report,
        "Where (how) the report is reported"
    )
]

# Send methods

# PORT: error.c send_error
const send_error = senddecl[
    SM(
        NAME_initialise,
        4,
        T_initialise_error,
        initialiseError,
        DEFAULT,
        "-> id, format, [kind], [feedback]"
    ),
    SM(
        NAME_display,
        1,
        "unchecked ...",
        displayError,
        NAME_report,
        "Display the error message using context"
    )
]

# Get methods

# PORT: error.c get_error
const get_error = getdecl[
    GM(
        NAME_convert,
        1,
        "error",
        "name",
        getConvertError,
        NAME_oms,
        "Convert id into error"
    ),
    GM(NAME_lookup, 1, "error", "name", getConvertError, NAME_oms, "Convert id into error"),
    GM(
        NAME_format,
        1,
        "string",
        "unchecked ...",
        getFormatError,
        NAME_report,
        "Return a formatted error message"
    )
]

# Resources

# PORT: error.c rc_error
const rc_error = nothing

# Class declaration

# PORT: error.c error_termnames
const error_termnames = Name[NAME_id, NAME_format, NAME_kind, NAME_feedback]

# PORT: error.c error_decls
const error_decls = @ClassDecl(
    var_error, send_error, get_error, rc_error, 2, error_termnames
)

# PORT: error.c makeClassError
@pce function makeClassError(class::Class)::status
    declareClass(class, error_decls)

    GD.ErrorTable = globalObject(NAME_errors, GD.ClassHashTable)
    initErrorDatabase(GD.ErrorTable)

    return SUCCEED
end

# ── error database ──────────────────────────────────────────────────────────

# PORT: error.c ET_ERROR
const ET_ERROR = 0x00
# PORT: error.c ET_WARNING
const ET_WARNING = 0x01
# PORT: error.c ET_STATUS
const ET_STATUS = 0x02
# PORT: error.c ET_INFORM
const ET_INFORM = 0x03
# PORT: error.c ET_FATAL
const ET_FATAL = 0x04
# PORT: error.c ET_IGNORED
const ET_IGNORED = 0x05
# PORT: error.c ET_MASK
const ET_MASK = 0x0f

# PORT: error.c EF_THROW
const EF_THROW = 0x00
# PORT: error.c EF_PRINT
const EF_PRINT = 0x10
# PORT: error.c EF_REPORT
const EF_REPORT = 0x20
# PORT: error.c EF_BACKTRACE
const EF_BACKTRACE = 0x40
# PORT: error.c EF_MASK
const EF_MASK = 0xf0

# PORT: error.c error_def
struct error_def
    id::Name
    flags::Int
    format::String
end

# PORT: error.c errors
const errors = error_def[
    # Files
    error_def(NAME_badFile, EF_REPORT, "%N: Not an %s file"),
    error_def(NAME_cannotStat, EF_REPORT, "%N: Cannot get file attributes: %s"),
    error_def(NAME_cannotSeekNonFile, 0, "%N: Cannot seek non-regular file"),
    error_def(NAME_chdir, EF_REPORT, "%N: Cannot change directory to %s: %s"),
    error_def(NAME_mkdir, EF_REPORT, "%N: Cannot make directory: %s"),
    error_def(NAME_rmdir, EF_REPORT, "%N: Cannot remove directory: %s"),
    error_def(NAME_backupFile, EF_REPORT, "%N: Cannot make a backup in %s: %s"),
    error_def(NAME_openFile, EF_REPORT, "%N: Cannot open for %s: %s"),
    error_def(NAME_readDirectory, EF_REPORT, "%N: Cannot read: %s"),
    error_def(NAME_removeFile, EF_REPORT, "%N: Cannot remove: %s"),
    error_def(NAME_renameFile, EF_REPORT, "%N: Cannot rename to %s: %s"),
    error_def(NAME_ioError, EF_REPORT, "%N: IO error: %s"),
    # Media and devices
    error_def(NAME_cannotLoad, EF_REPORT, "%N: Cannot load %N: %s"),
    error_def(NAME_cannotSave, EF_REPORT, "%N: Cannot save to %N: %s"),
    error_def(NAME_noData, EF_REPORT, "%N: Has no data"),
    error_def(NAME_cannotPlay, EF_REPORT, "%N: Cannot play: %s"),
    error_def(NAME_cannotRecord, EF_REPORT, "%N: Cannot record: %s"),
    error_def(NAME_noCamera, EF_REPORT, "%N: No such camera"),
    error_def(NAME_cannotOpen, EF_REPORT, "%N: Cannot open: %s"),
    error_def(NAME_cannotSeek, EF_REPORT, "%N: Cannot seek in a live stream"),
    error_def(NAME_cannotCreate, EF_REPORT, "%N: Cannot create: %s"),
    error_def(NAME_cannotExpand, EF_REPORT, "%N: Cannot expand: %s"),    # SYNC 11.0.4: 9bb732d86
    error_def(NAME_notSupported, EF_REPORT, "%N: Not supported: %s"),
    error_def(NAME_unknownKey, EF_REPORT, "%N: Unknown key: %s"),
    error_def(NAME_seekFile, EF_REPORT, "%N: Cannot seek to %d from %s: %s"),
    error_def(NAME_cannotFindFile, EF_REPORT, "%N: Cannot find. Path = \"%s\""),
    error_def(NAME_noFile, EF_REPORT, "%N: No associated file"),
    error_def(NAME_noTempFile, EF_REPORT, "%I: Cannot create temporary file: %s"),
    error_def(NAME_notOpenFile, 0, "%N: Not open in mode %s"),
    error_def(NAME_noPipe, EF_REPORT, "%N: Cannot create pipe: %s"),
    # frame<-open_file
    error_def(NAME_tooManyFilters, 0, "%O: too many (>25) filters"),
    error_def(NAME_SDLFileDialog, 0, "%O: frame<-{open,save}_file: %N"),
    # Process
    error_def(NAME_unknownSignal, 0, "%O: Unknown signal: %s"),
    error_def(NAME_outOfPtys, EF_REPORT, "%O: Out of pseudo-tty's"),
    error_def(NAME_openTty, EF_REPORT, "%O: Cannot open terminal %s: %s"),
    error_def(NAME_ioctlGet, EF_REPORT, "%O: Failed to fetch parameters of %s: %s"),
    error_def(NAME_ioctlSet, EF_REPORT, "%O: Failed to set parameters of %s: %s"),
    error_def(NAME_killedOnExit, ET_STATUS, "%N: Process killed on exit"),
    error_def(NAME_processExitStatus, EF_REPORT, "%N: Process exit status %d"),
    error_def(NAME_ptyError, EF_REPORT, "%N: Could not get pseudo terminal"),
    error_def(NAME_execError, EF_REPORT, "%N: Failed to execute: %s"),
    # C-symbols
    error_def(NAME_notEnoughMemory, ET_WARNING | EF_REPORT, "%N: Not enough memory"),
    error_def(NAME_noVertex, EF_REPORT, "%N: No vertex %d"),
    error_def(NAME_noRenderer, EF_REPORT, "%N: No frame is open to draw with"),
    error_def(NAME_representation, 0, "%O: cannot represent due to %s"),
    # Sockets
    error_def(NAME_socket, EF_REPORT, "%N: Cannot %s socket: %s"),
    error_def(NAME_noHost, EF_REPORT, "%N: Cannot find host %s"),
    error_def(NAME_noDomain, 0, "%N: no domain and cannot infer default"),
    error_def(NAME_hostname, 0, "%N: cannot get hostname: %s"),
    error_def(
        NAME_noSocketDomain, ET_WARNING | EF_REPORT, "%N: No support for %s domain sockets"
    ),
    # Class Variables
    error_def(
        NAME_incompatibleClassVariable,
        0,
        "%N: Associated class-variable has incompatible type"
    ),
    error_def(NAME_noClassVariable, 0, "%N: No associated class_variable"),
    error_def(
        NAME_defaultSyntaxError,
        ET_WARNING | EF_PRINT,
        "%I: %N:%d Syntax error in Defaults-file"
    ),
    error_def(
        NAME_oldDefaultFormat, ET_WARNING | EF_PRINT, "%N: old fashioned default syntax: %s"
    ),
    error_def(
        NAME_classVariablesNotObtained,
        ET_WARNING | EF_PRINT,
        "%O: class-variables have not been obtained"
    ),
    # Window system
    error_def(
        NAME_sdlInitialize,
        0,
        "%N: Cannot initialise the window system: %s (SDL_VIDEODRIVER=%s)"
    ),
    error_def(
        NAME_noDisplay, 0, "%N: No display: the window system could not be initialised"
    ),
    # Fonts
    error_def(
        NAME_noDefaultFont, ET_FATAL, "%N: No default font defined (Pce.Display.no_font)"
    ),
    error_def(
        NAME_replacedFont, ET_WARNING | EF_PRINT, "%N: Failed to open; replaced by %N"
    ),
    error_def(NAME_badFontAlias, ET_WARNING, "%O: Bad font alias %N --> %O"),
    # Class variable-errors
    error_def(
        NAME_cannotConvertDefault,
        ET_WARNING | EF_PRINT,
        "%N: Failed to convert %s.  Trying program default"
    ),
    error_def(
        NAME_cannotConvertProgramDefault,
        ET_FATAL,
        "%N: Failed to convert program default \"%s\""
    ),
    # Save/Load
    error_def(
        NAME_newSaveVersion,
        ET_IGNORED | EF_PRINT,
        "%N: Saved as version %d, current version is %d"
    ),
    error_def(NAME_cannotSaveObject, 0, "%O: Cannot save object: %s"),
    error_def(NAME_noAssoc, 0, "%N: No external object @%s"),
    error_def(NAME_loadMessage, ET_STATUS | EF_PRINT, "%O: %s"),
    error_def(NAME_illegalCharacter, ET_FATAL, "%O: Illegal character (%c) at index %d"),
    error_def(
        NAME_referencedObjectNotLoaded, ET_FATAL, "%N: Referenced object %O not loaded"
    ),
    error_def(
        NAME_noSavedClassDef, ET_FATAL, "%N: Cannot find class-definition from id = %d"
    ),
    error_def(
        NAME_loadNoClass, ET_WARNING | EF_PRINT, "%N: Referenced class %s does not exist"
    ),
    error_def(
        NAME_loadOldSlot,
        ET_WARNING | EF_PRINT,
        "%N: Slot %s<-%s is is not in current class definition"
    ),
    # Types
    error_def(
        NAME_argumentType,
        EF_BACKTRACE | ET_WARNING,
        "%N: Argument %d (%s): `%s' expected, found `%O'"
    ),
    error_def(
        NAME_missingArgument,
        EF_BACKTRACE | ET_WARNING,
        "%N: Missing argument %d (%s): `%s' expected"
    ),
    error_def(NAME_unexpectedType, EF_BACKTRACE | ET_WARNING, "%O: Should be a %N"),
    error_def(
        NAME_unresolvedType,
        EF_BACKTRACE | ET_WARNING,
        "%N: Unresolved type (not built-in and no such class)"
    ),
    error_def(NAME_elementType, EF_BACKTRACE | ET_WARNING, "%O: Element %d is not a %N"),
    error_def(NAME_cannotConvert, EF_BACKTRACE | ET_WARNING, "%N: Cannot convert %O"),
    error_def(
        NAME_argumentCount, EF_BACKTRACE | ET_WARNING, "%N: Behaviour has %d arguments"
    ),
    error_def(NAME_noNamedArgument, EF_BACKTRACE | ET_WARNING, "%N: No argument named %s"),
    error_def(
        NAME_unboundAfterBoundArgument,
        EF_BACKTRACE | ET_WARNING,
        "%N: un-named arguments cannot appear after named arguments"
    ),
    error_def(NAME_typeLoop, EF_BACKTRACE | ET_WARNING, "%N: Type translation loop for %O"),
    error_def(NAME_noTypeKind, EF_BACKTRACE | ET_WARNING, "%N: Unknown type-kind: %s"),
    error_def(NAME_badTypeSyntax, 0, "%N: Syntax error in type-specification"),
    error_def(
        NAME_instantiationFault, EF_BACKTRACE | ET_WARNING, "%N: %N: Instantiation fault"
    ),
    # text_item
    error_def(
        NAME_cannotConvertText, EF_REPORT | ET_WARNING, "%N: Cannot convert `%s' to a %N"
    ),
    error_def(NAME_soleCompletion, EF_REPORT | ET_STATUS, "%N: Sole completion"),
    error_def(NAME_completeNoMatch, EF_REPORT | ET_WARNING, "%N: No Match"),
    # Text (editor, text_buffer)
    error_def(NAME_mismatchedBracket, EF_REPORT | ET_STATUS, "%IMismatched bracket"),
    error_def(NAME_noMatchingBracket, EF_REPORT | ET_STATUS, "%INo matching bracket"),
    error_def(
        NAME_undoOverflow,
        EF_REPORT | ET_IGNORED,
        "%ICouldn't store undo information; check Pce.TextBuffer.undo_size"
    ),
    # Tables
    error_def(NAME_badParameterKeyVector, 0, "%O: Bad parameter- or key-vector"),
    error_def(NAME_badVectorSize, 0, "%O: Vector %O should have %d elements"),
    error_def(NAME_noTable, 0, "%O: Table has no hash_tables"),
    # Graphicals
    error_def(
        NAME_rotate90, 0, "%O: Graphicals may only be rotated with multiples of 90 degrees"
    ),
    error_def(NAME_alreadyShown, 0, "%O: %O is already shown in %O"),
    error_def(NAME_alreadyHasParent, 0, "%O: Already has a parent"),
    error_def(NAME_wouldBeCyclic, 0, "%O: operation would lead to a cycle"),
    error_def(NAME_mustBeCreatedBefore, 0, "%O: Must be ->create'd before `%s'"),
    error_def(NAME_badTexture, 0, "%N: Unknown texture"),
    error_def(NAME_drawingError, 0, "%N: Cannot draw: %s"),
    error_def(NAME_badDash, 0, "%N: Dash pattern %N has no dashes"),
    error_def(NAME_tooManyScreenLines, 0, "%N: More than 500 lines???"),
    # Dialog Items
    error_def(NAME_noDefaultLabel, 0, "%N: No default label for %s"),
    error_def(
        NAME_graphicalNotDisplayed,
        0,
        "%N: Cannot open popup on not-displayed graphical: %s"
    ),
    # Arithmetic
    error_def(NAME_noVar, 0, "%N: Cannot find variable %N"),
    error_def(NAME_multipleVar, 0, "%N: Variable %N occurs more than once"),
    error_def(NAME_domainError, 0, "%N: Domain error: %s"),
    # Message passing
    error_def(NAME_freedObject, 0, "%N: Freed object: %O"),
    error_def(
        NAME_noBehaviour, EF_BACKTRACE | ET_WARNING, "%O: No implementation for: %s%s"
    ),
    error_def(
        NAME_noTextBehaviour,
        ET_WARNING,
        "%O: No implementation for interactive function: ->%s"
    ),
    error_def(NAME_noClass, EF_BACKTRACE | ET_WARNING, "%N: Unknown class"),
    error_def(
        NAME_noSuperClassOf,
        EF_BACKTRACE | ET_WARNING,
        "%N: \"%s\" is not a super-class of my class"
    ),
    error_def(
        NAME_badReturnValue,
        EF_BACKTRACE | ET_WARNING,
        "%N: Return of incompatible value: %O; return_type is %N"
    ),
    error_def(
        NAME_mustBeToReceiver, EF_BACKTRACE | ET_WARNING, "%O: Is not @receiver (= %O)"
    ),
    error_def(NAME_redefinedAssoc, 0, "%N: Object @%s already exists"),
    error_def(NAME_changedLoop, ET_IGNORED, "%N: Looping while forwarding changes"),
    error_def(NAME_badVectorUsage, 0, "%N: Arguments: any..., vector, [int]"),
    error_def(NAME_cannotExecute, EF_BACKTRACE | ET_WARNING, "%N: Cannot execute"),
    error_def(NAME_noFunction, EF_BACKTRACE | ET_WARNING, "%N: is not a function"),
    error_def(
        NAME_lastIsNoFunction,
        EF_BACKTRACE | ET_WARNING,
        "%N: Last statement of progn is not a function"
    ),
    error_def(NAME_evalFailed, ET_WARNING, "%N: Failed to evaluate"),
    error_def(NAME_unknownFunction, ET_WARNING, "%O: Unknown arithmetic function"),
    error_def(NAME_outOfIntRange, ET_WARNING, "%N: computed value is out of integer range"),
    error_def(NAME_divisionByZero, ET_WARNING, "%N: Division by zero"),
    error_def(NAME_initVariableFailed, ET_WARNING, "%N: Init failed for %O"),
    error_def(NAME_redeclaredVar, 0, "%N: Variable redeclared"),
    error_def(NAME_unlinkFailed, ET_WARNING, "%O: ->unlink failed"),
    error_def(
        NAME_negativeRefCountInCreate,
        ET_WARNING,
        "%IReference-count of %O drops below zero (while creating/freeing)"
    ),
    error_def(
        NAME_negativeRefCount,
        EF_BACKTRACE | ET_WARNING,
        "%IReference-count of %O drops below zero"
    ),
    error_def(NAME_stringTooLong, ET_FATAL, "%O: string too long (%d; max = 134217727)"),
    error_def(NAME_maxRecordSize, 0, "%O: max record-size is %d"),
    error_def(
        NAME_negativeCodeReferenceCount,
        ET_FATAL,
        "%O: Code reference-count drops below zero"
    ),
    error_def(
        NAME_cannotCreateInstances,
        EF_BACKTRACE | ET_WARNING,
        "%O: It is not allowed to create instances of this class"
    ),
    error_def(
        NAME_badCArgList,
        EF_BACKTRACE | ET_WARNING,
        "%O%s%s: Unterminated argument list on call from C?"
    ),
    # consistency-check (object)
    error_def(NAME_checkedObjects, ET_INFORM | EF_PRINT, "%IChecked %d objects"),
    error_def(NAME_noExtension, ET_WARNING | EF_PRINT, "%O: No attribute of extension %s"),
    error_def(NAME_noProperObject, ET_WARNING | EF_PRINT, "%O: Not a proper object"),
    error_def(NAME_creating, ET_WARNING | EF_PRINT, "%O: Creating flag set"),
    error_def(NAME_badSlotValue, ET_WARNING | EF_PRINT, "%O: Illegal value in slot %N: %s"),
    error_def(NAME_badElementValue, ET_WARNING | EF_PRINT, "%O: Illegal element %d: %s"),
    error_def(NAME_badKeyValue, ET_WARNING | EF_PRINT, "%O: Illegal key in %s --> %s"),
    error_def(NAME_badValueValue, ET_WARNING | EF_PRINT, "%O: Illegal value in %s --> %s"),
    error_def(
        NAME_freedSlotValue, ET_WARNING | EF_PRINT, "%O: Freed object in slot %N: %s"
    ),
    error_def(
        NAME_freedCellValue, ET_WARNING | EF_PRINT, "%O: Freed object in cell %d: %s"
    ),
    error_def(
        NAME_freedElementValue, ET_WARNING | EF_PRINT, "%O: Freed object in element %d: %s"
    ),
    error_def(NAME_freedKeyValue, ET_WARNING | EF_PRINT, "%O: Freed key in %s --> %s"),
    error_def(NAME_freedValueValue, ET_WARNING | EF_PRINT, "%O: Freed value in %s --> %s"),
    error_def(
        NAME_tooFewBuckets, ET_WARNING | EF_PRINT, "%O: %d elements in only %d buckets?"
    ),
    # Classes
    error_def(NAME_redeclaredReference, 0, "%O: Redeclared object reference: %N"),
    error_def(NAME_cannotChangeSuperClass, 0, "%N: Cannot change super-class"),
    error_def(NAME_notClassType, 0, "%N: Is not of <-kind class"),
    error_def(NAME_cannotRefineVariable, 0, "%N: Cannot refine variable %s"),
    error_def(NAME_hasInstances, 0, "%N: Class already has instances"),
    error_def(NAME_hasSubClasses, 0, "%N: Class already has subclasses"),
    error_def(NAME_noVariable, 0, "%O: Unknown variable: %s"),
    error_def(NAME_classHasVariable, 0, "%N: Class already defines variable %s"),
    # Errors
    error_def(NAME_unknownError, 0, "%N: Unknown error: %s"),
    # Host
    error_def(NAME_noCallBack, 0, "%N: Host does not support call-back"),
    # Images
    error_def(NAME_pixelMismatch, 0, "%O: Incompatible pixel-type: %O"),
    # Colours
    error_def(
        NAME_cyclicThemeColour,
        ET_WARNING | EF_PRINT,
        "%N: Cyclic theme colour definition (using grey50)"
    ),
    error_def(
        NAME_noNamedColour, ET_WARNING | EF_PRINT, "%N: Unknown colour %s (using grey50)"
    ),
    # Miscellaneous
    error_def(NAME_readOnly, 0, "%N: Read only"),
    error_def(NAME_stackEmpty, 0, "%N: Stack empty: %s"),
    error_def(NAME_alreadyPartOf, 0, "%N: %s is already part of %s"),
    error_def(NAME_tooManyArguments, 0, "%N: Too many arguments"),
    error_def(NAME_nameAlreadyExists, 0, "%N: Name already exists"),
    error_def(NAME_cannotConstraintSelf, 0, "%N: Cannot contraint object to itself"),
    error_def(NAME_syntaxError, EF_REPORT, "%N: Syntax error: %s"),
    error_def(NAME_sourceError, EF_REPORT, "%I%N:%d: %s"),
    error_def(NAME_needImageAndHotSpot, 0, "%N: Style image needs <-image and <-hot_spot"),
    error_def(NAME_noFetchFunction, 0, "%N: text %s does not return <-fetch_function"),
    error_def(NAME_noChangeAfterOpen, 0, "%O: Cannot change after ->open"),
    error_def(NAME_notOpen, 0, "%O: Not opened"),
    error_def(NAME_noButtonEvent, 0, "%O: Is not a button-related event"),
    error_def(NAME_noEvent, 0, "%O: No event named %s"),
    error_def(NAME_signal, ET_FATAL, "%O: Signal trapped: %s"),
    error_def(
        NAME_noCharacter,
        ET_WARNING | EF_REPORT,
        "%O: No character and @event is not printable"
    ),
    error_def(NAME_noKeyBinding, 0, "%O: No key_binding named %s"),
    error_def(
        NAME_noArgument,
        ET_WARNING | EF_REPORT,
        "%N: Cannot construct %d-th argument for %N"
    ),
    error_def(NAME_noRegexRegister, ET_WARNING | EF_REPORT, "%N: No register \\%d"),
    error_def(NAME_noPrintName, 0, "%O: Cannot generate printable name"),
    error_def(NAME_failedToClone, 0, "%O: Failed to <-clone"),
    error_def(NAME_intRange, 0, "%O: Integer value out of range"),
    error_def(NAME_noMember, 0, "%O: No member %O"),
    error_def(
        NAME_notSupportedForChar16, 0, "%O: operation not supported on 16-bit strings"
    ),
    error_def(NAME_runtimeVersion, 0, "%N: operation not supported in runtime system"),
    error_def(NAME_notInitialised, 0, "%O: Object is not initialised"),
    error_def(NAME_unknownEncoding, 0, "%O: Unknown encoding: %s"),
    # Tables/layout management
    error_def(NAME_spannedRow, 0, "%O: Table contains row-spanned cell %O in sort range"),
    error_def(NAME_noChangeLayoutInterface, 0, "%O: cannot change layout-interface"),
    error_def(NAME_SDL_Error, 0, "%O: SDL Error: %N")
]

# PORT: error.c initErrorDatabase
@pce function initErrorDatabase(db::HashTable)::Nothing
    for err in errors
        kind = err.flags & ET_MASK
        if kind == ET_ERROR
            k = NAME_error
        elseif kind == ET_WARNING
            k = NAME_warning
        elseif kind == ET_STATUS
            k = NAME_status
        elseif kind == ET_INFORM
            k = NAME_inform
        elseif kind == ET_FATAL
            k = NAME_fatal
        elseif kind == ET_IGNORED
            k = NAME_ignored
        else
            @pceassert false
            k = NIL
        end

        feedback = err.flags & EF_MASK
        if feedback == EF_THROW
            f = NAME_throw
        elseif feedback == EF_REPORT
            f = NAME_report
        elseif feedback == EF_PRINT
            f = NAME_print
        elseif feedback == EF_BACKTRACE
            f = NAME_backtrace
        else
            @pceassert false
            f = NIL
        end

        newObject(GD.ClassError, err.id, CtoString(err.format), k, f)
    end
end

# ── C interface ─────────────────────────────────────────────────────────────

# PORT: error.c _errorPce
# DIVERGES: `id` is any object, as in `getConvertError`.
@pce function _errorPce(obj::PceAny, id::PceAny, args::Tuple)::Nothing
    td = TheThreadData()

    e = getConvertError(GD.ClassError, id)
    if e !== nothing
        rargc = Ref(0)
        argv = Vector{PceAny}(nothing, VA_PCE_MAX_ARGS + 1)

        if e.kind == NAME_ignored
            return nothing
        end

        argv[1] = e
        fm = String(codeunits(strName(e.format))[3:end])    # skip '%N: ': two bytes
        if !writef_arguments(fm, args, rargc, view(argv, 2:length(argv)))
            rargc[] = 0
        end
        argc = rargc[] + 1         # e, arg-1, arg-2, ...

        for i in 1:argc
            if !validPceDatum(argv[i])
                argv[i] = CtoName("<Bad argument>")
            end
        end

        if GD.inBoot
            goal = td.current_goal
            if goal !== nothing
                goal.flags |= PCE_GF_EXCEPTION
            end

            Cprintf("[PCE BOOT ERROR: ")
            # DIVERGES: writef gets the arguments themselves; C's call passes a count and a pointer, which are no `Any` here
            writef(strName(e.format), view(argv, 2:argc)...)
            Cprintf("\n\tin: ")
            pceWriteErrorGoal()
            Cprintf("]\n")
            hostAction(HOST_RECOVER_FROM_FATAL_ERROR)
            hostAction(HOST_HALT)
            exit(1)
        else
            if !(isProperObject(obj) && isProperObject(classOfObject(obj)))
                Cprintf("->error on non-object %s\n", pp(obj))
                obj = instance(CtoString(pp(obj)))
            end

            sendv(obj, isFunction(obj) ? NAME_Error : NAME_error, argc, argv)
            if e.kind == NAME_fatal
                pceBackTrace(nothing, 20)

                Cprintf("Host stack:\n")
                hostAction(HOST_BACKTRACE, 5)

                hostAction(HOST_RECOVER_FROM_FATAL_ERROR)
                hostAction(HOST_HALT)
                exit(1)
            end
        end
    else                           # undefined error
        goal = td.current_goal
        if goal !== nothing
            goal.flags |= PCE_GF_EXCEPTION
        end

        if GD.inBoot
            sysPce("Unknown error at boot: %s", strName(id))
        else
            errorPce(obj, NAME_unknownError, id)
        end
    end
end

# PORT: error.c errorPce
Base.@constprop :none Base.@nospecializeinfer function errorPce(
    @nospecialize(obj), @nospecialize(id), @nospecialize(args...)
)::status
    _errorPce(obj, id, args)

    return FAIL
end

# PORT: error.c errorTypeMismatch
"Utility routine to report type-mismatch on implementation objects."
@pce function errorTypeMismatch(
    rec::PceAny, impl::PceAny, arg::Int, type::PceType, val::PceAny
)::status
    argname = NIL

    if instanceOfObject(impl, GD.ClassMethod)
        m = PceMethod(impl)

        argtype = (m.types.elements::Vector{PceAny})[arg]
    elseif instanceOfObject(impl, GD.ClassObjOfVariable)
        v = Variable(impl)
        argtype = v.type
        argname = v.name
    else
        argtype = type
    end

    if isNil(argname)
        if instanceOfObject(argtype, GD.ClassType)
            argname = PceType(argtype).argument_name
        end
        if isNil(argname)
            argname = CtoName("?")
        end
    end

    return errorPce(
        impl, NAME_argumentType, toInt(arg), argname, getNameType(type), val
    )
end
