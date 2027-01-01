// Single-threaded harness for the locked producers extracted from staged shell_win.c.
#include <assert.h>
#include <stdio.h>
#include "ui_ime.h"
#include "ui_inbox.h"
#include "win/win_input_authority.h"
#include "inbox_constants.inc"

static bool tl_win_queued_dispatch;
static uint32_t tl_win_message_ms;
typedef struct {
    HostEvent inbox[INBOX_CAP];
    uint64_t inbox_generation[INBOX_CAP], inbox_sequence[INBOX_CAP];
    uint32_t head, tail, input_boundary_ms, ime_preedit_len, pending_high_surrogate;
    uint64_t input_sequence, ime_preedit_generation, ime_preedit_sequence;
    WinInputAuthority input_authority;
    UiImeCommitQueue ime_commits;
    char ime_preedit[UI_IME_BUF_CAP];
    bool input_managed, ime_composition_live, queued_resize_synthetic;
} WinShell;
#include "inbox_locked.inc"

static void promote(WinShell *s, uint64_t serial) {
    win_input_hold(&s->input_authority, serial);
    assert(win_input_promote(&s->input_authority, serial));
}

int main(void) {
    WinShell s = {.input_managed=true, .head=INBOX_CAP-1, .tail=INBOX_CAP-1};
    WinShell other = {.input_managed=true};
    promote(&s, 1);
    promote(&other, 1);
    assert(push_core_locked(&s, (HostEvent){.kind=EV_RESIZE, .a=400, .b=500, .t_ns=1}));
    assert(!s.input_authority.active && other.input_authority.active);
    assert(push_core_locked(&s, (HostEvent){.kind=EV_RESIZE, .a=600, .b=700, .t_ns=2}));
    assert(s.tail == 0 && s.inbox[s.head].a == 600 && s.inbox[s.head].t_ns == 2);
    assert(s.inbox_sequence[s.head] == 2 && !s.inbox_generation[s.head]);
    promote(&s, 2);
    assert(push_core_locked(&s, (HostEvent){.kind=EV_MOVE}));
    assert(push_core_locked(&s, (HostEvent){.kind=EV_MOVE}));
    assert(s.tail == 1 && s.inbox_sequence[0] == 4 && s.inbox_generation[0] == 2);
    win_input_hold(&s.input_authority, 3);
    assert(push_core_locked(&s, (HostEvent){.kind=EV_MOVE}));
    assert(win_input_promote(&s.input_authority, 3));
    assert(push_core_locked(&s, (HostEvent){.kind=EV_MOVE}));
    assert(s.tail == 3 && s.inbox_generation[1] == 0 && s.inbox_generation[2] == 3);
    assert(push_core_locked(&s, (HostEvent){.kind=EV_TICK}));
    promote(&s, 4);
    assert(push_core_locked(&s, (HostEvent){.kind=EV_TICK}));
    assert(s.tail == 4 && s.inbox_sequence[3] == 8 && s.inbox_generation[3] == 4);
    // Force eviction across a wrapped queue. The protected resize remains
    // first and the oldest move goes away with its parallel metadata.
    while ((s.tail + 1) % INBOX_CAP != s.head)
        assert(push_core_locked(&s, (HostEvent){.kind=EV_KEY, .a=(int32_t)s.input_sequence+1}));
    assert(push_core_locked(&s, (HostEvent){.kind=EV_UP}));
    assert(s.inbox_sequence[0] == 5 && !s.inbox_generation[0]);
    assert(s.inbox_sequence[1] == 6 && s.inbox_generation[1] == 3);
    assert(s.inbox[s.head].kind == EV_RESIZE && s.inbox_sequence[s.head] == 2);
    inbox_drop_resize_locked(&s);
    assert(s.inbox_sequence[s.head] == 5 && !s.inbox_generation[s.head]);
    for (uint32_t i = s.head; i != s.tail; i = (i+1)%INBOX_CAP) {
        if (s.inbox[i].kind == EV_KEY)
            assert(s.inbox_sequence[i] == (uint64_t)s.inbox[i].a && s.inbox_generation[i] == 4);
    }
    // Distinguish messages queued before a promotion boundary, including
    // wraparound. An equal timestamp cannot identify the newer owner.
    tl_win_queued_dispatch = true;
    other.input_boundary_ms = UINT32_MAX;
    tl_win_message_ms = UINT32_MAX;
    assert(push_core_locked(&other, (HostEvent){.kind=EV_DOWN}));
    tl_win_message_ms = 1;
    assert(push_core_locked(&other, (HostEvent){.kind=EV_UP}));
    assert(!other.inbox_generation[0] && other.inbox_generation[1] == 1);
    other.ime_composition_live = true;
    assert(push_core_locked(&other, (HostEvent){.kind=UI_EV_PREEDIT, .mods=1}));
    assert(other.ime_preedit_generation == 1 && other.ime_preedit_sequence == 3);
    assert(push_core_locked(&other, (HostEvent){.kind=EV_RESIZE}));
    assert(!other.ime_preedit_generation && !other.ime_preedit_sequence);
    assert(!other.ime_composition_live);
    promote(&other, 2);
    assert(push_core_locked(&other, (HostEvent){.kind=UI_EV_COMMIT}));
    assert(!other.inbox_generation[4] && other.inbox_generation[2] == 1);
    assert(push_core_locked(&other, (HostEvent){.kind=EV_KEY}));
    assert(other.inbox_generation[5] == 2 && other.inbox_sequence[5] == 6);
    assert(s.input_authority.active == 4);
    puts("WIN_INBOX_COALESCE_HOLD_EVICT_OK");
}
