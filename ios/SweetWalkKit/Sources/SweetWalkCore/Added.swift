import Foundation

/// A field that didn't exist when some people last saved. A missing one opens blank, so an update never costs anyone their list or their crate.
@propertyWrapper public struct Added<Value: Blank & Codable & Hashable & Sendable>: Codable, Hashable, Sendable {
    public var wrappedValue: Value
    public init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
    public init(from decoder: any Decoder) throws { wrappedValue = try decoder.singleValueContainer().decode(Value.self) }
    public func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(wrappedValue) }
}
public protocol Blank { static var blank: Self { get } }
extension Array: Blank { public static var blank: [Element] { [] } }

extension KeyedDecodingContainer {
    /// Swift picks this over its own `decode` for every `@Added` field.
    func decode<Value>(_ type: Added<Value>.Type, forKey key: Key) throws -> Added<Value> { try decodeIfPresent(type, forKey: key) ?? Added(wrappedValue: .blank) }
}

/// Something that's only good for a day or so. If this version can't read it, it's left out, and never costs anyone the rest of what's saved.
@propertyWrapper public struct ForNow<Value: Codable & Equatable & Sendable>: Codable, Equatable, Sendable {
    public var wrappedValue: Value?
    public init(wrappedValue: Value?) { self.wrappedValue = wrappedValue }
    public init(from decoder: any Decoder) throws { wrappedValue = try? decoder.singleValueContainer().decode(Value.self) }
    public func encode(to encoder: any Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(wrappedValue) }
}
extension ForNow: Hashable where Value: Hashable {}
extension KeyedDecodingContainer {
    func decode<Value>(_ type: ForNow<Value>.Type, forKey key: Key) throws -> ForNow<Value> { try decodeIfPresent(type, forKey: key) ?? ForNow(wrappedValue: nil) }
}
