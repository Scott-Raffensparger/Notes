import AlarmKit
import Foundation

public struct HourlyMetadata: AlarmMetadata, Hashable, Sendable {
    public var title: String

    public init(title: String) {
        self.title = title
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        title = try container.decode(String.self, forKey: .title)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(title, forKey: .title)
    }

    private enum CodingKeys: String, CodingKey {
        case title
    }
}
