# UPSTREAM: swipl-devel packages/xpce/src/ker/declarations.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# ── CLASSES ─────────────────────────────────────────────────────────────────

# PORT: declarations.c classdefs
"The built-in classes: name, super-class, the function that makes the class, its variable in `GD` and the summary."
const classdefs = class_definition[
    class_definition(
        NAME_and, NAME_code, SendFunc(@later makeClassAnd), :ClassAnd,
        "Logical connective: and"
    ),
    class_definition(
        NAME_arc, NAME_joint, SendFunc(@later makeClassArc), :ClassArc,
        "Ellipse part (pie-slice)"
    ),
    class_definition(
        NAME_area, NAME_object, SendFunc(@later makeClassArea), :ClassArea,
        "Rectangular set of pixels"
    ),
    class_definition(
        NAME_application, NAME_visual, SendFunc(@later makeClassApplication),
        :ClassApplication,
        "Collection of frames"
    ),
    class_definition(
        NAME_arrow, NAME_graphical, SendFunc(@later makeClassArrow), :ClassArrow,
        "Arrow head (normally for joints)"
    ),
    class_definition(
        NAME_assign, NAME_code, SendFunc(@later makeClassAssign), :ClassAssign,
        "Assignment statement for a var"
    ),
    class_definition(
        NAME_attribute, NAME_programObject, SendFunc(@later makeClassAttribute),
        :ClassAttribute,
        "Name-value pair for sheet or object"
    ),
    class_definition(
        NAME_behaviour, NAME_programObject, SendFunc(@later makeClassBehaviour),
        :ClassBehaviour,
        "Methods, variables and attributes"
    ),
    class_definition(
        NAME_binaryCondition, NAME_code, SendFunc(@later makeClassBinaryCondition),
        :ClassBinaryCondition,
        "Arithmetic binary conditional expression"
    ),
    class_definition(
        NAME_binaryExpression, NAME_function, SendFunc(@later makeClassBinaryExpression),
        :ClassBinaryExpression,
        "Binary arithmetic expression"
    ),
    class_definition(
        NAME_bitmap, NAME_graphical, SendFunc(@later makeClassBitmap), :ClassBitmap,
        "2-dimensional map of (coloured) pixels"
    ),
    class_definition(
        NAME_block, NAME_and, SendFunc(@later makeClassBlock), :ClassBlock,
        "Sequence with local variables"
    ),
    class_definition(
        NAME_bool, NAME_constant, SendFunc(@later makeClassBool), :ClassBool,
        "Boolean constant"
    ),
    class_definition(
        NAME_box, NAME_graphical, SendFunc(@later makeClassBox), :ClassBox,
        "Rectangle with rounded corners and shadow"
    ),
    class_definition(
        NAME_browser, NAME_window, SendFunc(@later makeClassBrowser), :ClassBrowser,
        "Window version of list_browser"
    ),
    class_definition(
        NAME_browserSelectGesture, NAME_gesture,
        SendFunc(@later makeClassBrowserSelectGesture), :ClassBrowserSelectGesture,
        "Selection management of a (list-)browser"
    ),
    class_definition(
        NAME_button, NAME_dialogItem, SendFunc(@later makeClassButton), :ClassButton,
        "Push button to invoke a command"
    ),
    class_definition(
        NAME_classVariable, NAME_behaviour, SendFunc(@later makeClassClassVariable),
        :ClassClassVariable,
        "Class variables (defaults)"
    ),
    class_definition(
        NAME_chain, NAME_object, SendFunc(@later makeClassChain), :ClassChain,
        "Single linked list of objects"
    ),
    class_definition(
        NAME_chainTable, NAME_hashTable, SendFunc(@later makeClassChainTable),
        :ClassChainTable,
        "Association with multiple values"
    ),
    class_definition(
        NAME_charArray, NAME_object, SendFunc(@later makeClassCharArray), :ClassCharArray,
        "Array of characters"
    ),
    class_definition(
        NAME_circle, NAME_graphical, SendFunc(@later makeClassCircle), :ClassCircle,
        "Circle"
    ),
    class_definition(
        NAME_class, NAME_programObject, SendFunc(@later makeClassClass), :ClassClass,
        "Represent classes"
    ),
    class_definition(
        NAME_clickGesture, NAME_gesture, SendFunc(@later makeClassClickGesture),
        :ClassClickGesture,
        "Gesture to handle a click"
    ),
    class_definition(
        NAME_code, NAME_programObject, SendFunc(@later makeClassCode), :ClassCode,
        "Activation of code objects"
    ),
    class_definition(
        NAME_codeVector, NAME_vector, SendFunc(@later makeClassCodeVector),
        :ClassCodeVector,
        "Argument vector"
    ),
    class_definition(
        NAME_colour, NAME_object, SendFunc(@later makeClassColour), :ClassColour,
        "Colour (RGB) definition"
    ),
    class_definition(
        NAME_themeColour, NAME_colour, SendFunc(@later makeClassThemeColour),
        :ClassThemeColour,
        "Colour whose value follows the theme"
    ),
    class_definition(
        NAME_connectGesture, NAME_gesture, SendFunc(@later makeClassConnectGesture),
        :ClassConnectGesture,
        "Gesture to connect two objects by dragging"
    ),
    class_definition(
        NAME_connection, NAME_line, SendFunc(@later makeClassConnection), :ClassConnection,
        "Link between two graphicals"
    ),
    class_definition(
        NAME_constant, NAME_object, SendFunc(@later makeClassConstant), :ClassConstant,
        "Constant value"
    ),
    class_definition(
        NAME_constraint, NAME_object, SendFunc(@later makeClassConstraint),
        :ClassConstraint,
        "Binary constraint"
    ),
    class_definition(
        NAME_create, NAME_function, SendFunc(@later makeClassCreate), :ClassCreate,
        "Create instance of a class"
    ),
    class_definition(
        NAME_cursor, NAME_object, SendFunc(@later makeClassCursor), :ClassCursor,
        "Cursor for the pointer"
    ),
    class_definition(
        NAME_date, NAME_object, SendFunc(@later makeClassDate), :ClassDate,
        "Represent point in time"
    ),
    class_definition(
        NAME_device, NAME_graphical, SendFunc(@later makeClassDevice), :ClassDevice,
        "Collection of graphicals"
    ),
    class_definition(
        NAME_dialog, NAME_window, SendFunc(@later makeClassDialog), :ClassDialog,
        "Window with dialog_items"
    ),
    class_definition(
        NAME_dialogItem, NAME_graphical, SendFunc(@later makeClassDialogItem),
        :ClassDialogItem,
        "Item (menu) in a dialog window"
    ),
    class_definition(
        NAME_dialogGroup, NAME_device, SendFunc(@later makeClassDialogGroup),
        :ClassDialogGroup,
        "Group of dialog items"
    ),
    class_definition(
        NAME_dict, NAME_visual, SendFunc(@later makeClassDict), :ClassDict,
        "Dictionary of objects (also for browser)"
    ),
    class_definition(
        NAME_dictItem, NAME_visual, SendFunc(@later makeClassDictItem), :ClassDictItem,
        "Item (element) of a dictionary"
    ),
    class_definition(
        NAME_directory, NAME_object, SendFunc(@later makeClassDirectory), :ClassDirectory,
        "Unix directory"
    ),
    class_definition(
        NAME_display, NAME_visual, SendFunc(@later makeClassDisplay), :ClassDisplay,
        "Global management of display"
    ),
    class_definition(
        NAME_displayManager, NAME_visual, SendFunc(@later makeClassDisplayManager),
        :ClassDisplayManager,
        "Manager of available displays"
    ),
    class_definition(
        NAME_editor, NAME_device, SendFunc(@later makeClassEditor), :ClassEditor,
        "EMACS look-alike text editor"
    ),
    class_definition(
        NAME_elevation, NAME_object, SendFunc(@later makeClassElevation), :ClassElevation,
        "Description of an elevation"
    ),
    class_definition(
        NAME_shadow, NAME_object, SendFunc(@later makeClassShadow), :ClassShadow,
        "Description of a drop shadow"
    ),
    class_definition(
        NAME_ellipse, NAME_graphical, SendFunc(@later makeClassEllipse), :ClassEllipse,
        "Ellipse"
    ),
    class_definition(
        NAME_error, NAME_object, SendFunc(@later makeClassError), :ClassError,
        "Description of some (internal) problem"
    ),
    class_definition(
        NAME_inputDevice, NAME_object, SendFunc(@later makeClassInputDevice),
        :ClassInputDevice,
        "Device that generates events"
    ),
    class_definition(
        NAME_eventDetail, NAME_object, SendFunc(@later makeClassEventDetail),
        :ClassEventDetail,
        "Device specific data of an event"
    ),
    class_definition(
        NAME_gamepad, NAME_inputDevice, SendFunc(@later makeClassGamepad), :ClassGamepad,
        "Game controller"
    ),
    class_definition(
        NAME_keyboard, NAME_inputDevice, SendFunc(@later makeClassKeyboard), :ClassKeyboard,
        "The keyboard; can be polled"
    ),
    class_definition(
        NAME_sound, NAME_object, SendFunc(@later makeClassSound), :ClassSound,
        "Audio that can be played"
    ),
    class_definition(
        NAME_audioRecorder, NAME_object, SendFunc(@later makeClassAudioRecorder),
        :ClassAudioRecorder,
        "Record audio from the microphone"
    ),
    class_definition(
        NAME_audioStream, NAME_sourceSink, SendFunc(@later makeClassAudioStream),
        :ClassAudioStream,
        "Play audio while it is written"
    ),
    class_definition(
        NAME_animation, NAME_object, SendFunc(@later makeClassAnimation), :ClassAnimation,
        "Frames of an animated image"
    ),
    class_definition(
        NAME_camera, NAME_object, SendFunc(@later makeClassCamera), :ClassCamera,
        "Video from a camera as an image"
    ),
    class_definition(
        NAME_trayIcon, NAME_object, SendFunc(@later makeClassTrayIcon), :ClassTrayIcon,
        "Icon with a menu in the system tray"
    ),
    class_definition(
        NAME_sdlTexture, NAME_object, SendFunc(@later makeClassSdlTexture),
        :ClassSdlTexture,
        "Pixels the SDL renderer draws without Cairo"
    ),
    class_definition(
        NAME_video, NAME_sourceSink, SendFunc(@later makeClassVideo), :ClassVideo,
        "Play a video file"
    ),
    class_definition(
        NAME_videoWriter, NAME_object, SendFunc(@later makeClassVideoWriter),
        :ClassVideoWriter,
        "Write a video file"
    ),
    class_definition(
        NAME_sdlLayer, NAME_object, SendFunc(@later makeClassSdlLayer), :ClassSdlLayer,
        "Placement of an sdl_texture in an sdl_window"
    ),
    class_definition(
        NAME_sdlMesh, NAME_object, SendFunc(@later makeClassSdlMesh), :ClassSdlMesh,
        "Triangles drawn by the SDL renderer"
    ),
    class_definition(
        NAME_sdlCanvas, NAME_object, SendFunc(@later makeClassSdlCanvas), :ClassSdlCanvas,
        "Off-screen sdl_layer objects drawn into a texture"
    ),
    class_definition(
        NAME_dropData, NAME_eventDetail, SendFunc(@later makeClassDropData), :ClassDropData,
        "Data of a drop_* event"
    ),
    class_definition(
        NAME_wheelData, NAME_eventDetail, SendFunc(@later makeClassWheelData),
        :ClassWheelData,
        "Precise scroll data of a wheel event"
    ),
    class_definition(
        NAME_keyData, NAME_eventDetail, SendFunc(@later makeClassKeyData), :ClassKeyData,
        "Key of a key event and whether it repeats"
    ),
    class_definition(
        NAME_penState, NAME_eventDetail, SendFunc(@later makeClassPenState), :ClassPenState,
        "State of a pen: pressure, tilt, ..."
    ),
    class_definition(
        NAME_touchPoint, NAME_eventDetail, SendFunc(@later makeClassTouchPoint),
        :ClassTouchPoint,
        "Finger on a touch screen"
    ),
    class_definition(
        NAME_pinchData, NAME_eventDetail, SendFunc(@later makeClassPinchData),
        :ClassPinchData,
        "Scale of a pinch gesture"
    ),
    class_definition(
        NAME_gamepadInput, NAME_eventDetail, SendFunc(@later makeClassGamepadInput),
        :ClassGamepadInput,
        "Button or axis of a gamepad event"
    ),
    class_definition(
        NAME_event, NAME_object, SendFunc(@later makeClassEvent), :ClassEvent,
        "PCE's notion of a user event"
    ),
    class_definition(
        NAME_eventNode, NAME_object, SendFunc(@later makeClassEventNode), :ClassEventNode,
        "Node in event-type hierarchy"
    ),
    class_definition(
        NAME_eventTree, NAME_object, SendFunc(@later makeClassEventTree), :ClassEventTree,
        "Hierarchy of event types"
    ),
    class_definition(
        NAME_figure, NAME_device, SendFunc(@later makeClassFigure), :ClassFigure,
        "Collection of graphicals"
    ),
    class_definition(
        NAME_file, NAME_sourceSink, SendFunc(@later makeClassFile), :ClassFile,
        "Unix file"
    ),
    class_definition(
        NAME_font, NAME_object, SendFunc(@later makeClassFont), :ClassFont,
        "Text font"
    ),
    class_definition(
        NAME_themeFont, NAME_font, SendFunc(@later makeClassThemeFont), :ClassThemeFont,
        "Font whose value follows the theme"
    ),
    class_definition(
        NAME_format, NAME_object, SendFunc(@later makeClassFormat), :ClassFormat,
        "Table specification for device"
    ),
    class_definition(
        NAME_fragment, NAME_visual, SendFunc(@later makeClassFragment), :ClassFragment,
        "Fragment (range) of a text_buffer"
    ),
    class_definition(
        NAME_frame, NAME_visual, SendFunc(@later makeClassFrame), :ClassFrame,
        "Collection of tiled windows"
    ),
    class_definition(
        NAME_function, NAME_code, SendFunc(@later makeClassFunction), :ClassFunction,
        "Activation of function objects"
    ),
    class_definition(
        NAME_gesture, NAME_recogniser, SendFunc(@later makeClassGesture), :ClassGesture,
        "Handler for sequence down ... up"
    ),
    class_definition(
        NAME_getMethod, NAME_method, SendFunc(@later makeClassGetMethod), :ClassGetMethod,
        "Query status method"
    ),
    class_definition(
        NAME_graphical, NAME_visual, SendFunc(@later makeClassGraphical), :ClassGraphical,
        "Displayable graphical object"
    ),
    class_definition(
        NAME_gradient, NAME_object, SendFunc(@later makeClassGradient), :ClassGradient,
        "Linear or radial colour gradient"
    ),
    class_definition(
        NAME_handle, NAME_object, SendFunc(@later makeClassHandle), :ClassHandle,
        "Connection point on graphical"
    ),
    class_definition(
        NAME_handler, NAME_recogniser, SendFunc(@later makeClassHandler), :ClassHandler,
        "Map event to message"
    ),
    class_definition(
        NAME_handlerGroup, NAME_recogniser, SendFunc(@later makeClassHandlerGroup),
        :ClassHandlerGroup,
        "Collection of recognisers"
    ),
    class_definition(
        NAME_hashTable, NAME_object, SendFunc(@later makeClassHashTable), :ClassHashTable,
        "One-way association table"
    ),
    class_definition(
        NAME_host, NAME_object, SendFunc(@later makeClassHost), :ClassHost,
        "Host language (for communication)"
    ),
    class_definition(
        NAME_hostData, NAME_object, SendFunc(@later makeClassHostData), :ClassHostData,
        "Handle to native data of the host language"
    ),
    class_definition(
        NAME_hostMethod, NAME_hostData, SendFunc(@later makeClassHostMethod),
        :ClassHostMethod,
        "Opaque handle to a host-implemented method"
    ),
    class_definition(
        NAME_hyper, NAME_programObject, SendFunc(@later makeClassHyper), :ClassHyper,
        "Named binary association (hyper link)"
    ),
    class_definition(
        NAME_chainHyper, NAME_hyper, SendFunc(@later makeClassChainHyper), :ClassChainHyper,
        "Binary dependency association"
    ),
    class_definition(
        NAME_identity, NAME_relation, SendFunc(@later makeClassIdentity), :ClassIdentity,
        "Identity between attributes"
    ),
    class_definition(
        NAME_if, NAME_code, SendFunc(@later makeClassIf), :ClassIf,
        "Conditional branch"
    ),
    class_definition(
        NAME_image, NAME_visual, SendFunc(@later makeClassImage), :ClassImage,
        "2-dimensional map of (coloured) pixels"
    ),
    class_definition(
        NAME_joint, NAME_graphical, SendFunc(@later makeClassJoint), :ClassJoint,
        "Various kinds of lines with arrows"
    ),
    class_definition(
        NAME_keyBinding, NAME_recogniser, SendFunc(@later makeClassKeyBinding),
        :ClassKeyBinding,
        "Parse keyboard events"
    ),
    class_definition(
        NAME_label, NAME_dialogItem, SendFunc(@later makeClassLabel), :ClassLabel,
        "Provide feedback in a dialog window"
    ),
    class_definition(
        NAME_line, NAME_joint, SendFunc(@later makeClassLine), :ClassLine,
        "Line segment"
    ),
    class_definition(
        NAME_link, NAME_object, SendFunc(@later makeClassLink), :ClassLink,
        "Generic part of a connection"
    ),
    class_definition(
        NAME_listBrowser, NAME_device, SendFunc(@later makeClassListBrowser),
        :ClassListBrowser,
        "Select object, visualisation of dict"
    ),
    class_definition(
        NAME_menu, NAME_dialogItem, SendFunc(@later makeClassMenu), :ClassMenu,
        "Dialog item for lists of options"
    ),
    class_definition(
        NAME_menuBar, NAME_dialogItem, SendFunc(@later makeClassMenuBar), :ClassMenuBar,
        "List of pulldown menus"
    ),
    class_definition(
        NAME_menuItem, NAME_visual, SendFunc(@later makeClassMenuItem), :ClassMenuItem,
        "Item in a menu or popup"
    ),
    class_definition(
        NAME_message, NAME_code, SendFunc(@later makeClassMessage), :ClassMessage,
        "Invoke a send method"
    ),
    class_definition(
        NAME_method, NAME_behaviour, SendFunc(@later makeClassMethod), :ClassMethod,
        "Mapping from selector to implementation"
    ),
    class_definition(
        NAME_modifier, NAME_object, SendFunc(@later makeClassModifier), :ClassModifier,
        "Condition on shift, control and meta-keys"
    ),
    class_definition(
        NAME_moveGesture, NAME_gesture, SendFunc(@later makeClassMoveGesture),
        :ClassMoveGesture,
        "Gesture to move an object by dragging"
    ),
    class_definition(
        NAME_editTextGesture, NAME_gesture, SendFunc(@later makeClassEditTextGesture),
        :ClassEditTextGesture,
        "Edit a text-object"
    ),
    class_definition(
        NAME_moveOutlineGesture, NAME_moveGesture,
        SendFunc(@later makeClassMoveOutlineGesture), :ClassMoveOutlineGesture,
        "Gesture to move an object by outline"
    ),
    class_definition(
        NAME_name, NAME_charArray, SendFunc(@later makeClassName), :ClassName,
        "Atom (unique representation of a string)"
    ),
    class_definition(
        NAME_node, NAME_visual, SendFunc(@later makeClassNode), :ClassNode,
        "Node in a tree"
    ),
    class_definition(
        NAME_not, NAME_code, SendFunc(@later makeClassNot), :ClassNot,
        "Logical connective: negation"
    ),
    class_definition(
        NAME_number, NAME_object, SendFunc(@later makeClassNumber), :ClassNumber,
        "Object version of integer"
    ),
    class_definition(
        NAME_object, NIL, SendFunc(@later makeClassObject), :ClassObject,
        "Root of inheritance tree"
    ),
    class_definition(
        NAME_operator, NAME_object, SendFunc(@later makeClassOperator), :ClassOperator,
        "Operator (see class parser)"
    ),
    class_definition(
        NAME_or, NAME_code, SendFunc(@later makeClassOr), :ClassOr,
        "Logical connective: or"
    ),
    class_definition(
        NAME_parser, NAME_object, SendFunc(@later makeClassParser), :ClassParser,
        "Parse input"
    ),
    class_definition(
        NAME_path, NAME_joint, SendFunc(@later makeClassPath), :ClassPath,
        "(Smooth) line through chain of points"
    ),
    class_definition(
        NAME_bezierCurve, NAME_joint, SendFunc(@later makeClassBezier), :ClassBezier,
        "Bezier curve"
    ),
    class_definition(
        NAME_pce, NAME_object, SendFunc(@later makeClassPce), :ClassPce,
        "Environment control"
    ),
    class_definition(
        NAME_pen, NAME_object, SendFunc(@later makeClassPen), :ClassPen,
        "Drawing pen"
    ),
    class_definition(
        NAME_picture, NAME_window, SendFunc(@later makeClassPicture), :ClassPicture,
        "Graphics window"
    ),
    class_definition(
        NAME_pixmap, NAME_image, SendFunc(@later makeClassPixmap), :ClassPixmap,
        "Coloured image"
    ),
    class_definition(
        NAME_canvas, NAME_graphical, SendFunc(@later makeClassCanvas), :ClassCanvas,
        "Graphical to draw on with Cairo-style operations"
    ),
    class_definition(
        NAME_markup, NAME_string, SendFunc(@later makeClassMarkup), :ClassMarkup,
        "String holding Pango markup"
    ),
    class_definition(
        NAME_markupText, NAME_graphical, SendFunc(@later makeClassMarkupText),
        :ClassMarkupText,
        "Text formatted using Pango markup"
    ),
    class_definition(
        NAME_strokeStyle, NAME_object, SendFunc(@later makeClassStrokeStyle),
        :ClassStrokeStyle,
        "How lines are drawn"
    ),
    class_definition(
        NAME_point, NAME_object, SendFunc(@later makeClassPoint), :ClassPoint,
        "Position in a two-dimensional space"
    ),
    class_definition(
        NAME_curvePoint, NAME_point, SendFunc(@later makeClassCurvePoint), :ClassCurvePoint,
        "Path point reached by a Bezier curve"
    ),
    class_definition(
        NAME_arcPoint, NAME_point, SendFunc(@later makeClassArcPoint), :ClassArcPoint,
        "Path point reached by an elliptical arc"
    ),
    class_definition(
        NAME_movePoint, NAME_point, SendFunc(@later makeClassMovePoint), :ClassMovePoint,
        "Path point that starts a sub-path"
    ),
    class_definition(
        NAME_popup, NAME_menu, SendFunc(@later makeClassPopup), :ClassPopup,
        "Popup menu"
    ),
    class_definition(
        NAME_popupGesture, NAME_gesture, SendFunc(@later makeClassPopupGesture),
        :ClassPopupGesture,
        "Gesture to display a popup menu"
    ),
    class_definition(
        NAME_process, NAME_stream, SendFunc(@later makeClassProcess), :ClassProcess,
        "Unix process"
    ),
    class_definition(
        NAME_progn, NAME_function, SendFunc(@later makeClassProgn), :ClassProgn,
        "Sequence (as function)"
    ),
    class_definition(
        NAME_programObject, NAME_object, SendFunc(@later makeClassProgramObject),
        :ClassProgramObject,
        "Object of PCE's program world"
    ),
    class_definition(
        NAME_quoteFunction, NAME_object, SendFunc(@later makeClassQuoteFunction),
        :ClassQuoteFunction,
        "Quote functions"
    ),
    class_definition(
        NAME_resource, NAME_sourceSink, SendFunc(@later makeClassRC), :ClassRC,
        "Resource data"
    ),
    class_definition(
        NAME_real, NAME_object, SendFunc(@later makeClassReal), :ClassReal,
        "Floating point number"
    ),
    class_definition(
        NAME_recogniser, NAME_object, SendFunc(@later makeClassRecogniser),
        :ClassRecogniser,
        "Mapping from event to message (action)"
    ),
    class_definition(
        NAME_regex, NAME_object, SendFunc(@later makeClassRegex), :ClassRegex,
        "Regular expression for string matching"
    ),
    class_definition(
        NAME_region, NAME_object, SendFunc(@later makeClassRegion), :ClassRegion,
        "Region of an area"
    ),
    class_definition(
        NAME_relation, NAME_object, SendFunc(@later makeClassRelation), :ClassRelation,
        "Superclass for all relations"
    ),
    class_definition(
        NAME_resizeGesture, NAME_gesture, SendFunc(@later makeClassResizeGesture),
        :ClassResizeGesture,
        "Gesture to resize by dragging"
    ),
    class_definition(
        NAME_resizeOutlineGesture, NAME_resizeGesture,
        SendFunc(@later makeClassResizeOutlineGesture), :ClassResizeOutlineGesture,
        "Gesture to resize an object by outline"
    ),
    class_definition(
        NAME_resizeTableSliceGesture, NAME_gesture,
        SendFunc(@later makeClassResizeTableSliceGesture), :ClassResizeTableSliceGesture,
        "Resize table rows/columns"
    ),
    class_definition(
        NAME_scrollBar, NAME_graphical, SendFunc(@later makeClassScrollBar),
        :ClassScrollBar,
        "Scroll windows, text or other objects"
    ),
    class_definition(
        NAME_sendMethod, NAME_method, SendFunc(@later makeClassSendMethod),
        :ClassSendMethod,
        "Manipulation method"
    ),
    class_definition(
        NAME_sheet, NAME_object, SendFunc(@later makeClassSheet), :ClassSheet,
        "Collection of attributes"
    ),
    class_definition(
        NAME_size, NAME_object, SendFunc(@later makeClassSize), :ClassSize,
        "Width and Height of a square area"
    ),
    class_definition(
        NAME_slider, NAME_dialogItem, SendFunc(@later makeClassSlider), :ClassSlider,
        "DialogItem to select from a numeric range"
    ),
    class_definition(
        NAME_boolItem, NAME_dialogItem, SendFunc(@later makeClassBoolItem), :ClassBoolItem,
        "DialogItem to switch a boolean value"
    ),
    # C: #if defined(HAVE_SOCKET) || defined(HAVE_WINSOCK), true on every platform the port runs on
    class_definition(
        NAME_socket, NAME_stream, SendFunc(@later makeClassSocket), :ClassSocket,
        "Unix socket"
    ),
    class_definition(
        NAME_sourceLocation, NAME_object, SendFunc(@later makeClassSourceLocation),
        :ClassSourceLocation,
        "Position in a sourcefile"
    ),
    class_definition(
        NAME_sourceSink, NAME_object, SendFunc(@later makeClassSourceSink),
        :ClassSourceSink,
        "Source or destination of data"
    ),
    class_definition(
        NAME_spatial, NAME_relation, SendFunc(@later makeClassSpatial), :ClassSpatial,
        "Spatial relation between grahicals"
    ),
    class_definition(
        NAME_stream, NAME_object, SendFunc(@later makeClassStream), :ClassStream,
        "(Unix) I/O stream"
    ),
    class_definition(
        NAME_string, NAME_charArray, SendFunc(@later makeClassString), :ClassString,
        "Modifyable version of char_array"
    ),
    class_definition(
        NAME_style, NAME_object, SendFunc(@later makeClassStyle), :ClassStyle,
        "Definition of character attributes"
    ),
    class_definition(
        NAME_syntaxTable, NAME_object, SendFunc(@later makeClassSyntaxTable),
        :ClassSyntaxTable,
        "Table of character types"
    ),
    class_definition(
        NAME_tab, NAME_dialogGroup, SendFunc(@later makeClassTab), :ClassTab,
        "Tab-sheet for tabbed dialog window"
    ),
    class_definition(
        NAME_labelBox, NAME_dialogGroup, SendFunc(@later makeClassLabelBox), :ClassLabelBox,
        "Labeled (compound) dialog item"
    ),
    class_definition(
        NAME_relationTable, NAME_object, SendFunc(@later makeClassAtable),
        :ClassRelationTable,
        "Simple relational database table"
    ),
    class_definition(
        NAME_tabStack, NAME_device, SendFunc(@later makeClassTabStack), :ClassTabStack,
        "Stack of tabbed control-windows"
    ),
    class_definition(
        NAME_text, NAME_graphical, SendFunc(@later makeClassText), :ClassText,
        "Draw text on graphical devices"
    ),
    class_definition(
        NAME_textBuffer, NAME_sourceSink, SendFunc(@later makeClassTextBuffer),
        :ClassTextBuffer,
        "Editable text with fragments"
    ),
    class_definition(
        NAME_textCursor, NAME_graphical, SendFunc(@later makeClassTextCursor),
        :ClassTextCursor,
        "Caret of an editor, text or terminal"
    ),
    class_definition(
        NAME_textImage, NAME_graphical, SendFunc(@later makeClassTextImage),
        :ClassTextImage,
        "(Re)display large text fields"
    ),
    class_definition(
        NAME_terminalImage, NAME_graphical, SendFunc(@later makeClassTerminalImage),
        :ClassTerminalImage,
        "Display text for a terminal"
    ),
    class_definition(
        NAME_terminalBlock, NAME_object, SendFunc(@later makeClassTerminalBlock),
        :ClassTerminalBlock,
        "Prompt, command and output of one command"
    ),
    class_definition(
        NAME_textItem, NAME_dialogItem, SendFunc(@later makeClassTextItem), :ClassTextItem,
        "Text entry field"
    ),
    class_definition(
        NAME_intItem, NAME_textItem, SendFunc(@later makeClassIntItem), :ClassIntItem,
        "Integer entry field"
    ),
    class_definition(
        NAME_textMargin, NAME_graphical, SendFunc(@later makeClassTextMargin),
        :ClassTextMargin,
        "Annotation margin for editors"
    ),
    class_definition(
        NAME_textChange, NAME_object, SendFunc(@later makeClassTextChange),
        :ClassTextChange,
        "text_buffer change information"
    ),
    class_definition(
        NAME_tile, NAME_object, SendFunc(@later makeClassTile), :ClassTile,
        "Manage non-overlapping areas"
    ),
    class_definition(
        NAME_timer, NAME_object, SendFunc(@later makeClassTimer), :ClassTimer,
        "Generate messages at intervals"
    ),
    class_definition(
        NAME_tokeniser, NAME_object, SendFunc(@later makeClassTokeniser), :ClassTokeniser,
        "Tokenise input"
    ),
    class_definition(
        NAME_transform, NAME_object, SendFunc(@later makeClassTransform), :ClassTransform,
        "2D affine transformation matrix"
    ),
    class_definition(
        NAME_tree, NAME_figure, SendFunc(@later makeClassTree), :ClassTree,
        "Hierarchy of graphicals"
    ),
    class_definition(
        NAME_tuple, NAME_object, SendFunc(@later makeClassTuple), :ClassTuple,
        "Pair of objects"
    ),
    class_definition(
        NAME_type, NAME_programObject, SendFunc(@later makeClassType), :ClassType,
        "Argument-type specifier"
    ),
    class_definition(
        NAME_unaryExpression, NAME_function, SendFunc(@later makeClassUnaryExpression),
        :ClassUnaryExpression,
        "Unary arithmetic function"
    ),
    class_definition(
        NAME_var, NAME_function, SendFunc(@later makeClassVar), :ClassVar,
        "Variable (as a function)"
    ),
    class_definition(
        NAME_variable, NAME_behaviour, SendFunc(@later makeClassVariable),
        :ClassObjOfVariable,
        "Instance- or local-variable"
    ),
    class_definition(
        NAME_vector, NAME_object, SendFunc(@later makeClassVector), :ClassVector,
        "Dynamic array of objects"
    ),
    class_definition(
        NAME_view, NAME_window, SendFunc(@later makeClassView), :ClassView,
        "Window version of an editor"
    ),
    class_definition(
        NAME_visual, NAME_object, SendFunc(@later makeClassVisual), :ClassVisual,
        "Superclass of everything that is visible"
    ),
    class_definition(
        NAME_when, NAME_function, SendFunc(@later makeClassWhen), :ClassWhen,
        "Conditional function"
    ),
    class_definition(
        NAME_while, NAME_code, SendFunc(@later makeClassWhile), :ClassWhile,
        "While-loop control structure"
    ),
    class_definition(
        NAME_window, NAME_device, SendFunc(@later makeClassWindow), :ClassWindow,
        "Scrollable device with its own coordinate system"
    ),
    class_definition(
        NAME_sdlWindow, NAME_window, SendFunc(@later makeClassSdlWindow), :ClassSdlWindow,
        "Window showing sdl_layer objects below its graphicals"
    ),
    class_definition(
        NAME_windowDecorator, NAME_window, SendFunc(@later makeClassWindowDecorator),
        :ClassWindowDecorator,
        "Attach scrollbars and label to a window"
    ),
    class_definition(
        NAME_layoutManager, NAME_object, SendFunc(@later makeClassLayoutManager),
        :ClassLayoutManager,
        "Manage layout of graphical objects"
    ),
    class_definition(
        NAME_layoutInterface, NAME_object, SendFunc(@later makeClassLayoutInterface),
        :ClassLayoutInterface,
        "Interface between graphical and layout_manager"
    ),
    class_definition(
        NAME_table, NAME_layoutManager, SendFunc(@later makeClassTable), :ClassTable,
        "Table layout of graphicals"
    ),
    class_definition(
        NAME_tableSlice, NAME_vector, SendFunc(@later makeClassTableSlice),
        :ClassTableSlice,
        "Row/column of a table"
    ),
    class_definition(
        NAME_tableRow, NAME_tableSlice, SendFunc(@later makeClassTableRow), :ClassTableRow,
        "Row of a table"
    ),
    class_definition(
        NAME_tableColumn, NAME_tableSlice, SendFunc(@later makeClassTableColumn),
        :ClassTableColumn,
        "Column of a table"
    ),
    class_definition(
        NAME_tableCell, NAME_layoutInterface, SendFunc(@later makeClassTableCell),
        :ClassTableCell,
        "Cell in a table"
    )
]

# PORT: declarations.c initClassDefs
"Declare the built-in classes: those of the table, then those named by an operator."
@pce function initClassDefs()::Nothing
    defineClasses(classdefs)

    GD.ClassTimes = defineClass(
        CtoName("*"), NAME_binaryExpression, CtoString("Multiplication expression"),
        SendFunc(@later makeClassTimes)
    )
    GD.ClassMinus = defineClass(
        CtoName("-"), NAME_binaryExpression, CtoString("Subtraction expression"),
        SendFunc(@later makeClassMinus)
    )
    GD.ClassPlus = defineClass(
        CtoName("+"), NAME_binaryExpression, CtoString("Addition expression"),
        SendFunc(@later makeClassPlus)
    )
    GD.ClassDivide = defineClass(
        CtoName("/"), NAME_binaryExpression, CtoString("Division expression"),
        SendFunc(@later makeClassDivide)
    )
    GD.ClassIntDivide = defineClass(
        CtoName("//"), NAME_binaryExpression, CtoString("Integer division expression"),
        SendFunc(@later makeClassIntDivide)
    )
    GD.ClassRound = defineClass(
        NAME_round, NAME_unaryExpression, CtoString("Round to the nearest integer"),
        SendFunc(@later makeClassRound)
    )
    GD.ClassFloor = defineClass(
        NAME_floor, NAME_unaryExpression, CtoString("Round down to an integer"),
        SendFunc(@later makeClassFloor)
    )
    GD.ClassBinding = defineClass(
        CtoName(":="), NAME_object, CtoString("Name-value pair for argument-list"),
        SendFunc(@later makeClassBinding)
    )
    GD.ClassLess = defineClass(
        CtoName("<"), NAME_binaryCondition, CtoString("Compare expressions on less-then"),
        SendFunc(@later makeClassLess)
    )
    GD.ClassEquation = defineClass(
        CtoName("="), NAME_binaryCondition, CtoString("Identity between two expressions"),
        SendFunc(@later makeClassEquation)
    )
    GD.ClassLessEqual = defineClass(
        CtoName("=<"), NAME_binaryCondition,
        CtoString("Compare expressions on less-or-equal"),
        SendFunc(@later makeClassLessEqual)
    )
    GD.ClassEqual = defineClass(
        CtoName("=="), NAME_code, CtoString("Test equivalence of arguments"),
        SendFunc(@later makeClassEqual)
    )
    GD.ClassGreater = defineClass(
        CtoName(">"), NAME_binaryCondition, CtoString("Test equivalence of arguments"),
        SendFunc(@later makeClassGreater)
    )
    GD.ClassGreaterEqual = defineClass(
        CtoName(">="), NAME_binaryCondition,
        CtoString("Compare expressions on greater-or-equal"),
        SendFunc(@later makeClassGreaterEqual)
    )
    GD.ClassObtain = defineClass(
        CtoName("?"), NAME_function, CtoString("Invoke a get method"),
        SendFunc(@later makeClassObtain)
    )
    GD.ClassNonEqual = defineClass(
        CtoName("\\=="), NAME_code, CtoString("Test non-equivalence of arguments"),
        SendFunc(@later makeClassNonEqual)
    )
    GD.ClassAssoc = defineClass(
        CtoName("@="), NAME_code, CtoString("Assign named reference to object"),
        SendFunc(@later makeClassAssoc)
    )

    initBoxes()

    numberTreeClass(GD.ClassObject, 0)
end

# ── TYPES ───────────────────────────────────────────────────────────────────

# PORT: declarations.c type_alias
struct type_alias
    alias::String                   # alias-name
    description::String             # syntax for the real thing
end

# PORT: declarations.c type_aliases
"C ends the table with a NULL row, Julia with its length."
const type_aliases = type_alias[
    type_alias("button_name", "{left,middle,right}"),
    type_alias("texture_name", "{none,dotted,dashed,dashdot,dashdotted,longdash}"),
    type_alias("geometry", "name")
]

# PORT: declarations.c initTypeAliases
@pce function initTypeAliases()::Nothing
    for alias in type_aliases
        defineType(alias.alias, alias.description)
    end
end
