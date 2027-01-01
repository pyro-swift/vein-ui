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

int main(void) {
    const char *address = getenv("DBUS_SESSION_BUS_ADDRESS");
    assert(address && setenv("AT_SPI_BUS_ADDRESS", address, 1) == 0);
    DBusConnection *listener = dbus_bus_get(DBUS_BUS_SESSION, NULL);
    assert(listener);
    dbus_bus_add_match(listener, "type='signal',interface='org.a11y.atspi.Event.Object',member='Announcement'", NULL);
    UiLinuxA11y *a = ui_linux_a11y_create("reconnect");
    assert(a && adapter && opens == 1 && ui_linux_a11y_bus_status(a) == 1);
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
    assert(opens == 2 && ui_linux_a11y_bus_status(a) == 1);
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
