# Clipboard and drag transfer decision (#88)

**Decision.** Keep existing text editing. After desktop qualification,
prioritize a same-window copy-only replay with synthetic data. Defer
cross-window and external transfers until the identity, bounded async
read and cancellation tests below pass. This is a research proposal.
It neither reads a clipboard nor registers a drop target.

## Existing boundary

The pinned 0.0.22 Window exposes clipboard_read and clipboard_write for
strings in pkg/ui/window/core.blood. [Tree.set_clipboard_text](../engine/text_ime.blood)
updates scene state only. [Mac](../host_mac/ime_clipboard.blood),
[Windows](../host_win/ime_clipboard.blood) and [Linux](../host_linux/ime_clipboard.blood)
already bridge text selection and edit routes. Keep composition,
selection, keyboard editing and pointer dispatch in #9–#12.
[CaptureOwner and route_input](../engine/input.blood) bind a gesture to
a live displayed owner. [Presented snapshots](../engine/presented.blood)
identify the target. Neither authority grants access to foreign bytes,
a file path, a delayed provider or another window's selection.

## Host negotiation

| Host | Offer and completion |
|---|---|
| AppKit | Register accepted [pasteboard types](https://developer.apple.com/documentation/appkit/nspasteboard). During [drag destination callbacks](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/DragandDrop/Concepts/dragdestination.html) intersect the offered mask with local operations, validate again at drop, cancel on exit or refusal and release temporary data. File URLs and promised files require separate user-directed handling. |
| Win32 | The UI thread initializes OLE and pumps messages for [registered HWND targets](https://learn.microsoft.com/en-us/windows/win32/api/ole2/nf-ole2-registerdragdrop). [DoDragDrop](https://learn.microsoft.com/en-us/windows/win32/api/ole2/nf-ole2-dodragdrop) can reenter the host. Retain IDataObject only while required, release storage media and revoke the target before destruction. Handle busy [clipboard ownership and delayed rendering](https://learn.microsoft.com/en-us/windows/win32/dataxchg/clipboard-operations). [Shell virtual files](https://learn.microsoft.com/en-us/windows/win32/shell/datascenarios) can be streams, so a filename cannot establish local access. |
| Wayland | Follow [seat data-device offers](https://wayland.freedesktop.org/docs/html/apa.html). Require the relevant input serial, match surface and offer, negotiate MIME and actions at supported protocol versions, read the transfer pipe asynchronously, close descriptors on every path and finish only after a successful drop. Honor leave, replaced selection and cancelled source. No background polling. |
| X11 | [XDND](https://www.freedesktop.org/wiki/Specifications/XDND/) negotiates target, action, position and completion. [ICCCM selections](https://www.x.org/releases/current/doc/xorg-docs/icccm/icccm.html) require a live owner and timestamp. Distinguish CLIPBOARD from PRIMARY and XdndSelection. Bound incremental property transfers, acknowledge chunks, time out on owner loss and clean up temporary properties. |
| Browser | Keep [async Clipboard](https://www.w3.org/TR/clipboard-apis/) behind secure-context, permission and gesture checks. Use [DataTransfer](https://html.spec.whatwg.org/multipage/dnd.html) only in permitted event phases. Enumerate types before drop, take allowed items during drop, and retain only an explicit bounded request. Browser denial or navigation cancels the operation. |

## Proposed owner and lifetime rules

1. Start from an accepted action or pointer route. Mint an opaque
   one-use OfferId scoped to session, window, generation and sequence.
   Snapshot public type names, item counts and allowed operations only.
   Expose no host pointers or file handles. End scene capture once a
   native drag owns the gesture. Never synthesize a click on return.
2. Hit-test the destination through its own confirmed stamp and backing
   transform. Bind the request to destination owner, record key,
   incarnation and expected model revision. A changed stamp requires
   fresh acceptance. A replacement, modal block, lost focus for paste,
   hidden or closed owner cancels the pending request.
3. Start with plain UTF-8 text only. Proposed limits are one outstanding
   read per window, 16 types, 16 items, 1 MiB aggregate and five seconds
   per read. Count actual chunks before allocation. Reject malformed text,
   embedded NUL, unknown MIME, excess data and expired offers. Treat URI
   lists, HTML, file names and promises as untrusted metadata. Never read
   a file automatically. A future file request needs a separately chosen
   item, explicit access and its own size limit.
4. Deliver one immutable validated payload on the owner queue. Recheck
   source for internal transfers and destination revision before applying
   one normal model transaction. Only a confirmed frame replaces visible
   authority. A dropped frame cannot acknowledge a move. Keep external
   operations copy-only where durable acknowledgement is unavailable.
   Internal move requires explicit negotiation, a destination commit,
   a matching source revision and idempotent deletion. Never delete on
   timeout, stale callback, cancellation or uncertain completion.
5. Complete once with Copied, Moved, Denied, Unsupported, Busy, Invalid,
   TooLarge, Stale, Cancelled, Timeout or HostLost. Free offers and leases
   on every terminal path. Do not log payloads. Keep keyboard copy/paste
   available when drag is unsupported and its own permission allows it.

## Ordered evidence

Use an in-memory offer with duplicate, reordered, missing and oversized
chunks first. Exercise clipping, scrolling and stale reuse after resize.
Next use two owned windows and a generated file in a disposable directory.
Check sender death, receiver close, dropped presentation, source mutation,
and exactly-once completion with zero outstanding resources. Only then
consider opt-in interop with an isolated OS account or browser profile and
a cooperating test app. Record protocol, operation, byte count and result.
A replay cannot qualify OS interop or authorize using a user's clipboard.
