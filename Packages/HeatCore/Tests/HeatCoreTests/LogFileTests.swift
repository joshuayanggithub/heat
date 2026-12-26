import XCTest
@testable import HeatCore

final class LogFileTests: XCTestCase {
    func testAnUnreadableFileIsCopiedBeforeItCanBeOverwritten() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("strength.json")
        XCTAssertEqual(StrengthLog.read(url), StrengthLog())                       // no file: no copy
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: dir.path).count, 0)
        try Data("{\"sessions\": [{\"half".utf8).write(to: url)
        XCTAssertEqual(StrengthLog.read(url), StrengthLog())
        try StrengthLog().write(url)
        let copy = try XCTUnwrap(FileManager.default.contentsOfDirectory(atPath: dir.path).first { $0.contains("unreadable") })
        XCTAssertEqual(try String(contentsOf: dir.appendingPathComponent(copy), encoding: .utf8), "{\"sessions\": [{\"half")
    }
}
