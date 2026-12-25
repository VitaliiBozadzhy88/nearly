import Foundation

public struct BackendConfiguration: Equatable, Sendable {
  public let url: URL
  public let publishableKey: String

  /// Returns nil when the build has no real backend configured. Refuses secret keys outright.
  public init?(url: String?, publishableKey: String?) {
    guard let raw = url?.trimmingCharacters(in: .whitespaces), let parsed = URL(string: raw),
      let host = parsed.host, !host.isEmpty,
      let key = publishableKey?.trimmingCharacters(in: .whitespaces), !key.isEmpty,
      !Self.isSecret(key)
    else { return nil }
    let isLocal = host == "localhost" || host == "127.0.0.1"
    guard parsed.scheme == "https" || (parsed.scheme == "http" && isLocal) else { return nil }
    self.url = parsed
    self.publishableKey = key
  }

  static func isSecret(_ key: String) -> Bool {
    if key.hasPrefix("sb_secret_") { return true }
    // Legacy keys are JWTs with a role claim.
    let parts = key.split(separator: ".")
    guard parts.count == 3 else { return false }
    var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
    payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
    guard let data = Data(base64Encoded: payload),
      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    else { return false }
    return json["role"] as? String != "anon"
  }
}
