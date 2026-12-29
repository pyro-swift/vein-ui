#include <stdio.h>
#include "uia_win.c"

static unsigned calls;
static void record_action(void *ctx, uint32_t action, uint64_t id) {
    (void)ctx;
    if (action == UI_A11Y_ACT_PRESS && id == 42uLL) calls++;
}

#ifdef VEIN_TEST_UIA_INCARNATION
// Force the race after a child relationship is selected, before factory creation.
static bool test_target_race(void) {
    UiWinA11y *tree = ui_win_a11y_create("Owned relationship mock", record_action, NULL);
    if (!tree) return false;
    static const uint8_t labels[] = "RootChild";
    UiA11yNode nodes[2] = {0};
    nodes[0].id = 41uLL;
    nodes[0].role = UI_A11Y_ROLE_GROUP;
    nodes[0].label_len = 4;
    nodes[0].w = 100.0f; nodes[0].h = 100.0f;
    nodes[1].id = 42uLL;
    nodes[1].parent = 41uLL;
    nodes[1].role = UI_A11Y_ROLE_BUTTON;
    nodes[1].label_at = 4; nodes[1].label_len = 5;
    nodes[1].x = 10.0f; nodes[1].y = 10.0f; nodes[1].w = 20.0f; nodes[1].h = 20.0f;
    bool ok = ui_win_a11y_update(tree,nodes,2,NULL,0,labels,9,42uLL,true);
    UiUiaTarget old_target = {0};
    AcquireSRWLockShared(&tree->mu);
    int32_t parent = find_entry_locked(tree,41uLL);
    if (parent >= 0 && tree->entries[parent].first_child >= 0)
        old_target = uia_entry_target(&tree->entries[tree->entries[parent].first_child]);
    ReleaseSRWLockShared(&tree->mu);
    ok = ok && old_target.id == 42uLL && old_target.incarnation != 0uLL;

    ok = ok && ui_win_a11y_update(tree,NULL,0,&nodes[1].id,1,NULL,0,0,false);
    ok = ok && ui_win_a11y_update(tree,&nodes[1],1,NULL,0,labels,9,42uLL,true);
    UiWinUiaNode *late = NULL;
    ok = ok && uia_node_create_bound(tree,old_target,&late) == UIA_E_ELEMENTNOTAVAILABLE && late == NULL;
    if (late) (void)node_release_impl(late);

    UiWinUiaRoot *root = uia_root_create(tree);
    IRawElementProviderFragment *parent_frag = NULL, *child = NULL, *hit = NULL, *focus = NULL;
    bool root_ok = root && root_frag_navigate(&root->frag,NavigateDirection_FirstChild,&parent_frag) == S_OK &&
        parent_frag && CONTAINER_OF(parent_frag,UiWinUiaNode,frag)->node_id == 41uLL;
    bool child_ok = root_ok && node_frag_navigate(parent_frag,NavigateDirection_FirstChild,&child) == S_OK &&
        child && CONTAINER_OF(child,UiWinUiaNode,frag)->node_id == 42uLL &&
        CONTAINER_OF(child,UiWinUiaNode,frag)->incarnation != old_target.incarnation;
    bool hit_ok = root && root_froot_from_point(&root->root,15.0,15.0,&hit) == S_OK && hit &&
        hit != &root->frag && CONTAINER_OF(hit,UiWinUiaNode,frag)->node_id == 42uLL;
    bool focus_ok = root && root_froot_get_focus(&root->root,&focus) == S_OK && focus &&
        CONTAINER_OF(focus,UiWinUiaNode,frag)->node_id == 42uLL;
    if (child_ok && hit_ok && focus_ok) {
        uint64_t current = CONTAINER_OF(child,UiWinUiaNode,frag)->incarnation;
        ok = ok && CONTAINER_OF(hit,UiWinUiaNode,frag)->incarnation == current &&
            CONTAINER_OF(focus,UiWinUiaNode,frag)->incarnation == current;
    }
    if (parent_frag) parent_frag->lpVtbl->Release(parent_frag);
    if (child) child->lpVtbl->Release(child);
    if (hit) hit->lpVtbl->Release(hit);
    if (focus) focus->lpVtbl->Release(focus);
    if (root) (void)root_release_impl(root);
    ui_win_a11y_destroy(tree);
    printf("stale_target_refused=%d root_navigation=%d child_navigation=%d hit=%d focus=%d\n",
           ok,root_ok,child_ok,hit_ok,focus_ok);
    return ok && root_ok && child_ok && hit_ok && focus_ok;
}
#endif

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
    if (!test_target_race()) return 22;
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
