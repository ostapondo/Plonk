#if PLONK_E2E
import Foundation

enum E2EProfile {
    static let supportDirectory: URL = {
        let files = FileManager.default
        if let path = ProcessInfo.processInfo.environment["PLONK_E2E_PROFILE"], path.hasPrefix("/") {
            let directory = URL(fileURLWithPath: path, isDirectory: true).resolvingSymlinksInPath()
            if directory.lastPathComponent.hasPrefix("plonk-e2e-profile-"),
               files.fileExists(atPath: directory.appendingPathComponent("config.json").path) {
                return directory
            }
        }
        fputs("Plonk E2E requires a prepared temporary profile. Run scripts/test-e2e.sh.\n", stderr)
        exit(2)
    }()
}
#endif
