// Run only with the patched producer's live entry point disabled.
func check(_ status: AXError, _ raw: CFTypeRef?, _ expected: String, _ observation: String?) {
    let result = try? fieldObservation(status, raw, expected: expected)
    precondition(result == observation, "Unexpected AX observation for status \(status.rawValue)")
}

check(.success, "" as CFString, "", "value=[]")
check(.success, "Worker " as CFString, "Worker ", "value=[Worker ]")
check(.success, nil, "", nil)
check(.success, 0 as NSNumber, "", nil)
check(.success, "Worker" as CFString, "Worker ", nil)
check(.noValue, nil, "", "value=unavailable(.noValue)")
check(.noValue, nil, "Worker", nil)
check(.noValue, "" as CFString, "", nil)
for status: AXError in [.cannotComplete, .attributeUnsupported, .invalidUIElement, .failure] {
    check(status, nil, "", nil)
    check(status, "Worker" as CFString, "Worker", nil)
}
print("E01 AX readback checks passed")
