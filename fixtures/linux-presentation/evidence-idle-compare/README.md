# Linux visible-idle threshold comparison (#143)

**Scoped GO for the isolated comparison fixture only.** This is not a production
rest policy, physical display, compositor or OS RSS measurement.

Source baseline `d86757d0ef926ac048c4759ab3e37a1c3fa68ac6`.
Exact WSL official source commit `638108ed7addb94e2ca970736a9d9d5037226994`,
tree `3dd94846c11b90d34c9643eb8c1aa417908cb2f0`; the source commit in this
branch has the same tree. Binary SHA-256
`3dc5fd6b69cc48ad1a9ce7e4c0b7caaccb6f25edba51e2aeefe57a852d0cddbb`.
The CPU raster source pin, source hashes and protocol hashes are in
`official-build.json`. Only fixture sources changed.

Run the official isolated comparison:

```sh
CC=clang python3 fixtures/linux-presentation/run_fixture.py --out NEW_DIR \
  --mapping-gauge --cpu-core-source PINNED_BLOOD_GIT --idle-compare
python3 fixtures/linux-presentation/scratch_receipt_test.py
```

## Distinct runs, not pooled

1. **Initial shared compositor NO-GO.** Exact earlier source
   `f4ac8d5c69d89d779730e674e28d10b730092a27`; 4/9 long trials passed
   (one complete trio and 2s in the second). Weston 13.0.0 exited -11 during
   the second 10s trial. Five trials failed; its process group was gone,
   but its private socket remained. The exact isolated socket and lock were
   removed only after process-group disappearance was verified. The preserved
   report remains NO-GO; the bounded compositor log contained only startup,
   not a crash stack. The failure cause is unproven.
2. **Fresh compositor containment diagnostic GO.** Same native binary,
   diagnostic wrapper (SHA-256
   `af8d94cd977649b48ed701302c8ef5f4acc16d0c9e16101f1a1c9c8fbf669ba0`),
   separate process group and private socket per mode. Nine long trials and
   four baseline modes passed, all 13 cleaned up. This is evidence that
   isolation contained the observed failure, not proof of shared-compositor
   root cause. The diagnostic method is separate from the original report.
3. **Final official isolated runner GO.** The comparison runner now uses a
   fresh owned Weston process per mode; ordinary noncomparison execution
   remains unchanged. It fails fast on nonzero exit or bad compositor cleanup,
   checks each receipt, retains timeout partial output, and does not overwrite
   failure status if a private stale socket requires cleanup. One exact native
   run completed 9/9 long trials and 4/4 baseline modes, with 13 clean Weston
   exits, sockets removed, owned groups gone, no manual cleanup or retries.
   The official report validator passed. The 8,192-case native admission
   predicate and 3/3 portable receipt tests passed.

## Official final run only

Three repetitions per lane, rotated order, fixed 640×480 backing and a
common 10 s idle horizon. Only actual native release authorizes reclaim, and
the current compositor-held buffer is retained. Each lane resumes via a
fresh mapping/token and complete checked CPU packet, serial 3 DISPLAYED.

| Lane | Client mapping at idle end (bytes) | Median process CPU during idle (ms) | Median wake to accepted receipt (ms) | Pump calls |
| --- | ---: | ---: | ---: | ---: |
| Control | 2,457,600 | 0.030619 | 30.844047 | 1 |
| 2 s trim | 1,228,800 | 0.159498 | 30.761212 | 2 |
| 10 s trim | 1,228,800 | 0.091969 | 31.017925 | 1 |

The 2 s lane returned the same mapping bytes approximately eight seconds
earlier than 10 s; each preserved current-buffer lifetime. These values
are fixture client mapping ledger bytes, not RSS or total GPU memory.
Process CPU is CLOCK_PROCESS_CPUTIME_ID, not wall time or system CPU.
Pump calls are not kernel wakeups. Wake latency includes client work and
compositor feedback processing; it is not physical scanout or product
latency. Background OS workload was not proven quiescent. Three repetitions
are too few for a production threshold decision. Hidden/unmapped windows,
X11, GPU, production scheduling and shared-compositor robustness remain
unqualified; #143 remains open.

## Evidence integrity

The three JSON receipts are byte-identical to their captured outputs.
The independent source patch and unmodified numeric archive digests are
recorded for traceability:

| Artifact | SHA-256 |
| --- | --- |
| exact tested source patch | `2f8650974086ce010cf8f6509c1649a8d56d646a621bc08fb6ada1106afd8858` |
| initial numeric archive | `84846925c80ff3999b87a56e809ba812aa2c673e2b1fe26b1011ceffb51f7d79` |
| fresh diagnostic numeric archive | `feed647fc9bc0ecb7541a78ee21e94d4cb830debb6e8cfdaa3137f503b79f759` |
| official numeric archive | `0a24b073a5e99498fe47d0135f17720561e3594cee8d45c86cdec7a9f945e7a3` |

Only path-free actual numeric receipts, build metadata and portable summaries
are checked in. No private paths, user workload, desktop captures or native
logs containing host metadata are included.
