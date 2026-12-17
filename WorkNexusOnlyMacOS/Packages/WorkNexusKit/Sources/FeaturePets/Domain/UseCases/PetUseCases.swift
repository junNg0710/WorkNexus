import CoreDomain
import Foundation

/// A page of the online catalogue: the search is trimmed, nothing is fetched past the last page, and pets that depict a
/// politician are left out (`HidePoliticalPets`). A page left empty by that is skipped, so the gallery is never handed a
/// blank page with more behind it. Not in the Flutter app.
public struct BrowsePets: Sendable {
    private let catalog: PetCatalogRepository
    private let hide = HidePoliticalPets()
    /// How many pages in a row may be skipped for holding nothing to show.
    static let skipsAtMost = 3

    public init(_ catalog: PetCatalogRepository) { self.catalog = catalog }

    public func callAsFunction(_ query: PetQuery) async -> Outcome<PetCatalogPage> {
        var q = query
        q.text = q.text.trimmingCharacters(in: .whitespacesAndNewlines)
        var skipped = 0
        while true {
            switch await catalog.browse(q) {
            case .failure(let failure): return .failure(failure)
            case .success(var page):
                let fetched = page.pets.count
                page.pets = hide(page.pets)
                guard page.pets.isEmpty, fetched > 0, page.hasMore, skipped < Self.skipsAtMost else { return .success(page) }
                skipped += 1
                q.page = page.page + 1
            }
        }
    }
}

/// The pets on this Mac the app shows: one that depicts a politician (`HidePoliticalPets`), installed before the
/// catalogue left those out or put there by hand, is not listed. So it cannot be picked, and when it was the pet in use
/// the TBChat character stands in. Its files are left where they are. Not in the Flutter app.
public struct ListInstalledPets: Sendable {
    private let library: PetLibraryRepository
    private let hide = HidePoliticalPets()
    public init(_ library: PetLibraryRepository) { self.library = library }

    public func callAsFunction() async -> Outcome<[InstalledPet]> {
        switch await library.list() {
        case .success(let pets): return .success(pets.filter { !hide.hides($0) })
        case .failure(let failure): return .failure(failure)
        }
    }
}

/// Downloads a catalogue pet onto this Mac. Not in the Flutter app.
public struct InstallPet: Sendable {
    private let library: PetLibraryRepository
    public init(_ library: PetLibraryRepository) { self.library = library }

    public func callAsFunction(_ pet: CatalogPet) async -> Outcome<InstalledPet> {
        guard PetID.isSafe(pet.id) else { return .failure(.validation("Invalid pet id", fields: ["id": pet.id])) }
        return await library.install(pet)
    }
}

/// Removes an installed pet. Not in the Flutter app.
public struct RemovePet: Sendable {
    private let library: PetLibraryRepository
    public init(_ library: PetLibraryRepository) { self.library = library }

    public func callAsFunction(id: String) async -> Outcome<Void> {
        guard PetID.isSafe(id) else { return .failure(.validation("Invalid pet id", fields: ["id": id])) }
        return await library.remove(id: id)
    }
}

/// A pet id names a folder on disk: letters, digits, `-`, `_` and `.` only, never `.`/`..`. Not in the Flutter app.
public enum PetID {
    public static func isSafe(_ id: String) -> Bool {
        guard !id.isEmpty, id.count <= 128, id != ".", id != "..", !id.hasPrefix(".") else { return false }
        return id.unicodeScalars.allSatisfy { CharacterSet.alphanumerics.contains($0) && $0.isASCII || "-_.".unicodeScalars.contains($0) }
    }
}
