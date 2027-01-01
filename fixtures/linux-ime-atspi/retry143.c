// Link against the staged adapter. Never contact a desktop session.
#define _POSIX_C_SOURCE 200809L
#include "pkg/ui/linux/ui_linux.h"
#include <assert.h>
#include <dbus/dbus.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <string.h>

static unsigned probes;
static bool unavailable;
DBusConnection *__real_dbus_bus_get(DBusBusType, DBusError *);
DBusConnection *__wrap_dbus_bus_get(DBusBusType type, DBusError *err) {
    assert(type == DBUS_BUS_SESSION);
    ++probes;
    if (unavailable) {
        dbus_set_error_const(err, DBUS_ERROR_NO_SERVER, "offline");
        return NULL;
    }
    return __real_dbus_bus_get(type, err);
}

int main(void) {
    assert(getenv("DBUS_SESSION_BUS_ADDRESS"));
    unsetenv("AT_SPI_BUS_ADDRESS");
    const char *session = getenv("DBUS_SESSION_BUS_ADDRESS");
    char *saved = strdup(session);
    assert(saved);
    unavailable = true;
    // The wrapper prevents any actual X11 or D-Bus autolaunch.
    assert(unsetenv("DBUS_SESSION_BUS_ADDRESS") == 0);
    assert(setenv("DISPLAY", ":9876", 1) == 0);
    UiLinuxA11y *offline = ui_linux_a11y_create("implicit");
    assert(offline && probes == 1);
    const struct timespec tick = {0, 550000000};
    assert(nanosleep(&tick, NULL) == 0);
    ui_linux_a11y_pump(offline);
    assert(probes == 2);
    assert(nanosleep(&tick, NULL) == 0);
    ui_linux_a11y_pump(offline);
    assert(probes == 2);
    const struct timespec remainder = {1, 550000000};
    assert(nanosleep(&remainder, NULL) == 0);
    ui_linux_a11y_pump(offline);
    assert(probes == 3);
    assert(nanosleep(&tick, NULL) == 0);
    assert(setenv("DBUS_SESSION_BUS_ADDRESS", saved, 1) == 0);
    free(saved);
    ui_linux_a11y_pump(offline);
    assert(probes == 4);
    ui_linux_a11y_destroy(offline);
    assert(unsetenv("DISPLAY") == 0);
    probes = 0;
    UiLinuxA11y *a = ui_linux_a11y_create("idle");
    assert(a && ui_linux_a11y_bus_status(a) == 0);
    fprintf(stderr, "offline probes=%u\n", probes);
    assert(probes == 1);
    ui_linux_a11y_pump(a);
    assert(probes == 1);
    struct timespec delay = {0, 550000000};
    assert(nanosleep(&delay, NULL) == 0);
    ui_linux_a11y_pump(a);
    assert(probes == 2 && ui_linux_a11y_bus_status(a) == 0);
    unavailable = false;
    // Exercise fallback without activating the desktop accessibility broker.
    assert(setenv("AT_SPI_BUS_ADDRESS", "unix:path=/dev/null/not-a-bus", 1) == 0);
    assert(nanosleep(&delay, NULL) == 0);
    ui_linux_a11y_pump(a);
    assert(probes == 3 && ui_linux_a11y_bus_status(a) == 1);
    const uint8_t msg[] = "ready";
    assert(ui_linux_a11y_announce(a, msg, sizeof(msg)-1, true));
    DBusConnection *shared = __real_dbus_bus_get(DBUS_BUS_SESSION, NULL);
    assert(shared);
    const char *path = "/org/a11y/atspi/accessible";
    void *owner = NULL;
    assert(dbus_connection_get_object_path_data(shared, path, &owner) && owner == a);
    UiLinuxA11y *peer = ui_linux_a11y_create("peer");
    assert(peer);
    ui_linux_a11y_destroy(peer);
    assert(dbus_connection_get_object_path_data(shared, path, &owner) && owner == a);
    ui_linux_a11y_destroy(a);
    assert(dbus_connection_get_object_path_data(shared, path, &owner) && !owner);
    assert(dbus_connection_get_object_path_data(shared, "/org/a11y/atspi/cache", &owner) && !owner);
    assert(dbus_connection_get_is_connected(shared));
    dbus_connection_unref(shared);
    puts("single offline lookup, throttled pump, late session fallback and announcement OK");
}
