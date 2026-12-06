import Foundation

@MainActor
final class BreedFilterStore {
    static let storageKey = "breedFilter.v1"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var current: BreedFilter {
        get {
            defaults.string(forKey: Self.storageKey).flatMap(BreedFilter.init(rawValue:)) ?? .all
        }
        set {
            defaults.set(newValue.rawValue, forKey: Self.storageKey)
        }
    }

    func reset() {
        defaults.removeObject(forKey: Self.storageKey)
    }
}
