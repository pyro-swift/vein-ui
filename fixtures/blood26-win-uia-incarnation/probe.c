#include <stdio.h>
#include "uia_win.c"

static unsigned calls;
static void record_action(void *ctx, uint32_t action, uint64_t id) {
    (void)ctx;
    if (action == UI_A11Y_ACT_PRESS && id == 42uLL) calls++;
}

int main(void) {
    UiWinA11y *tree = ui_win_a11y_create("Owned mock", record_action, NULL);
    if (!tree) return 2;
    UiA11yNode node = {0};
    node.id = 42uLL;
    node.role = UI_A11Y_ROLE_BUTTON;
    node.label_len = 3u;
    const uint8_t old_label[] = "Old";
    const uint8_t new_label[] = "New";
    if (!ui_win_a11y_update(tree,&node,1,NULL,0,old_label,3,0,false)) return 3;
    UiWinUiaNode *old = uia_node_create(tree,node.id);
    if (!old) return 4;
    // Existing provider remains functional on a normal update of the same live node.
    if (old->invoke.lpVtbl->Invoke(&old->invoke) != S_OK || calls != 1) return 5;
    if (!ui_win_a11y_update(tree,&node,1,NULL,0,new_label,3,0,false)) return 6;
    if (old->invoke.lpVtbl->Invoke(&old->invoke) != S_OK || calls != 2) return 7;
    if (!ui_win_a11y_update(tree,NULL,0,&node.id,1,NULL,0,0,false)) return 8;
    if (old->invoke.lpVtbl->Invoke(&old->invoke) != UIA_E_ELEMENTNOTAVAILABLE || calls != 2) return 9;
    if (!ui_win_a11y_update(tree,&node,1,NULL,0,new_label,3,0,false)) return 10;
    UiWinUiaNode *current = uia_node_create(tree,node.id);
    if (!current) return 11;
    HRESULT stale = old->invoke.lpVtbl->Invoke(&old->invoke);
    unsigned after_stale = calls;
    HRESULT fresh = current->invoke.lpVtbl->Invoke(&current->invoke);
    printf("old_after_recreate=0x%08lx stale_action_calls=%u current=0x%08lx current_action_calls=%u\n",
        (unsigned long)stale, after_stale-2, (unsigned long)fresh, calls-after_stale);
    if (stale != UIA_E_ELEMENTNOTAVAILABLE || after_stale != 2 || fresh != S_OK || calls != 3) return 12;
    if (old->frag.lpVtbl->SetFocus(&old->frag) != UIA_E_ELEMENTNOTAVAILABLE) return 13;
    VARIANT property;
    VariantInit(&property);
    if (old->simple.lpVtbl->GetPropertyValue(&old->simple, UI_UIA_NamePropertyId, &property)
        != UIA_E_ELEMENTNOTAVAILABLE) return 14;
    VariantClear(&property);

#ifdef VEIN_TEST_UIA_INCARNATION
    // Counter exhaustion must refuse new incarnations rather than wrap.
    tree->last_incarnation = UINT64_MAX - 1uLL;
    UiA11yNode near_limit = node;
    near_limit.id = 43uLL;
    if (!ui_win_a11y_update(tree,&near_limit,1,NULL,0,old_label,3,0,false)) return 15;
    UiWinUiaNode *limit = uia_node_create(tree,near_limit.id);
    if (!limit || limit->incarnation != UINT64_MAX) return 16;
    UiA11yNode overflow = node;
    overflow.id = 44uLL;
    if (ui_win_a11y_update(tree,&overflow,1,NULL,0,old_label,3,0,false)
        || tree->last_incarnation != UINT64_MAX) return 17;
    // An existing entry can still receive a regular property update.
    if (!ui_win_a11y_update(tree,&node,1,NULL,0,old_label,3,0,false)) return 18;
    if (current->invoke.lpVtbl->Invoke(&current->invoke) != S_OK) return 19;
    if (!ui_win_a11y_update(tree,NULL,0,&near_limit.id,1,NULL,0,0,false)) return 20;
    if (ui_win_a11y_update(tree,&near_limit,1,NULL,0,old_label,3,0,false)
        || limit->invoke.lpVtbl->Invoke(&limit->invoke) != UIA_E_ELEMENTNOTAVAILABLE) return 21;
    (void)node_release_impl(limit);
    printf("counter_exhaustion_refused=1 existing_entry_stable=1\n");
#endif
    (void)node_release_impl(old);
    (void)node_release_impl(current);
    ui_win_a11y_destroy(tree);
    return 0;
}
