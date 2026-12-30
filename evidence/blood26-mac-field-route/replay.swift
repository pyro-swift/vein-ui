// E01 only. Run serially in an isolated, already authorized Mac session.
import AppKit
import ApplicationServices

enum ReplayError: Error { case authorization, stage, window, focus, key, readback }

func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
    return value
}

func trial(_ stage: URL, wait: Int, phase: Int) throws {
    let root = try String(contentsOf: stage.appendingPathComponent("ws/kit_window_root/main.blood"), encoding: .utf8)
    guard root.contains("kit_window_process_exam.initial()") else { throw ReplayError.stage }
    let table = try String(contentsOf: stage.appendingPathComponent("ws/kit/table_outline.blood"), encoding: .utf8)
    let profile = table.contains("TABLE_OUTLINE:bool=true") ? "outline" : "ordinary"
    let child = Process()
    child.currentDirectoryURL = stage
    child.executableURL = stage.appendingPathComponent("kit-consumer")
    try child.run()
    defer {
        if child.isRunning { child.terminate() }
        child.waitUntilExit()
    }

    Thread.sleep(forTimeInterval: 1.3)
    guard child.isRunning else { throw ReplayError.window }
    let pid = child.processIdentifier
    let app = AXUIElementCreateApplication(pid)
    guard let windows = attribute(app, "AXWindows") as? [AXUIElement], windows.count == 1,
          attribute(windows[0], "AXTitle") as? String == "Process monitor exam" else { throw ReplayError.window }

    func searchField() throws -> AXUIElement {
        guard child.isRunning, let value = attribute(app, "AXFocusedUIElement"),
              CFGetTypeID(value) == AXUIElementGetTypeID() else { throw ReplayError.focus }
        let field = value as! AXUIElement
        var owner: pid_t = 0
        guard AXUIElementGetPid(field, &owner) == .success, owner == pid,
              attribute(field, "AXRole") as? String == "AXTextField",
              attribute(field, "AXDescription") as? String == "Search jobs" else { throw ReplayError.focus }
        return field
    }

    func post(_ key: CGKeyCode, _ text: String? = nil) throws {
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down),
                  child.isRunning else { throw ReplayError.key }
            event.flags = text == "W" ? .maskShift : []
            if let text {
                let units = Array(text.utf16)
                event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            }
            event.postToPid(pid)
        }
    }

    for _ in 0..<5 {
        try post(48)
        Thread.sleep(forTimeInterval: 0.23)
    }
    _ = try searchField()
    Thread.sleep(forTimeInterval: Double(phase) / 1000)
    let query = "Worker 0"
    var offsets = [Int]()
    let start = ProcessInfo.processInfo.systemUptime
    for (key, character) in zip([13, 31, 15, 40, 14, 15, 49, 29], query) {
        _ = try searchField()
        offsets.append(Int((ProcessInfo.processInfo.systemUptime - start) * 1000))
        try post(CGKeyCode(key), String(character))
        Thread.sleep(forTimeInterval: Double(wait) / 1000)
    }
    Thread.sleep(forTimeInterval: 0.75)
    guard let value = attribute(try searchField(), "AXValue") as? String else { throw ReplayError.readback }
    let known = [query, "Worke 0", "orker 0", "Worer 0", "Wrkr 0"]
    print("result", profile, wait, phase, offsets, "match", value == query, "read", known.contains(value) ? value : "<other>")
    fflush(stdout)
}

do {
    let stages = CommandLine.arguments.dropFirst()
    guard (1...2).contains(stages.count) else { throw ReplayError.stage }
    guard AXIsProcessTrusted(), CGPreflightPostEventAccess() else { throw ReplayError.authorization }
    for phase in [0, 145] {
        for wait in [320, 120, 550] {
            for stage in stages { try trial(URL(fileURLWithPath: stage), wait: wait, phase: phase) }
        }
    }
} catch {
    fputs("Incomplete E01 trial: \(error)\n", stderr)
    exit(1)
}
