#include <assert.h>
#include "win_input_authority.h"
static WinInputAuthority down(void) {
    WinInputAuthority a={0};
    win_input_hold(&a,11); assert(win_input_promote(&a,11));
    win_input_note_down(&a,1,10,100,100,true);
    return a;
}
int main(void) {
    WinInputAuthority a=down();
    assert(!win_input_hold_release(&a,12,1,9,true));
    assert(!win_input_hold_release(&a,12,2,10,true));
    assert(!win_input_hold_release(&a,12,1,10,false));
    assert(win_input_hold_release(&a,12,1,10,true));
    assert(a.active==0 && a.pending==12);
    assert(!win_input_note_up(&a,0,9,120,120,true));
    assert(!win_input_note_up(&a,0,11,99,120,true));
    assert(!win_input_note_up(&a,0,11,120,99,true));
    assert(!win_input_note_up(&a,0,11,120,120,false));
    assert(win_input_note_up(&a,0,11,120,120,true)==1);
    assert(!win_input_claim_release(&a,1,10,11));
    assert(win_input_promote(&a,12) && a.active==2);
    assert(!win_input_claim_release(&a,1,10,12));
    assert(win_input_claim_release(&a,1,10,11));
    assert(!win_input_claim_release(&a,1,10,11));
    a=down();assert(win_input_hold_release(&a,12,1,10,true));win_input_revoke(&a);
    assert(!win_input_note_up(&a,0,11,120,120,true));
    assert(!win_input_claim_release(&a,1,10,11));
    a=down();assert(win_input_hold_release(&a,12,1,10,true));win_input_note_down(&a,0,11,120,120,true);
    assert(!win_input_note_up(&a,0,12,130,130,true));
    a=down();assert(win_input_note_up(&a,1,11,120,120,true)==1);
    assert(win_input_hold_release(&a,12,1,10,false));assert(win_input_promote(&a,12));
    assert(win_input_claim_release(&a,1,10,11));
    a=down();assert(win_input_hold_release(&a,12,1,10,true));assert(win_input_promote(&a,12));
    assert(win_input_hold_release(&a,13,1,10,true));assert(win_input_note_up(&a,0,11,120,120,true)==1);
    assert(win_input_promote(&a,13));assert(win_input_claim_release(&a,1,10,11));
    a=down();assert(win_input_hold_release(&a,12,1,10,true));assert(win_input_promote(&a,12));
    win_input_hold(&a,13);assert(!win_input_note_up(&a,0,11,120,120,true));
}
