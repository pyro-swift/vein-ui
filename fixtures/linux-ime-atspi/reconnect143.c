// Only run under dbus-run-session. Disconnect the adapter's own private
// connection and verify reception on a separate, still-live listener.
#define _POSIX_C_SOURCE 200809L
#include "pkg/ui/linux/ui_linux.h"
#include <assert.h>
#include <dbus/dbus.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static DBusConnection *adapter;
static unsigned opens;
DBusConnection *__real_dbus_connection_open_private(const char *, DBusError *);
DBusConnection *__wrap_dbus_connection_open_private(const char *address, DBusError *error) {
    ++opens;
    adapter = __real_dbus_connection_open_private(address, error);
    return adapter;
}

// Query from the listener so a cached adapter status alone cannot pass.
static void check_child(UiLinuxA11y *a, DBusConnection *listener, bool desktop, bool empty) {
    const char *name = dbus_bus_get_unique_name(adapter);
    DBusMessage *req = dbus_message_new_method_call(
        desktop ? "org.a11y.atspi.Registry" : name,
        desktop ? "/org/a11y/atspi/accessible/root" : "/org/a11y/atspi/accessible/frame",
        "org.a11y.atspi.Accessible", "GetChildren");
    DBusPendingCall *call = NULL;
    assert(req && dbus_connection_send_with_reply(listener, req, &call, 2000) && call);
    dbus_message_unref(req);
    dbus_connection_flush(listener);
    for (int i = 0; i < 200 && !dbus_pending_call_get_completed(call); ++i) {
        ui_linux_a11y_pump(a);
        assert(dbus_connection_read_write_dispatch(listener, 10));
    }
    assert(dbus_pending_call_get_completed(call));
    DBusMessage *reply = dbus_pending_call_steal_reply(call);
    dbus_pending_call_unref(call);
    assert(reply && dbus_message_has_signature(reply, "a(so)"));
    DBusMessageIter it, children, ref;
    assert(dbus_message_iter_init(reply, &it));
    dbus_message_iter_recurse(&it, &children);
    if (empty) {
        assert(dbus_message_iter_get_arg_type(&children) == DBUS_TYPE_INVALID);
        dbus_message_unref(reply);
        return;
    }
    assert(dbus_message_iter_get_arg_type(&children) == DBUS_TYPE_STRUCT);
    dbus_message_iter_recurse(&children, &ref);
    const char *bus, *path;
    dbus_message_iter_get_basic(&ref, &bus);
    assert(dbus_message_iter_next(&ref));
    dbus_message_iter_get_basic(&ref, &path);
    assert(strcmp(bus, name) == 0);
    assert(strcmp(path, desktop ? "/org/a11y/atspi/accessible/root" :
                  "/org/a11y/atspi/accessible/n000000000000002a") == 0);
    assert(!dbus_message_iter_next(&children));
    dbus_message_unref(reply);
}

int main(int argc, char **argv) {
    const bool registry = argc == 2 && !strcmp(argv[1], "--registry");
    const unsigned expected = registry ? 2 : 1;
    const char *address = getenv("DBUS_SESSION_BUS_ADDRESS");
    assert(address && setenv("AT_SPI_BUS_ADDRESS", address, 1) == 0);
    DBusConnection *listener = dbus_bus_get(DBUS_BUS_SESSION, NULL);
    assert(listener);
    dbus_bus_add_match(listener, "type='signal',interface='org.a11y.atspi.Event.Object',member='Announcement'", NULL);
    UiLinuxA11y *a = ui_linux_a11y_create("reconnect");
    assert(a && adapter && opens == 1 && ui_linux_a11y_bus_status(a) == expected);
    const UiA11yNode node = {.id=42, .label_len=4};
    assert(ui_linux_a11y_update(a, &node, 1, NULL, 0, (const uint8_t *)"Save", 4, 0, false));
    if (registry) check_child(a, listener, true, false);
    check_child(a, listener, false, false);
    char before[128];
    snprintf(before, sizeof(before), "%s", dbus_bus_get_unique_name(adapter));
    dbus_connection_close(adapter);
    ui_linux_a11y_pump(a);
    assert(ui_linux_a11y_bus_status(a) == 0);
    const uint8_t offline[] = "offline";
    for (int i = 0; i < 20; ++i) {
        ui_linux_a11y_pump(a);
        assert(!ui_linux_a11y_announce(a, offline, sizeof(offline)-1, true));
        assert(!ui_linux_a11y_update(a, NULL, 0, NULL, 0, NULL, 0, 0, false));
    }
    assert(opens == 1);
    struct timespec delay = {0, 550000000};
    assert(nanosleep(&delay, NULL) == 0);
    ui_linux_a11y_pump(a);
    assert(opens == 2 && ui_linux_a11y_bus_status(a) == expected);
    assert(strcmp(before, dbus_bus_get_unique_name(adapter)) != 0);
    if (registry) check_child(a, listener, true, false);
    check_child(a, listener, false, false);
    const uint64_t removed = node.id;
    assert(ui_linux_a11y_update(a, NULL, 0, &removed, 1, NULL, 0, 0, false));
    check_child(a, listener, false, true);
    if (registry) puts("AT-SPI registry reattachment, retained child and removal OK");
    const uint8_t msg[] = "restored";
    assert(ui_linux_a11y_announce(a, msg, sizeof(msg)-1, true));
    bool received = false;
    for (int i = 0; i < 20 && !received; ++i) {
        assert(dbus_connection_read_write(listener, 50));
        DBusMessage *m;
        while ((m = dbus_connection_pop_message(listener))) {
            if (dbus_message_is_signal(m, "org.a11y.atspi.Event.Object", "Announcement")) {
                assert(dbus_message_has_sender(m, dbus_bus_get_unique_name(adapter)));
                DBusMessageIter it;
                assert(dbus_message_iter_init(m, &it) && dbus_message_iter_get_arg_type(&it) == DBUS_TYPE_STRING);
                const char *text;
                dbus_message_iter_get_basic(&it, &text);
                assert(strcmp(text, "restored") == 0);
                received = true;
            }
            dbus_message_unref(m);
        }
    }
    assert(received);
    ui_linux_a11y_destroy(a);
    dbus_connection_unref(listener);
    puts("disconnect, throttled reconnect and fresh sender announcement OK");
}
