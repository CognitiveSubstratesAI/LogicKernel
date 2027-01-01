# UPSTREAM: swipl-devel packages/xpce/src/box/boxes.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1999-2011, University of Amsterdam
# COPYRIGHT: All rights reserved.
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: boxes.c boxdefs
const boxdefs = [
    class_definition(
        NAME_rubber, NAME_object, SendFunc(@later makeClassRubber), :ClassRubber,
        "Ease to get bigger or smaller"
    ),
    class_definition(
        NAME_hbox, NAME_object, SendFunc(@later makeClassHBox), :ClassHBox,
        "Typesetting: horizontal box"
    ),
    class_definition(
        NAME_tbox, NAME_hbox, SendFunc(@later makeClassTBox), :ClassTBox,
        "Typesetting: horizontal box holding text"
    ),
    class_definition(
        NAME_grbox, NAME_hbox, SendFunc(@later makeClassGrBox), :ClassGrBox,
        "Typesetting: horizontal box holding graphical"
    ),
    class_definition(
        NAME_parbox, NAME_device, SendFunc(@later makeClassParBox), :ClassParBox,
        "Typesetting: paragraph"
    ),
    class_definition(
        NAME_lbox, NAME_device, SendFunc(@later makeClassLBox), :ClassLBox,
        "Typesetting: list-box"
    )
]

# PORT: boxes.c initBoxes
@pce function initBoxes()::Nothing
    defineClasses(boxdefs)
end
