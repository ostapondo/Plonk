import Foundation

enum ShotScrollMode: String, Codable, CaseIterable {
    case manual
    case automatic

    var title: LocalizedStringResource { self == .manual ? .shotScrollManual : .shotScrollAutomatic }
    var other: Self { self == .manual ? .automatic : .manual }
}
