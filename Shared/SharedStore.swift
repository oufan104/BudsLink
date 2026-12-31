import Foundation

public enum SharedStore {
    private static let stateKey = "budslink.shared.state.v1"
    private static let uuidKey = "budslink.shared.peripheral_uuid.v1"

    private static var candidateGroupIDs: [String] {
        var ids: [String] = ["group.com.oufan.budslink"]
        if let bundleID = Bundle.main.bundleIdentifier {
            let baseID = bundleID.hasSuffix(".widgets")
                ? String(bundleID.dropLast(".widgets".count))
                : bundleID
            let derived = "group.\(baseID)"
            if !ids.contains(derived) {
                ids.insert(derived, at: 0)
            }
        }
        return ids
    }

    public static var defaults: UserDefaults {
        for groupID in candidateGroupIDs {
            if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) != nil,
               let suite = UserDefaults(suiteName: groupID) {
                return suite
            }
        }
        return UserDefaults.standard
    }

    public static func loadState() -> BudsState {
        guard let data = defaults.data(forKey: stateKey),
              let decoded = try? JSONDecoder().decode(BudsState.self, from: data) else {
            return .initial
        }
        return decoded
    }

    public static func saveState(_ state: BudsState) {
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: stateKey)
        }
        if let uuid = state.peripheralUUID, !uuid.isEmpty {
            defaults.set(uuid, forKey: uuidKey)
        }
    }

    public static func savedPeripheralUUID() -> UUID? {
        guard let raw = defaults.string(forKey: uuidKey) else { return nil }
        return UUID(uuidString: raw)
    }

    public static func savePeripheralUUID(_ uuid: UUID) {
        defaults.set(uuid.uuidString, forKey: uuidKey)
    }
}
