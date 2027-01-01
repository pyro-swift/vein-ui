#define _POSIX_C_SOURCE 200809L
#include <assert.h>
#include "pkg/ui/linux/shell_linux.c"

static void submit(uint64_t handle, LinuxShell *s, uint64_t rev, uint32_t w, uint32_t h, uint32_t zoom) {
    UiLinuxHostIdentity id = {0};
    assert(ui_gpu_identity(s->gpu, &id) && id.surface_configured);
    uint32_t preference = s->wl_preferred_120;
    if (getenv("VEIN_DISPOSABLE_SWAY") && s->wl_preferred_seen) {
        assert(id.scale == (float)(preference*zoom) / 120000.0f);
        assert(shell_w16(s) == (w*16000 + zoom/2)/zoom);
        assert(shell_h16(s) == (h*16000 + zoom/2)/zoom);
        assert(s->wl_buffer_scale == 1 && s->wl_preferred_seen);
        assert(s->wl_destination_w == (int32_t)w && s->wl_destination_h == (int32_t)h);
        assert(id.pixel_w == (w*preference+60)/120);
        assert(id.pixel_h == (h*preference+60)/120);
    } else {
        assert(!getenv("VEIN_DISPOSABLE_SWAY") || rev == 1);
        assert(id.pixel_w == 606 && id.pixel_h == 410 && id.scale == 2);
        assert(s->wl_buffer_scale == 2 && !s->wl_preferred_seen);
    }
    uint64_t serial = blood_linux_receipt_arm_strict(handle, 7, rev);
    assert(serial);
    QuadInst q = {0};
    q.rect = (blood_f32x4){0, 0, (float)shell_w16(s)/16, (float)shell_h16(s)/16};
    q.fill = (blood_f16x4){0, 1, 0, 1};
    assert(present_scene(NULL, 0, NULL, 0, handle, &q, 1, NULL, 0, NULL, 0,
                         NULL, 0, NULL, 0, NULL, 0, 0, 0));
    UiLinuxReceipt r;
    assert(blood_linux_receipt_poll(handle, &r, 1) == 1);
    assert(r.submit_serial == serial && r.stamp_rev == rev && !r.presented_ns);
    assert(r.status == UI_LINUX_RECEIPT_SUBMITTED && r.layer_gen == id.layer_gen);
    assert(r.flags == UI_LINUX_RECEIPT_FLAG_SWAPCHAIN);
    assert(s->frame_cb && wayland_frame_ready(s));
    assert(wl_display_roundtrip(s->wl_dpy) >= 0 && !s->dead);
    printf("PASS rev=%llu preference=%u pixels=%ux%u layer=%llu frame callback\n",
           (unsigned long long)rev, preference, id.pixel_w, id.pixel_h, (unsigned long long)id.layer_gen);
}

// Feed actual listener callbacks with a fixed surface point. A Wayland
// button has no coordinates, and zoom need not cause a motion event.
static void stationary_click(LinuxShell *s, uint32_t zoom, unsigned step) {
    HostEvent events[64];
    while (drain_inbox(s, events, 64)) {}
    const double x = 299.75, y = 205.25;
    if (step == 0) ptr_motion(s, NULL, 0, wl_fixed_from_double(x), wl_fixed_from_double(y));
    if (step == 2) ptr_enter(s, NULL, 0, s->wl_surf, wl_fixed_from_double(x), wl_fixed_from_double(y));
    int32_t ax = (int32_t)llround(x * shell_w16(s) / 301);
    int32_t ay = (int32_t)llround(y * shell_h16(s) / 207);
    for (uint32_t button = 0x110; button <= 0x112; ++button) {
        ptr_button(s, NULL, 0, 0, button, WL_POINTER_BUTTON_STATE_PRESSED);
        ptr_button(s, NULL, 0, 0, button, WL_POINTER_BUTTON_STATE_RELEASED);
    }
    uint64_t n = drain_inbox(s, events, 64);
    assert(n == (step == 0 ? 7u : 6u));
    const uint32_t buttons[] = {UI_BUTTON_LEFT, UI_BUTTON_RIGHT, UI_BUTTON_MIDDLE};
    const uint32_t mask = UI_BUTTON_LEFT | UI_BUTTON_RIGHT | UI_BUTTON_MIDDLE;
    for (uint64_t i = 0; i < n; ++i) {
        assert(events[i].kind == (i < n-6 ? EV_MOVE : ((n-i)%2 ? EV_UP : EV_DOWN)));
        if (i >= n-6) assert((events[i].mods & mask) == buttons[(i-(n-6))/2]);
        assert(events[i].a == ax && events[i].b == ay);
    }
    printf("PASS stationary pointer zoom=%u logical16=%d,%d three buttons\n", zoom, ax, ay);
}

int main(void) {
    bool sway = getenv("VEIN_DISPOSABLE_SWAY") != NULL;
    assert((sway || getenv("VEIN_DISPOSABLE_WESTON")) && !getenv("DISPLAY"));
    uint64_t handle = blood_ui_open(303, 205, (const uint8_t *)"DPI", 3, 0);
    assert(handle);
    {
        BORROW_SHELL(s, handle);
        assert(s && s->kind == UI_SURFACE_WAYLAND && s->configured);
        submit(handle, s, 1, 303, 205, 1000);
        if (sway) {
            assert(s->wl_preferred_120 == 150);
            submit(handle, s, 2, 303, 205, 1000);
            assert(s->has_active_out);
            uint32_t first = s->active_out;
            const unsigned scales[] = {180, 210, 240, 360, 120, 150, 210, 150};
            for (unsigned i = 0; i < sizeof(scales)/sizeof(*scales); ++i) {
                UiLinuxHostIdentity before = {0}, after = {0}, idle = {0};
                assert(ui_gpu_identity(s->gpu, &before));
                uint64_t old = blood_linux_receipt_arm_strict(handle, 7, 3 + 2*i);
                assert(old);
                if (i == 6) {
                    assert(system("swaymsg -q create_output") == 0);
                    assert(system("swaymsg -q output HEADLESS-2 scale 1.75") == 0);
                    assert(system("swaymsg -q '[title=^DPI$] move container to output HEADLESS-2'") == 0);
                } else if (i == 7) {
                    assert(system("swaymsg -q '[title=^DPI$] move container to output HEADLESS-1'") == 0);
                } else {
                    char command[80];
                    snprintf(command, sizeof(command), "swaymsg -q output HEADLESS-1 scale %.2f", scales[i]/120.0);
                    assert(system(command) == 0);
                }
                for (int j = 0; j < 50 && s->wl_preferred_120 != scales[i]; ++j)
                    assert(wl_display_roundtrip(s->wl_dpy) >= 0);
                assert(s->wl_preferred_120 == scales[i]);
                assert(ui_gpu_identity(s->gpu, &after) && after.layer_gen != before.layer_gen);
                assert(!present_scene(NULL, 0, NULL, 0, handle, NULL, 0, NULL, 0, NULL, 0,
                                      NULL, 0, NULL, 0, NULL, 0, 0, 0));
                UiLinuxReceipt dropped;
                assert(blood_linux_receipt_poll(handle, &dropped, 1) == 1);
                assert(dropped.submit_serial == old && dropped.status == UI_LINUX_RECEIPT_DROPPED);
                assert(!dropped.presented_ns && !s->frame_cb);
                submit(handle, s, 4 + 2*i, 303, 205, 1000);
                assert(wl_display_roundtrip(s->wl_dpy) >= 0);
                assert(ui_gpu_identity(s->gpu, &idle) && idle.layer_gen == after.layer_gen);
                assert(s->has_active_out && s->out_shows[s->active_out]);
                assert(s->out_shows[first] == (i != 6));
                assert((s->active_out == first) == (i != 6));
            }
            puts("PASS eight stale scenes dropped, idle layers stable, virtual output round trip");
        } else {
            submit(handle, s, 2, 303, 205, 1000);
        }
        if (sway) {
            assert(system("swaymsg -q '[title=^DPI$] resize set width 301 px height 207 px'") == 0);
            for (int i = 0; i < 50 && (s->wl_configured_w != 301 || s->wl_configured_h != 207); ++i)
                assert(wl_display_roundtrip(s->wl_dpy) >= 0);
            assert(s->wl_configured_w == 301 && s->wl_configured_h == 207);
            const uint32_t zoom[] = {1000, 750, 1250, 1600, 1000};
            for (unsigned i = 0; i < sizeof(zoom)/sizeof(*zoom); ++i) {
                assert(blood_ui_set_ui_scale(handle, zoom[i]));
                assert(s->wl_preferred_120 == 150);
                submit(handle, s, 19+i, 301, 207, zoom[i]);
                stationary_click(s, zoom[i], i);
            }
            puts("PASS 301x207 configure with zoom 1000/750/1250/1600/1000 at 150/120");
        }
        uint64_t stale = blood_linux_receipt_arm_strict(handle, 7, 24);
        assert(stale && blood_ui_set_visible(handle, 0));
        UiLinuxReceipt r;
        assert(blood_linux_receipt_poll(handle, &r, 1) == 1);
        assert(r.submit_serial == stale && r.status == UI_LINUX_RECEIPT_DROPPED && !r.presented_ns);
        assert(!blood_linux_receipt_arm_strict(handle, 7, 24));
        assert(blood_ui_set_visible(handle, 1));
        UiLinuxHostIdentity next = {0};
        assert(ui_gpu_identity(s->gpu, &next) && next.layer_gen && next.layer_gen != r.layer_gen);
        submit(handle, s, 25, sway ? 301 : 303, sway ? 207 : 205, 1000);
        assert(!blood_linux_receipt_poll(handle, &r, 1));
        puts("PASS pending dropped on hide, new layer on remap");
    }
    blood_ui_close(handle);
    return 0;
}
