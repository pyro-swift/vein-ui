# Package admission with a newer direct semantic role

The direct View declaration in [select-only27](../select-only27/README.md)
does not imply support by the high-level, validated `vein_ui_engine.Node`
interface. Keep its existing allowlist: unsupported composite roles are
rejected before issuing a permit. The confirmed semantic projection also
does not map an unrecognized composite role to a different role.

Run with the two local, pinned release directories:

```sh
scripts/choice-consumer27.sh "$pin27" "$pin26"
```

The same engine package is compiled against the qualified Blood 0.0.26
portable chain, the 0.0.27 portable chain, and the 0.0.27 Web select-only
leaf. The existing choice replay verifies ordinary accepted role, state and
relationship projection; the new typed fixture verifies that rejecting a
select-only declaration cannot replace an accepted owner, introduce a new
action, change a confirmed stamp, or report a different role.

The Web profile is staged unchanged. The test invokes the high-level
package directly; it does not confer native accessibility bridge support or
qualify physical assistive technology.

Observed on macOS arm64: the 0.0.26 portable choice replay passed 6/6;
0.0.27 pristine controls passed 49/49, followed by portable 6/6 and the
unchanged Web select-only leaf 7/7 (including the new rejection witness).
