# UPSTREAM: swipl-devel packages/xpce/src/gra/format.c @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: format.c initialiseFormat
@pce function initialiseFormat(
    l::Format, direction::Name, width::PceInt, columns::BoolObj
)::status
    @assign l direction (isDefault(direction) ? NAME_horizontal : direction)
    @assign l width (isDefault(width) ? ONE : width)
    @assign l columns (isDefault(columns) ? ON : columns)
    @assign l column_sep toInt(10)
    @assign l row_sep toInt(10)
    @assign l adjustment NIL

    return SUCCEED
end

# PORT: format.c makeClassFormat
@pce function makeClassFormat(class::Class)::status
    sourceClass(class, SendFunc(makeClassFormat), @__FILE__)

    localClass(
        class, NAME_direction, NAME_orientation, "{horizontal,vertical}", NAME_both,
        "horizontal (rows) or vertical (columns)"
    )
    localClass(
        class, NAME_width, NAME_dimension, "int", NAME_both,
        "Width in columns/rows or pixels"
    )
    localClass(class, NAME_columns, NAME_table, "bool", NAME_both, "Use columns/rows")
    localClass(
        class, NAME_columnSep, NAME_table, "int", NAME_both, "Distance between columns/rows"
    )
    localClass(
        class, NAME_rowSep, NAME_table, "int", NAME_both, "Distance between rows/columns"
    )
    localClass(
        class, NAME_adjustment, NAME_table, "vector*", NAME_both,
        "left,center,right alignment"
    )

    termClass(class, "format", 3, NAME_direction, NAME_width, NAME_columns)

    sendMethod(
        class, NAME_initialise, DEFAULT, 3,
        "orientation=[{horizontal,vertical}]",
        "width=[1..]", "columns=[bool]",
        "Create from direction, width and columns",
        SendFunc(initialiseFormat)
    )

    return SUCCEED
end
