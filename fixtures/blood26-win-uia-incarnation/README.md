# Windows UIA provider incarnation

Blood 0.0.26's Windows provider stores only a node ID. A held provider survives removal and, when the same ID is added again, can invoke the replacement control. A normal update to a still-live node should not revoke its provider.

The opt-in patch binds each provider to an entry incarnation within its native tree. The existing shared lock protects the check and callback; the counter advances only on insertion, and exhaustion refuses new entries. Existing entry updates retain the incarnation. Provider-specific property, navigation and action lookups reject old incarnations. Root/child navigation, point hit, focus and notification selection capture the ID and incarnation together under the original tree lock. The factory refuses a stale target instead of rebinding it to a recreated ID. No public ABI, renderer or application changes.

From an x64 Visual Studio developer PowerShell 7 prompt with Git, tar and Clang available, run:

```powershell
.\scripts\win-uia-incarnation.ps1 -BloodSource <official-0.0.26-source-checkout>
```

The script makes a disposable pinned archive. It checks the exact source hashes, requires the stale-action RED on stock, applies only the version-bound patch, runs the GREEN provider and overflow tests, and runs the unchanged official `smoke_uia_win.c`. Tests use only a synthetic in-process tree; no visible window, device settings, other application or user input.

This addresses one provider lifetime defect under #126. Actions queued before a native frame changes still require generation fencing. #122 still needs an actual D3D11 presentation witness. Keep the patch separate until a downstream integration decision or equivalent verified upstream fix.
