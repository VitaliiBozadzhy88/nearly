import Foundation

/// Brand colours as plain values, so contrast is covered by unit tests rather than by eye.
public struct ColorToken: Equatable, Sendable {
  public let light: UInt32
  public let dark: UInt32

  public init(light: UInt32, dark: UInt32) {
    self.light = light
    self.dark = dark
  }

  public static func components(_ hex: UInt32) -> (red: Double, green: Double, blue: Double) {
    (Double((hex >> 16) & 0xFF) / 255, Double((hex >> 8) & 0xFF) / 255, Double(hex & 0xFF) / 255)
  }

  /// WCAG 2 contrast ratio.
  public static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
    func luminance(_ hex: UInt32) -> Double {
      func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
      let c = components(hex)
      return 0.2126 * linear(c.red) + 0.7152 * linear(c.green) + 0.0722 * linear(c.blue)
    }
    let (x, y) = (luminance(a), luminance(b))
    return (max(x, y) + 0.05) / (min(x, y) + 0.05)
  }
}

public enum Palette {
  /// Warm Ivory / Deep Navy.
  public static let background = ColorToken(light: 0xFAF6EF, dark: 0x0F1626)
  public static let surface = ColorToken(light: 0xFFFFFF, dark: 0x1A2338)
  public static let textPrimary = ColorToken(light: 0x141B2D, dark: 0xF7F2E9)
  public static let textSecondary = ColorToken(light: 0x55607A, dark: 0xB3BBCC)
  /// Champagne: decoration only, never text on a light background.
  public static let accentDecor = ColorToken(light: 0xC9A96A, dark: 0xD9BE86)
  /// Muted Coral, darkened in light mode until it is legible as text.
  public static let signal = ColorToken(light: 0xB04A3C, dark: 0xF0937F)
  public static let buttonFill = ColorToken(light: 0x141B2D, dark: 0xF7F2E9)
  public static let buttonLabel = ColorToken(light: 0xFAF6EF, dark: 0x141B2D)
  public static let error = ColorToken(light: 0xA8261C, dark: 0xFF9C8F)
  public static let success = ColorToken(light: 0x1F6B4A, dark: 0x7FD1A8)
}
