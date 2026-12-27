#177: resume scoped keyboard navigation after direct child focus

Source 168af63f980270680a5864cafee5272b17b2437f, tree 6e5ed71663d2215028ed77d38fbc7665ce1bdb6e, base f26d8d0dd71317bdba61a6455b0e5d227f7c7e49.

Actual Table independently reproduced two failures on the published base: direct row-select Child focus followed by Down, and pointer select followed by commit/confirmed receipt followed by Up. Both native-style synthetic confirmed-latch cases stranded keyboard navigation despite the one-stop Tab sequence.

The focused child receives its ordinary key processing first. An unmodified arrow that did not handle a key or change focus, revision or action may return to its nearest confirmed, same-overlay composite scope, with exact child and scope owner checks and the real existing scoped key binding. Focus moves through the existing request_focus gate and the key runs through the existing route. No synthetic click or action, new handler registry, pointer or host ABI. Editable fields, modified arrows, stale/pending/replaced owners and child-owned key handling are excluded.

Portable red: existing sequential scope test fails on the new direct-child Down assertion. Green: environment 31/31, identity 22/22. New checks cover nearest nested scope, plain outside control, modified/foreign/pending/raw refusal, explicit range child handling wins, field focus and contents remain intact, direct child activation works before navigation, and ordinary Tab order stays unchanged.

Independent actual Table portable replay: 4/4 passed on exact changed production file hashes below (previous 2/4). Both direct and pointer/reconfirmed child-focus regressions now pass, including Shift-Tab/Tab roundtrip. No native physical input, AT, compositor, scanout or custom hover/ring claim.

SHA256 engine/identity.blood 8777c0c5cd6e3febd717317b91032a2efff2487c7c2f0b24176adbf4b433e997; engine/focus_modal.blood aa0c561915ac8841dc016fffdeadae62c3d538f0c80a9815ffe1f815ff5a13fc; fixtures/environment/environment_tests.blood 264730e012fd731753b53533305027b61a96aa513e40b5c01eb6a555cd8e43c4.

Log SHA256 red c307cde64a602b5c6ad24e78c48ebd2bfd0bf491a7cbb0342c1e9d86148e6068; environment e5bc93cacb443dfb67b92f19b2b626ac6582a9e57172dc6b9cef6b33508f8b98; identity 77c494011faf8cfe82d78f133a8c999b5d10308deb693fb71e69433ea5b40d42.
