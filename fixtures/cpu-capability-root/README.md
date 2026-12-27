# Optional CPU paint capability at the application root

A standalone architecture probe for #124. The ordinary entry and explicit CPU entry both use the same common callback-driven body. The CPU host service is provided at the application root; the ordinary entry does not require it. The native C witness is synthetic (host + 1), not a renderer or a window.

Pinned Blood 0.0.22, Windows x86-64, verified on the unmodified three fixture source files with:

```powershell
blood check .
blood build . -o cap-proof.exe
.\cap-proof.exe
```

All exit codes 0. The runtime verifies stock returns None and opt-in returns Some(42). No window, input, renderer, user process, or actual paint authority was exercised. Real Runner route retirement and paint attestation still require a separate native regression.

SHA-256 of the tested Windows working-copy source bytes (CRLF line endings) and binary:
- main.blood: a7de7a14769627f249cd4fe56f21925dd147785bfe582dd3d69c63daf91ed687
- package.blood: 70b7adceaa284713cc7c0a3661fdda96a719fedea5bcc496e0e3ce758433c5d7
- native.c: fbdd1f7c4a2f0c6e3026a4541a7d170cfafb1e695f3ac93da7585f59442bf1ec
- tested binary: 50c231ce9069ce87c10b1bcf1130fe9ba07fa70c113c290d6960384a4f3d02ef
