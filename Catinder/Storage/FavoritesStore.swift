import Foundation

@MainActor
final class FavoritesStore {
    static let storageKey = "favorites.v1"

    private(set) var cats: [Cat]
    private let defaults: UserDefaults
    private var observers: [() -> Void] = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode([Cat].self, from: data) {
            cats = saved
        } else {
            cats = []
        }
    }

    func add(_ cat: Cat) {
        guard !contains(id: cat.id) else { return }
        cats.append(cat)
        didChange()
    }

    func remove(id: String) {
        cats.removeAll { $0.id == id }
        didChange()
    }

    func contains(id: String) -> Bool {
        cats.contains { $0.id == id }
    }

    func reset() {
        cats = []
        defaults.removeObject(forKey: Self.storageKey)
        observers.forEach { $0() }
    }

    func observe(_ handler: @escaping () -> Void) {
        observers.append(handler)
    }

    private func didChange() {
        if let data = try? JSONEncoder().encode(cats) {
            defaults.set(data, forKey: Self.storageKey)
        }
        observers.forEach { $0() }
    }
}
