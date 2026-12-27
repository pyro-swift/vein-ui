#include <stdint.h>
#include <stdbool.h>
#include <math.h>
#include <string.h>

#ifdef _WIN32
#include <windows.h>

extern uint64_t blood_ui_win_cpu_authority_witness(uint64_t host, uint64_t *out, uint64_t cap);

static HWND hwnd_from_owner_tag(uint64_t owner_tag) {
    if (!owner_tag) return NULL;
    uint64_t tid = (uint64_t)GetCurrentThreadId();
    HWND hwnd = (HWND)(uintptr_t)(owner_tag ^ ((tid << 48) | (tid >> 16)));
    if (!hwnd || !IsWindow(hwnd)) return NULL;
    if (GetWindowThreadProcessId(hwnd, NULL) != (DWORD)tid) return NULL;
    return hwnd;
}

uint64_t cpu_interactive_witness(uint64_t host, uint64_t *out, uint64_t cap) {
    if (!out || cap < 10uLL) return 0uLL;
    memset(out, 0, 10u * sizeof(uint64_t));
    return blood_ui_win_cpu_authority_witness(host, out, cap);
}

uint64_t cpu_interactive_pump_now(uint64_t owner_tag) {
    HWND hwnd = hwnd_from_owner_tag(owner_tag);
    if (hwnd) (void)UpdateWindow(hwnd);
    MSG msg;
    uint64_t count = 0uLL;
    while (count < 256uLL && PeekMessageW(&msg, NULL, 0u, 0u, PM_REMOVE)) {
        TranslateMessage(&msg);
        DispatchMessageW(&msg);
        count++;
    }
    return count;
}

uint64_t cpu_interactive_post_click(uint64_t owner_tag, uint32_t x_pt_16, uint32_t y_pt_16, uint64_t scale_milli) {
    HWND hwnd = hwnd_from_owner_tag(owner_tag);
    if (!hwnd || scale_milli < 500uLL) return 0uLL;
    double es = (double)scale_milli / 1000.0;
    int px = (int)llround(((double)x_pt_16 / 16.0) * es);
    int py = (int)llround(((double)y_pt_16 / 16.0) * es);
    LPARAM lp = MAKELPARAM(px, py);
    Sleep(5u);
    if (!PostMessageW(hwnd, WM_MOUSEMOVE, 0u, lp)) return 0uLL;
    if (!PostMessageW(hwnd, WM_LBUTTONDOWN, MK_LBUTTON, lp)) return 0uLL;
    if (!PostMessageW(hwnd, WM_LBUTTONUP, 0u, lp)) return 0uLL;
    return 1uLL;
}

uint64_t cpu_interactive_post_char(uint64_t owner_tag, uint32_t ch) {
    HWND hwnd = hwnd_from_owner_tag(owner_tag);
    if (!hwnd) return 0uLL;
    Sleep(5u);
    return PostMessageW(hwnd, WM_CHAR, (WPARAM)ch, 1) ? 1uLL : 0uLL;
}

uint64_t cpu_interactive_send_killfocus(uint64_t owner_tag) {
    HWND hwnd = hwnd_from_owner_tag(owner_tag);
    if (!hwnd) return 0uLL;
    (void)SendMessageW(hwnd, WM_KILLFOCUS, 0u, 0);
    return 1uLL;
}

uint64_t cpu_interactive_set_visible_win32(uint64_t owner_tag, uint64_t visible) {
    HWND hwnd = hwnd_from_owner_tag(owner_tag);
    if (!hwnd) return 0uLL;
    (void)ShowWindow(hwnd, visible ? SW_SHOW : SW_HIDE);
    return 1uLL;
}
#else
uint64_t cpu_interactive_witness(uint64_t host, uint64_t *out, uint64_t cap) {
    (void)host;
    if (out && cap >= 10uLL) memset(out, 0, 10u * sizeof(uint64_t));
    return 0uLL;
}
uint64_t cpu_interactive_pump_now(uint64_t owner_tag) { (void)owner_tag; return 0uLL; }
uint64_t cpu_interactive_post_click(uint64_t owner_tag, uint32_t x_pt_16, uint32_t y_pt_16, uint64_t scale_milli) {
    (void)owner_tag; (void)x_pt_16; (void)y_pt_16; (void)scale_milli; return 0uLL;
}
uint64_t cpu_interactive_post_char(uint64_t owner_tag, uint32_t ch) {
    (void)owner_tag; (void)ch; return 0uLL;
}
uint64_t cpu_interactive_send_killfocus(uint64_t owner_tag) { (void)owner_tag; return 0uLL; }
uint64_t cpu_interactive_set_visible_win32(uint64_t owner_tag, uint64_t visible) {
    (void)owner_tag; (void)visible; return 0uLL;
}
#endif
