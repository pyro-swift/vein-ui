# Prepared text payload contract (#161, partial)

Source commit `74115872226379cd5bd929ebbe29050d9fa8918d`, tree
`9a4f7f1dcfa8e418197039550c4305eaca8c9e8c`; base
`b139d6b1fc260c88364016af5567ebeed9e0c182`. Blood v0.0.22 pin
`0d07ddcf89721ce27cff19f8a346029fc0f28937` and its usual staged Vein
patch chains were used. The canonical Windows renderer patch is unchanged.

The targeted regression was refused on the previous source because the
resolver was absent. Against the candidate, two selected portable test
cases freshly executed with cached verdicts disabled and both passed.
The first verifies static-only exact bytes, synthetic spliced ranges,
foreign/stale stamps, wrong prefix, out-of-bounds offsets and textless
transition. The second uses a real retained field encoder with synthetic
receipt/focus and CJK preedit; it checks exact spliced bytes and a run
addressing above the declaration boundary. No physical presentation claim.

Source checks passed for MacSession adopt and four submission entrypoints,
and LinuxSession adopt and eight submission entrypoints. The Mac
resource-lifetime application linked successfully but was not launched.
A broader existing test run selected 12 cases, 11 passed and the
existing native headless Metal case failed at MacSession.open before
any frame was submitted; it was not rerun. This is not a qualification
of Mac native behavior. Full Linux package check refused on the
existing ReceiptOutcome Show derive (FrameReceipt lacks Show); targeted
entrypoints checked successfully. No visible or physical window ran.

Windows compatibility/snapshot migration and native headless ink
readback are not included. #161 remains open.
