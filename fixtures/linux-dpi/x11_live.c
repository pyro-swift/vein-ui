#define _POSIX_C_SOURCE 200809L
#include <assert.h>
#include "pkg/ui/linux/shell_linux.c"

// Only run on the disposable display started by the gate.
static void sync_server(xcb_connection_t *c) {
    xcb_get_input_focus_reply_t *r = xcb_get_input_focus_reply(c, xcb_get_input_focus(c), NULL);
    assert(r);
    free(r);
}

static void set_resource(xcb_connection_t *c, xcb_window_t root, const char *value) {
    xcb_change_property(c, XCB_PROP_MODE_REPLACE, root, XCB_ATOM_RESOURCE_MANAGER,
                        XCB_ATOM_STRING, 8, (uint32_t)strlen(value), value);
    sync_server(c);
}

static void check(LinuxShell *s, float expected, bool changed) {
    sync_server(s->xcb);
    pump_x11(s);
    HostEvent ev[64];
    uint64_t count = drain_inbox(s, ev, 64);
    unsigned resizes = 0;
    for (uint64_t i = 0; i < count; ++i) if (ev[i].kind == EV_RESIZE) {
        assert(ev[i].a == (int32_t)shell_w16(s) && ev[i].b == (int32_t)shell_h16(s));
        ++resizes;
    }
    assert(s->scale == expected && resizes == (unsigned)changed);
    xcb_get_geometry_reply_t *g = xcb_get_geometry_reply(s->xcb, xcb_get_geometry(s->xcb, s->xwin), NULL);
    assert(g && g->width == s->x11_pw && g->height == s->x11_ph && !s->x11_invalid_target);
    assert(fabs((double)shell_w16(s) * effective_scale(s)/16 - g->width) < 1);
    assert(fabs((double)shell_h16(s) * effective_scale(s)/16 - g->height) < 1);
    // Alternate the whole-window fill. Even at unchanged dimensions the
    // previous drawable must not count as evidence for the new projection.
    static bool green;
    green = !green;
    QuadInst q = {0};
    q.rect = (blood_f32x4){ 0, 0, (float)shell_w16(s)/16, (float)shell_h16(s)/16 };
    q.fill = green ? (blood_f16x4){0, 1, 0, 1} : (blood_f16x4){1, 0, 0, 1};
    assert(ui_gpu_render(s->gpu, &q, 1, NULL, 0, NULL, 0, NULL, 0, NULL, 0, NULL, 0, 0));
    bool matched = false;
    for (int retry = 0; retry < 100 && !matched; ++retry) {
        xcb_get_image_reply_t *image = xcb_get_image_reply(s->xcb,
            xcb_get_image(s->xcb, XCB_IMAGE_FORMAT_Z_PIXMAP, s->xwin, 0, 0,
                          g->width, g->height, UINT32_MAX), NULL);
        assert(image && image->depth == 24 && xcb_get_image_data_length(image) == g->width*g->height*4);
        const uint8_t *data = xcb_get_image_data(image);
        matched = true;
        for (int i = 0; i < xcb_get_image_data_length(image); i += 4) {
            if (data[i] > 15 || data[i + (green ? 1 : 2)] < 240 || data[i + (green ? 2 : 1)] > 15) {
                matched = false;
                break;
            }
        }
        free(image);
        if (!matched) nanosleep(&(struct timespec){ .tv_nsec = 10000000 }, NULL);
    }
    assert(matched);
    printf("PASS scale=%.2f extent=%ux%u logical16=%ux%u resize=%u pixels=full\n",
           expected, g->width, g->height, shell_w16(s), shell_h16(s), resizes);
    free(g);
}

int main(void) {
    assert(getenv("VEIN_DISPOSABLE_XVFB") && !getenv("WAYLAND_DISPLAY"));
    xcb_connection_t *c = xcb_connect(NULL, NULL);
    assert(c && !xcb_connection_has_error(c));
    xcb_window_t root = xcb_setup_roots_iterator(xcb_get_setup(c)).data->root;
    set_resource(c, root, "Xft.dpi: 120\n");
    uint64_t handle = blood_ui_open(240, 160, (const uint8_t *)"DPI", 3, 0);
    assert(handle);
    {
        BORROW_SHELL(s, handle);
        assert(s && s->kind == UI_SURFACE_XCB && s->x11_pw == 300 && s->x11_ph == 200);
        sync_server(s->xcb);
        pump_x11(s);
        HostEvent events[64];
        (void)drain_inbox(s, events, 64);
        check(s, 1.25f, false);
        set_resource(c, root, "Xft.dpi: 144");
        check(s, 1.5f, true);
        set_resource(c, root, "Xft.dpi: 144");
        check(s, 1.5f, false);
        xcb_window_t owner = xcb_generate_id(c);
        xcb_create_window(c, XCB_COPY_FROM_PARENT, owner, root, 0, 0, 1, 1, 0,
                          XCB_WINDOW_CLASS_INPUT_OUTPUT, XCB_COPY_FROM_PARENT, 0, NULL);
        xcb_set_selection_owner(c, owner, s->xsettings_selection, XCB_CURRENT_TIME);
        uint8_t blob[32] = { [8]=1, [14]=7 };
        memcpy(blob + 16, "Xft/DPI", 7);
        uint32_t dpi = 192u * 1024u;
        memcpy(blob + 28, &dpi, 4);
        xcb_change_property(c, XCB_PROP_MODE_REPLACE, owner, s->xsettings_property,
                            s->xsettings_property, 8, 32, blob);
        xcb_client_message_event_t cm = { .response_type=XCB_CLIENT_MESSAGE,
            .window=root, .format=32, .type=s->xsettings_manager };
        cm.data.data32[1] = s->xsettings_selection;
        cm.data.data32[2] = owner;
        xcb_send_event(c, 0, root, XCB_EVENT_MASK_STRUCTURE_NOTIFY, (const char *)&cm);
        sync_server(c);
        check(s, 2, true);
        set_resource(c, root, "Xft.dpi: 168");
        check(s, 2, false);
        dpi = 288u * 1024u;
        memcpy(blob + 28, &dpi, 4);
        xcb_change_property(c, XCB_PROP_MODE_REPLACE, owner, s->xsettings_property,
                            s->xsettings_property, 8, 32, blob);
        sync_server(c);
        check(s, 3, true);
        // An incomplete record cannot override the still-valid X resource.
        xcb_change_property(c, XCB_PROP_MODE_REPLACE, owner, s->xsettings_property,
                            s->xsettings_property, 8, 31, blob);
        sync_server(c);
        check(s, 1.75f, true);
        xcb_change_property(c, XCB_PROP_MODE_REPLACE, owner, s->xsettings_property,
                            s->xsettings_property, 8, 32, blob);
        sync_server(c);
        check(s, 3, true);
        xcb_destroy_window(c, owner);
        sync_server(c);
        check(s, 1.75f, true);
        uint32_t dims[2] = {303, 205};
        xcb_configure_window(c, s->xwin, XCB_CONFIG_WINDOW_WIDTH | XCB_CONFIG_WINDOW_HEIGHT, dims);
        sync_server(c);
        check(s, 1.75f, true);
        xcb_button_press_event_t click = { .response_type=XCB_BUTTON_PRESS, .detail=1,
            .event=s->xwin, .root=root, .event_x=299, .event_y=201, .same_screen=1 };
#ifdef UI_LINUX_RECEIPT_SUBMITTED
        for (click.detail = 1; click.detail <= 3; ++click.detail)
#endif
            xcb_send_event(c, 0, s->xwin, XCB_EVENT_MASK_BUTTON_PRESS, (const char *)&click);
        sync_server(c);
        sync_server(s->xcb);
        pump_x11(s);
        uint64_t n = drain_inbox(s, events, 64);
        unsigned down = 0;
        for (uint64_t i = 0; i < n; ++i) if (events[i].kind == EV_DOWN) {
            assert(events[i].a == lround(299.0*shell_w16(s)/303));
            assert(events[i].b == lround(201.0*shell_h16(s)/205));
            // Both axes distinguish endpoint mapping from naive division.
            assert(events[i].a != lround(299.0*16/1.75));
            assert(events[i].b != lround(201.0*16/1.75));
            ++down;
        }
#ifdef UI_LINUX_RECEIPT_SUBMITTED
        assert(down == 3);
        uint64_t serial = blood_linux_receipt_arm_strict(handle, 7, 8);
        assert(serial);
#else
        assert(down == 1);
#endif
        assert(blood_ui_set_ui_scale(handle, 1250));
        check(s, 1.75f, true);
        assert(s->x11_pw == 303 && s->x11_ph == 205 && effective_scale(s) == 2.1875f);
        assert(blood_ui_set_ui_scale(handle, 1250));
        check(s, 1.75f, false);
        assert(blood_ui_set_ui_scale(handle, 1000));
        check(s, 1.75f, true);
#ifdef UI_LINUX_RECEIPT_SUBMITTED
        for (unsigned fresh = 0; fresh <= 1; ++fresh) {
            if (fresh) serial = blood_linux_receipt_arm_strict(handle, 7, 9);
            assert(serial);
            uint64_t us = present_scene(NULL, 0, NULL, 0, handle, NULL, 0, NULL, 0,
                                        NULL, 0, NULL, 0, NULL, 0, NULL, 0, 0, 0);
            assert((us > 0) == fresh);
            UiLinuxReceipt r;
            assert(blood_linux_receipt_poll(handle, &r, 1) == 1);
            assert(r.submit_serial == serial && r.stamp_rev == 8 + fresh && !r.presented_ns);
            assert(r.status == (fresh ? UI_LINUX_RECEIPT_SUBMITTED : UI_LINUX_RECEIPT_DROPPED));
            assert(!blood_linux_receipt_poll(handle, &r, 1));
        }
        puts("PASS strict A-B-A stale dropped before render, fresh submitted only");
#endif
        xcb_delete_property(c, root, XCB_ATOM_RESOURCE_MANAGER);
        sync_server(c);
        check(s, 1, true);
        check(s, 1, false);
    }
    blood_ui_close(handle);
    xcb_disconnect(c);
    puts("PASS X11 selection precedence, owner teardown, odd resize, pointer and idle");
}
