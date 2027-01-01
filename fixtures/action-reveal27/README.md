# Partially clipped action reveal

Run `scripts/action-reveal27.sh <Blood 0.0.27 pin>` on arm64 Mac. This focused
direct View witness uses the ordinary native shared input profile. It selects
an already admitted, partially visible button with Tab in a vertical scroll
container. It requires full containment before keyboard activation. The
visible-action and wholly-clipped negative controls must not scroll or acquire
a hidden action.

The existing field reveal geometry and confirmed tab sequence are the intended
authority. Do not admit new wholly clipped action targets as part of this
witness. No app-owned scroll offsets, synthetic hits or extra traversal order
are used.
