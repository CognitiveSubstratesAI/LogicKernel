# UPSTREAM: swipl-devel packages/xpce/src/h/lang.h @ 5d3ebfc0075c
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
# allow-new-artifact: packages/xpce C port (Phase 1)

# PORT: lang.h operator as Operator
@NewClass struct Operator
    name::Name                     # Name of the operator
    priority::PceInt               # Own priority
    left_priority::PceInt          # Allowed priority left
    right_priority::PceInt         # Allowed priority rigth
end
