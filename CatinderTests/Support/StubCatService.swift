import Foundation
@testable import Catinder

@MainActor
final class StubCatService: CatService {
    var results: [Result<Cat, Error>]
    private(set) var requestedBreeds: [String?] = []
    var holdsRequests = false
    private var held: [CheckedContinuation<Void, Never>] = []

    init(results: [Result<Cat, Error>] = []) {
        self.results = results
    }

    func nextCat(breedID: String?) async throws -> Cat {
        requestedBreeds.append(breedID)
        if holdsRequests {
            await withCheckedContinuation { held.append($0) }
        }
        guard !results.isEmpty else { throw FixtureFailure.unavailable }
        return try results.removeFirst().get()
    }

    func release() {
        guard !held.isEmpty else { return }
        held.removeFirst().resume()
    }
}
