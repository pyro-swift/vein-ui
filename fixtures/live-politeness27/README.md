# Polite live status

Use the existing `View.describe_live_polite()` on a visible, stable ordinary
button or label along with its explicit `View.describe` value. This opt-in Web
profile transports that value as a passive semantic-owner record. It does
not add an input target, substitute a label, or derive a message from an
unmarked description or removal.

The first admitted value is silent. On subsequent accepted frames for the
same owner, changed nonempty values go to the existing polite announcer;
unchanged values, an accepted clear, and a retired owner are silent. A changed
value after an accepted empty value can be announced again. The host
coalesces changes admitted in the same turn. Rejected presentation and restart
do not publish unaccepted or initial values. This is not a general queued
event API: a consumer that wants to say an entry was removed must supply
that message explicitly on a surviving visible status owner.

Run `scripts/web-anchor-flow27.sh --live-status BLOOD_0_0_27_PIN NEW_EVIDENCE_DIR`
with the existing local Chrome and Playwright installations. The ordinary
and registered-font hosts use the same compiled Wasm. The independent public
fixture checks actual focus and accepted state, the live-region DOM mutation
sequence, duplicate declarations, unrelated redraws, a disabled action,
explicit removal status, hide/show, clear, same-turn changes, rejected
presentation recovery, restart, and the existing select-only relation with
no structural groups present. Strict wire negatives and the preceding host
refusal are separate from actual announcement behavior.

DOM mutations are a bounded observable result, not evidence of screen-reader
speech, assistive-device scheduling, or native platform announcements. No
native host or renderer contract is changed by this Web profile.
