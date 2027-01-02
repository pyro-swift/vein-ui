# Explicit Radio group

This independent fixture declares four ordinary Button actions in a
named horizontal Row, each with `CompositeSem{role:.Radio,checked:.On|.Off}`
and a caller-controlled selected value. The third member is disabled.
The two modes differ only by whether the existing explicit
`describe_roving_tab` declaration is supplied.

```sh
scripts/web-anchor-flow27.sh --radio-group "$pin27" "$new_evidence"
```

The original predecessor witness reused `web-roving-tab` and
`web-font-roving-tab`, on one compiled Wasm (SHA-256
`8b8c5ee508fbf7865e4d163bb8ec0224f3ecf4b7e17686ca5efab3d27ec7c8ca`).
Direct Scene 1/1 executed both modes. The actual Radio composite On/Off
state was retained; the base logical role was Button. The distinct
legacy `describe_radio` declaration used Role.RadioButton. Native direct
Right/Left/Home/End moved focus to 4/2/1/4 after one activation of Choice 2.
Movement did not select or activate. Tab remained sequential in both modes.

All eight actual Chrome contexts (two declaration modes ×
ordinary/registered-font binder × Canvas 2D/WebGPU) observed Button
roles with no checked attribute. The named group owned only the current
selected Button: Choice 1 initially, Choice 2 after pointer activation.
That member had `aria-pressed=true`. The real focused Button wire
advertised mask 12 (Home and End), but not Left or Right.
Both horizontal routes were unconsumed; Home and End moved focus.
Tab visited 1, 2, 4 and After; reverse from After visited 4. Disabled
Choice 3 was exposed as a disabled Button and was skipped.
The existing ordinary pressed Button and switch remained distinct controls.

This is not proof of a missing native keyboard action or a selected-value
calculation error. The Radio declaration exists, but the predecessor
Web projection and ordinary roving grant do not compose with it.
