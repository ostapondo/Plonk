import Foundation

enum ShotPinMode: String, CaseIterable, Codable {
    case still = "static"
    case live = "dynamic"

    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: value) ?? .still
    }

    var title: LocalizedStringResource { self == .still ? .shotPinStatic : .shotPinDynamic }
    var actionTitle: LocalizedStringResource { self == .still ? .shotPinStillAction : .shotPinLiveAction }
}
