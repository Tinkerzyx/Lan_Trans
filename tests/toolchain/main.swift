// Verify the native language boundary before introducing a portable engine.
let expected = "LanTrans 中文互传 👋 / UTF-8"
let copied = expected.utf8CString.withUnsafeBufferPointer { bytes in
    LT_ProbeCopyUtf8(bytes.baseAddress, bytes.count - 1)
}
guard let copied else { fatalError("C++ did not return the UTF-8 buffer") }
defer { LT_ProbeFree(copied) }
guard String(cString: copied) == expected else { fatalError("UTF-8 was changed across the C ABI") }
guard LT_ProbeCopyUtf8(nil, 1) == nil else { fatalError("Invalid buffer accepted") }
guard let empty = LT_ProbeCopyUtf8(nil, 0) else { fatalError("Empty buffer rejected") }
LT_ProbeFree(empty)
print("PASS Swift -> C ABI -> C++ -> Swift: \(expected)")
