import Foundation

struct AppConfiguration {
    enum Scenario: String {
        case success
        case loading
        case failFirst = "fail-first"
    }

    let scenario: Scenario?
    let shouldReset: Bool

    init(environment: [String: String] = ProcessInfo.processInfo.environment) {
        scenario = environment["CATINDER_SCENARIO"].flatMap(Scenario.init(rawValue:))
        shouldReset = environment["CATINDER_RESET"] == "1"
    }

    var failFirst: Bool { scenario == .failFirst }

    @MainActor
    func makeService() -> CatService {
        FixtureCatService(failFirst: failFirst)
    }
}
