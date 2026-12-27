#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#include <stdint.h>

extern uint64_t ui_win_cpu_host_status(uint64_t host);
extern uint64_t blood_ui_win_cpu_paint_witness(uint64_t host, uint64_t *out, uint64_t cap);
extern uint64_t blood_ui_set_ui_scale(uint64_t host, uint64_t scale_milli);
extern void *ui_win_hwnd_for_host(uint64_t host);

uint64_t lr_cpu_status(uint64_t host) {
    return ui_win_cpu_host_status(host);
}

uint64_t lr_cpu_front_seq(uint64_t host) {
    uint64_t w[5] = {0};
    if (blood_ui_win_cpu_paint_witness(host, w, 5) < 2) return 0;
    return w[1];
}

uint64_t lr_set_ui_scale(uint64_t host, uint64_t scale_milli) {
    return blood_ui_set_ui_scale(host, scale_milli);
}

uint64_t lr_modal_enter(uint64_t host) {
    HWND hwnd = (HWND)ui_win_hwnd_for_host(host);
    if (!hwnd) return 0;
    SendMessageW(hwnd, WM_ENTERSIZEMOVE, 0, 0);
    return 1;
}

uint64_t lr_modal_exit(uint64_t host) {
    HWND hwnd = (HWND)ui_win_hwnd_for_host(host);
    if (!hwnd) return 0;
    SendMessageW(hwnd, WM_EXITSIZEMOVE, 0, 0);
    return 1;
}

uint64_t lr_resize_hwnd_px(uint64_t host, uint32_t client_px_w, uint32_t client_px_h) {
    HWND hwnd = (HWND)ui_win_hwnd_for_host(host);
    if (!hwnd) return 0;
    RECT rc = { 0, 0, (LONG)client_px_w, (LONG)client_px_h };
    DWORD style = (DWORD)GetWindowLongPtrW(hwnd, GWL_STYLE);
    DWORD ex_style = (DWORD)GetWindowLongPtrW(hwnd, GWL_EXSTYLE);
    UINT dpi = GetDpiForWindow(hwnd);
    if (dpi < 48u) dpi = 96u;
    (void)AdjustWindowRectExForDpi(&rc, style, FALSE, ex_style, dpi);
    SetWindowPos(hwnd, NULL, 0, 0, rc.right - rc.left, rc.bottom - rc.top, SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
    return 1;
}

uint64_t lr_send_wm_size(uint64_t host, uint32_t px_w, uint32_t px_h) {
    HWND hwnd = (HWND)ui_win_hwnd_for_host(host);
    if (!hwnd) return 0;
    WPARAM wp = (px_w == 0u && px_h == 0u) ? SIZE_MINIMIZED : SIZE_RESTORED;
    SendMessageW(hwnd, WM_SIZE, wp, MAKELPARAM((WORD)px_w, (WORD)px_h));
    return 1;
}

uint64_t lr_check_minmax(uint64_t host, uint32_t min_logical_w, uint32_t min_logical_h) {
    HWND hwnd = (HWND)ui_win_hwnd_for_host(host);
    if (!hwnd) return 0;
    MINMAXINFO mmi;
    ZeroMemory(&mmi, sizeof(mmi));
    SendMessageW(hwnd, WM_GETMINMAXINFO, 0, (LPARAM)&mmi);
    return (mmi.ptMinTrackSize.x >= (LONG)min_logical_w && mmi.ptMinTrackSize.y >= (LONG)min_logical_h) ? 1uLL : 0uLL;
}

uint64_t lr_client_px(uint64_t host) {
    HWND hwnd = (HWND)ui_win_hwnd_for_host(host);
    if (!hwnd) return 0;
    RECT rc = {0};
    if (!GetClientRect(hwnd, &rc)) return 0;
    return ((uint64_t)(uint32_t)rc.right << 32) | (uint64_t)(uint32_t)rc.bottom;
}
