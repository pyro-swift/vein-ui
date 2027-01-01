# Preferred fit in the browser

The [paired Web authority replay](../modal-authority-web27/README.md)
binds the existing `autofit-preferred27/model.blood` and `plan.blood`
directly to the measured preview. Its ordinary native fixture retains the
previous fixed outer row; the browser fixture selects a Fill outer row so
that the existing weighted pane receives actual local offers as its
surface resizes. No View reads a viewport or estimates another layout.

With explicitly supplied preferred track width 200 and hard minimum 0,
actual ResizeObserver widths 174 → 948 → 1254 → 174 produce local offers
100 → 616 → 820 → 100. The two hosts and two renderer paths all produced:

| Offer | Columns | Assigned equal track |
|---|---:|---:|
| 100 | 1 | 100 |
| 616 | 3 | 202.667 |
| 820 | 4 | 202 |
| 100 | 1 | 100 |

The assigned width and position are checked independently from the
browser DOMRect, which may quantize CSS lengths by 1/64 pixel (the
616-point case reported width 202.65625). Both geometry and containment
are checked, including the final partially filled row. The selected action
retains focus across real resize; a fresh inside hit increments once. At
100 points, an actual composited green inside pixel is present while
the pixel and pointer 4 points outside the assigned room are absent.

A separate measured case observes actual 13-point regular and medium font
widths of 142.390625 and 145.619461 and derives the preferred width 162
from the shared declaration's 16 points of horizontal inset. The 100-point
offer contains the single undersized track. No measured preference is
inferred from the explicit 200-point case. The separate hard-minimum
control still assigns 200 points to its action, paints and admits the
outside pointer, as intended. A deliberately authored hard floor is not
silently changed by the new opt-in.
