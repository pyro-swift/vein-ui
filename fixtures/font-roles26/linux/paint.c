// Test-only access to the actual FreeType face cached by the painter.
#include "text_linux.c"

FT_Face paint_face(UiText *t, uint8_t slot, uint16_t size) {
    SizedFont *f = get_font(t, slot, size);
    return f ? f->ft : NULL;
}

unsigned paint_missing(UiText *t, uint8_t slot, const uint8_t *s, unsigned len) {
    SizedFont *fb = get_font(t, FALLBACK_SLOT, 18 * 64);
    SizedFont *f = get_font(t, slot, 18 * 64);
    float width;
    const Shaped *glyphs;
    unsigned n = shape(t, f, fb == f ? NULL : fb, s, len, &width, &glyphs);
    if (!n || !(width > 0)) abort();
    unsigned missing = 0;
    for (unsigned i=0;i<n;++i) missing += glyphs[i].gid == 0;
    return missing;
}
