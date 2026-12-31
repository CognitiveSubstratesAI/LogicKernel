# UPSTREAM: swipl-devel packages/xpce/src/h/layout.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1998-2011, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: layout.h _table_cell_dimensions as table_cell_dimensions
mutable struct table_cell_dimensions
    x::Int                         # X-location
    y::Int                         # Y-location
    w::Int                         # Width of the cell (outer)
    h::Int
    rx::Int
    ry::Int
    px::Int                        # H-padding
    py::Int                        # V-padding
end
table_cell_dimensions() = table_cell_dimensions(0, 0, 0, 0, 0, 0, 0, 0)

# PORT: layout.h ABSTRACT_LAYOUT_MANAGER
@ABSTRACT struct ABSTRACT_LAYOUT_MANAGER
    device::Device                 # Device managed
    request_compute::PceAny        # Layout needs recomputed?
end

# PORT: layout.h ABSTRACT_LAYOUT_INTERFACE
@ABSTRACT struct ABSTRACT_LAYOUT_INTERFACE
    layout_manager::LayoutManager  # The layout manager
    image::Graphical               # Graphical managed
end

# PORT: layout.h layout_manager as LayoutManager
@NewClass struct LayoutManager
    ABSTRACT_LAYOUT_MANAGER
end

# PORT: layout.h layout_interface as LayoutInterface
@NewClass struct LayoutInterface
    ABSTRACT_LAYOUT_INTERFACE
end

# PORT: layout.h table as Table
@NewClass struct Table
    ABSTRACT_LAYOUT_MANAGER
    rows::PceVector                # Vector of holding the rows
    columns::PceVector             # Vector holding column info
    border::PceInt                 # border around cells
    frame::Name                    # Parts of the frame painted
    rules::Name                    # Which rules are painted
    cell_padding::Size             # default padding around cells
    cell_spacing::Size             # Space between cells
    current::Point                 # Current X-Y location
    width::PceInt                  # Total width (or @default)
    area::Area                     # Total occupied area
    changed::BoolObj               # layout-changing action
end

# PORT: layout.h table_cell as TableCell
@NewClass struct TableCell
    ABSTRACT_LAYOUT_INTERFACE
    column::PceInt                 # X-location in table
    row::PceInt                    # Y-location in table
    halign::Name                   # left, right, center, ref, stretch
    valign::Name                   # top, bottom, center, ref, stretch
    hrubber::Rubber                # Horizonal stretchability
    vrubber::Rubber                # Vertical stretchability
    col_span::PceInt               # number of columns spanned
    row_span::PceInt               # number of rows spanned
    cell_padding::Size             # Padding for this cell (default)
    selected::BoolObj              # Cell is selected
    background::PceAny             # Background colour in
    note_mark::Image               # Mark for (foot-) notes
end

# PORT: layout.h ABSTRACT_TABLE_SLICE
@ABSTRACT struct ABSTRACT_TABLE_SLICE
    ABSTRACT_VECTOR
    table::Table                   # Table I belong to
    background::PceAny             # Background colour in
    selected::BoolObj              # Default <-selected of cells
    alignment::Name                # halign,valign
    end_group::BoolObj             # Slice ends a (row/column) group
    name::Name                     # Name of the slice
    index::PceInt                  # nth row/column
    fixed::BoolObj                 # Width/reference is fixed
    width::PceInt                  # width/height of the row/column
    reference::PceInt              # position of reference-aligned
    position::PceInt               # Offset of row/column
    rubber::Rubber                 # Stretch/Shrinkability
    displayed::BoolObj             # @off: slice is hidden
end

# PORT: layout.h table_slice as TableSlice
@NewClass struct TableSlice
    ABSTRACT_TABLE_SLICE
end

# PORT: layout.h table_row as TableRow
@NewClass struct TableRow
    ABSTRACT_TABLE_SLICE
end

# PORT: layout.h table_column as TableColumn
@NewClass struct TableColumn
    ABSTRACT_TABLE_SLICE
end
