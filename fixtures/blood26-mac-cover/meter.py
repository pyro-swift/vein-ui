"""Diagnostic counters only, in a fresh disposable Blood archive."""
from pathlib import Path
import sys

if Path(".git").exists() or not Path("sample/driver.m").is_file():
    sys.exit("Expected the disposable cover fixture")
if sys.argv[1:] not in (["stock"], ["receipts"]):
    sys.exit("Expected stock or receipts")


def insert(file, anchor, lines):
    path = Path('pkg/ui', file)
    src = path.read_text()
    if src.count(anchor) != 1:
        sys.exit(f"unexpected {file}")
    path.write_text(src.replace(anchor, anchor + lines))


insert("mac/metal_mac.m", """        if (!use_offscreen) {
            release_windowed_offscreen(m, false);
""", """            extern uint64_t cover_submit(void);
            extern void cover_result(double, uint64_t);
            uint64_t sample_value = cover_submit();
            [drawable addPresentedHandler:^(id<MTLDrawable> d) { cover_result(d.presentedTime, sample_value); }];
""")

if sys.argv[1] == "receipts":
    insert("host/abi.blood", "pub extern service MacReceiptHost {\n",
           '    fn retry(settled: u8) = "blood_mac_cover_retry"\n')
    insert("host/abi.blood", "pub extern service MacReceiptHost {\n",
           '    fn published() = "blood_mac_cover_published"\n')
    insert("app/runner.blood", "        let _=lw.sh.push_a11y(lw.session.scene.a11y)\n",
           '        ui.MacReceiptHost.published()\n')
    insert("app/runner.blood", "        // One explicit later draw; no successful presentation is fabricated.\n",
           '        ui.MacReceiptHost.retry(if settled { 1u8 } else { 0u8 })\n')
    insert("mac/shell_mac.m", "    if (!isfinite(backing) || backing <= 0 || backing != s->trace_backing) return;\n",
           '    extern void cover_accept(uint64_t);\n    cover_accept(presented_ns);\n')

    if "wake_on_exposure" in Path("pkg/ui/mac/shell_mac.m").read_text():
        insert("mac/shell_mac.m", "    s->wake_on_exposure = 0;\n    post_wakeup_event();\n",
               '    fprintf(stderr, "Exposure wake\\n");\n')
