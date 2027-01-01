#include "x11_global_dpi.h"
#include <assert.h>
#include <stdio.h>

static void write_number(uint8_t *p, unsigned n, bool msb, uint32_t x) {
    for (unsigned i = 0; i < n; ++i) {
        p[msb ? n - 1u - i : i] = (uint8_t)x;
        x >>= 8;
    }
}

int main(void) {
    for (unsigned order = 0; order < 2; ++order) {
        bool msb = order != 0;
        uint8_t buf[52] = {0};
        buf[0] = (uint8_t)order;
        write_number(buf + 8, 4, msb, 2);
        write_number(buf + 14, 2, msb, 7);
        memcpy(buf + 16, "Xft/DPI", 7);
        write_number(buf + 28, 4, msb, 144u*1024u);
        buf[32] = 1;
        write_number(buf + 34, 2, msb, 1);
        buf[36] = 'x';
        write_number(buf + 44, 4, msb, 3);
        assert(x11_settings_density(buf, sizeof(buf)) == 1.5f);
        for (size_t i = 0; i < sizeof(buf); ++i) assert(x11_settings_density(buf, i) == 0.0f);
        buf[32] = 2;
        assert(x11_settings_density(buf, sizeof(buf)) == 1.5f);
        buf[32] = 1;
        write_number(buf + 44, 4, msb, UINT32_MAX);
        assert(x11_settings_density(buf, sizeof(buf)) == 0.0f);
        buf[32] = 3;
        assert(x11_settings_density(buf, sizeof(buf)) == 0.0f);
        buf[32] = 2;
        write_number(buf + 28, 4, msb, UINT32_MAX);
        assert(x11_settings_density(buf, sizeof(buf)) == 0.0f);
        buf[0] = 2;
        assert(x11_settings_density(buf, sizeof(buf)) == 0.0f);
    }
#define READ(s) x11_resources_density((const uint8_t *)(s), sizeof(s)-1)
    assert(READ("! Xft.dpi: 288\n Xft.dpi :\t120.0\r\n") == 1.25f);
    assert(READ("Xft.dpi: 96\nXft.dpi: 168") == 1.75f);
    assert(READ("Xft.dpi: 120.5") == (float)(120.5/96.0));
    assert(READ("foo.Xft.dpi: 144") == 0.0f);
    assert(READ("Xft.dpi: 120px") == 0.0f);
    assert(READ("Xft.dpi: 120\0x") == 0.0f);
    assert(READ("Xft.dpi: 999999999999") == 0.0f);
    assert(READ("Xft.dpi: 0") == 0.0f);
    assert(READ("Xft.dpi: NaN") == 0.0f);
    assert(x11_resources_density((const uint8_t *)"", 65537) == 0.0f);
    puts("PASS XSETTINGS endian, truncation, lengths, types, decimal Xresources, bounds");
}
