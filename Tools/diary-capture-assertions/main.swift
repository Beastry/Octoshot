import Foundation

@main
struct DiaryCaptureAssertions {
    @MainActor
    static func main() throws {
        for name in DiaryCaptureScenarios.names {
            try DiaryCaptureScenarios.run(name)
            print("PASS \(name)")
        }
        print("All \(DiaryCaptureScenarios.names.count) diary capture scenarios passed (no XCTest, AX or screen capture).")
    }
}
