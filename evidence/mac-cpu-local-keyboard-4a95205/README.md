# Exact 4a95205 native attempt: NO-GO

Source `4a95205d4b1d9816066c1b58edbeff29fb135a8c`, tree
`d3096341e04c23dcba85f7511f12440c351a86f2` and compiled binary
SHA256 `e57d4a089b0a26129024a7183e8e10a223cb4ce602297550aea033dfd707ee9c`.
One separately authorized own-window launch; retained child was reaped
without forced termination after 669,032,250ns. Exit -6 (assertion abort),
zero stdout and zero success markers. The exact redacted numeric
receipt is [native-receipt.json](native-receipt.json), SHA256
`4949fcbb8f8b71126c7aa4ae82848d416bb4fa95eb57d06f6bc6a395877bf9ad`.
Raw output remains private; the receipt includes byte lengths/hashes.

Fixture asserted the owned nonzero host and own NSWindow successfully,
then failed at probe line 45, `blood_mac_cpu_local_enable(h,77)==1`.
No local presentation, event registration, synthetic event post,
queue dispatch, bitmap transition, refusal, or cleanup assertion was
reached. OS reclaimed the reaped child; programmatic native close
was not witnessed. No user keyboard or external window inspection.

## Source-only diagnosis and bounded next step

The exact staged `shell_mac.m` CPU constructor (line 2423) sets
`s->no_key=true` unconditionally, even for an ordinary standard
keyable constructor request. The private enable predicate (line 3740)
rejects `s->no_key`. This is a deterministic contradiction,
independent of display occlusion, focus timing, event identity or
timestamps. It is not a diagnosis of an environmental failure.
Native enable may have other predicates, but this one alone suffices
to guarantee refusal for the attempted host.

Next, only if separately authorized and reviewed, create a private
synthetic fixture constructor using the same existing MacShell path
and allocate its local owner before reveal. Restrict it to hidden
standard CPU-only non-tabbed type with an explicit fixture window
stamp, and allow key visibility only on that route. Preserve the
unconditional no-key behavior of the public/default CPU constructor.
Do not flip arbitrary existing CPU windows to keyable. Keep raw
content, IME/clipboard/AX, global event and process-action paths
unchanged, and retain exact registered-event identity and
occlusion/visibility/focus gates. Use bounded own-window visibility
wait if necessary, never weaken the predicate or switch other apps.
A typed numeric admission stage would diagnose future refusal
without exposing private output. No retry or new native run occurred.
