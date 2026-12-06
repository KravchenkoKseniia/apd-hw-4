import Foundation

enum BreedFilter: String, CaseIterable {
    case all, tabby, siamese

    var breedID: String? {
        switch self {
        case .all: nil
        case .tabby: "tabby"
        case .siamese: "siamese"
        }
    }
}
