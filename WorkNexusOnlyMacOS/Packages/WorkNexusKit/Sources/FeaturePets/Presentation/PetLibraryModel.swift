import CoreDomain
import CoreUI
import Foundation
import Observation

/// The pets installed on this Mac, and the sprite sheet of the one shown. Sheets are read off the main thread, once each:
/// until a pet's sheet is ready (or when it cannot be read) `sheet(for:)` says nil and the TBChat character stands in.
/// Not in the Flutter app.
@MainActor @Observable
public final class PetLibraryModel {
    public private(set) var installed: [InstalledPet] = []
    /// Pets being downloaded, by id.
    public private(set) var installing: Set<String> = []
    /// What went wrong with the last install or removal; nil once one goes through.
    public private(set) var lastError: String?
    private var sheets: [String: PetSpriteSheet] = [:]
    /// The pets whose sheets are kept, the one shown last. A sheet is some 12 MB once read, so only the pet shown and the
    /// one before it stay (to go back to without reading it again), not every pet tried on.
    @ObservationIgnored private var kept: [String] = []
    static let sheetsKept = 2

    @ObservationIgnored private let services: PetsFeature.Services
    @ObservationIgnored private var reading: Set<String> = []
    @ObservationIgnored private var unreadable: Set<String> = []

    public init(services: PetsFeature.Services) {
        self.services = services
        Task { await refresh() }
    }

    public func refresh() async {
        if let pets = await services.listInstalled().value { installed = pets }
    }

    public func isInstalled(_ id: String) -> Bool { installed.contains { $0.id == id } }

    /// The pet in use as the gallery marks it: `id` when that pet is listed here, else nil - the TBChat character, which
    /// is what stands in for a pet that is gone or no longer listed.
    public func shownId(_ id: String?) -> String? { id.flatMap { isInstalled($0) ? $0 : nil } }

    /// The sheet of installed pet `id`; nil for the TBChat character (`id` nil), a pet not installed, or one still being read.
    public func sheet(for id: String?) -> PetSpriteSheet? {
        guard let id, let pet = installed.first(where: { $0.id == id }) else { return nil }
        if let sheet = sheets[id] {
            if kept.last != id { kept.removeAll { $0 == id }; kept.append(id) }   // the one shown is the last to go
            return sheet
        }
        guard !reading.contains(id), !unreadable.contains(id) else { return nil }
        reading.insert(id)
        let url = pet.spritesheetURL
        // Not during the view update that asked: the sheet is published on a later turn of the main actor.
        Task {
            let sheet = await Task.detached(priority: .userInitiated) { PetSpriteSheet(contentsOf: url) }.value
            reading.remove(id)
            if let sheet { keep(sheet, for: id) } else { unreadable.insert(id) }
        }
        return nil
    }

    private func keep(_ sheet: PetSpriteSheet, for id: String) {
        sheets[id] = sheet
        kept.removeAll { $0 == id }
        kept.append(id)
        while kept.count > Self.sheetsKept { sheets[kept.removeFirst()] = nil }
    }

    /// Downloads `pet`; true once it is installed.
    @discardableResult
    public func install(_ pet: CatalogPet) async -> Bool {
        guard !installing.contains(pet.id) else { return false }
        installing.insert(pet.id)
        defer { installing.remove(pet.id) }
        switch await services.install(pet) {
        case .success(let done):
            sheets[done.id] = nil; unreadable.remove(done.id)
            installed.removeAll { $0.id == done.id }
            installed.append(done)
            installed.sort { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
            lastError = nil
            return true
        case .failure(let f):
            lastError = f.message
            Diagnostics.warning("pets", "install \(pet.id) failed: \(f.message)")
            return false
        }
    }

    public func remove(_ id: String) async {
        switch await services.remove(id: id) {
        case .success:
            installed.removeAll { $0.id == id }
            sheets[id] = nil
            kept.removeAll { $0 == id }
            lastError = nil
        case .failure(let f):
            lastError = f.message
        }
    }
}
