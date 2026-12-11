# Unit of Measure Foundation (1.2 Dev3)

Fixed dimension catalog: EA, KG/G, M/CM/MM, L/ML, H/MIN/S. Conversion is a reduced rational number, no floating point. Inputs are decimal integer strings: numerator 0..10^12 and denominator 1..10^9. Maximum intermediate numerator is 3.6*10^15 and denominator 3.6*10^12. Negative quantities and cross-dimensional conversions are rejected. Factors are exact within each dimension, not comparable across dimensions.

GET /api/v1/units and POST /api/v1/units/convert require tenant-wide pim.units.read and an enabled PIM module. POST body: {"from":"KG","to":"G","numerator":"3","denominator":"2"}; result {"numerator":"1500","denominator":"1"}. No database changes. Existing product base-unit constraints remain unchanged. No packaging, custom unit registry, rounding rules or product-specific conversions yet. D unit and HTTP tests require the build/runtime environment; do not treat portable regression tests as D validation.
