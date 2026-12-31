"""Shop, infirmary and patisserie surface finishes."""

from craft import mat

yellow = mat(
    "Ward • yellow coverlet", "e5b74a", 0.76, grain=92, other="f9d884", bump=0.0004
)
curtain = mat(
    "Ward • pleated linen", "71b76a", 0.85, grain=143, other="aacf8b", bump=0.0003
)
enamel = mat("Pantry • enamel", "588454", 0.37, grain=51, other="6c9963", bump=0.00009)
copper = mat(
    "Pantry • hammered copper",
    "c4793f",
    0.32,
    0.68,
    grain=148,
    other="df9756",
    bump=0.00011,
)
crust = mat(
    "Pantry • golden crust", "b95c18", 0.63, grain=38, other="ffcd71", bump=0.0008
)
cherry = mat("Pantry • cherry glaze", "b91231", 0.19)
tile = mat(
    "Pantry • saffron tiles",
    "dea542",
    0.33,
    grain=15,
    other="f7cd7a",
    coursing=(0.24, 0.132, "f7e9d0", 0.003, 0.5),
)
syrup = mat("Pantry • dark ganache", "4b2619", 0.2)
caramel = mat(
    "Pantry • marbled toffee", "945332", 0.33, grain=26, other="d89a53", bump=0.00036
)
panel = mat("Ward • vitreous enamel", "c2d0d8", 0.3, 0.21)
