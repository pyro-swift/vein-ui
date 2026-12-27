#177 sequential focus scope — portable consumer prerequisite

Source e352886c68e0387c3adca012dbe266e430539a0e (tree 8621363de5ffd9747ee374f97c7d2f4b633263ef), base 5082523bed0dec3a93c7a0f9dbacca91b7866aad.

Actual Table baseline diagnostic (design #36 9751b6a5) demonstrated that the first focus-region API left the table region, browser-selection button and disclosure button as separate sequential stops. Tab from the region entered a descendant. Removing controls would break pointer interaction.

The new opt-in sequential scope uses the existing confirmed snapshot, owner routes and focus request. Only unmodified Tab/Shift+Tab traversal filters scoped descendants; existing direct focus, pointer and semantic actions remain available. Outer scope represents nested scope during sequential navigation. Consumers explicitly opt in and retain all keyboard action routes; the first Table consumer uses Up/Down selection and Left/Right collapse/expand. Existing defaults remain off. No native ABI, renderer or keyboard injection.

Portable result: red refused missing scope fields; green environment 30/30, identity 22/22. Tests exercise forward/reverse, nested direct focus, child activation, region key action, raw Tab, malformed scope missing navigation, unconfirmed/foreign/stale/replaced/disabled cases. Synthetic confirmed latch only, not physical input or display.

Logs SHA256: red 14776ed65f2badaadcf8625a9eef95cfb74f6bcd47914106268e66b4cb64c078; environment 501400d69803eb4e2986e48df7a8a5aa2cb020c562cf6b1c6fd55e9cf3374a73; identity 77c494011faf8cfe82d78f133a8c999b5d10308deb693fb71e69433ea5b40d42.

This is a prerequisite, not complete APG Grid/TreeGrid semantics or native qualification. See [WAI-ARIA Grid pattern](https://www.w3.org/WAI/ARIA/apg/patterns/grid/) and [keyboard interface guidance](https://www.w3.org/WAI/ARIA/apg/practices/keyboard-interface/).
