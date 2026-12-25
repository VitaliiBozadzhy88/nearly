import NearlyCore
import SwiftUI
import UIKit

extension Color {
  init(_ token: ColorToken) {
    self.init(
      uiColor: UIColor { traits in
        let c = ColorToken.components(traits.userInterfaceStyle == .dark ? token.dark : token.light)
        return UIColor(red: c.red, green: c.green, blue: c.blue, alpha: 1)
      })
  }

  static let nearlyBackground = Color(Palette.background)
  static let nearlySurface = Color(Palette.surface)
  static let nearlyText = Color(Palette.textPrimary)
  static let nearlySecondary = Color(Palette.textSecondary)
  static let nearlyChampagne = Color(Palette.accentDecor)
  static let nearlySignal = Color(Palette.signal)
  static let nearlyButton = Color(Palette.buttonFill)
  static let nearlyButtonLabel = Color(Palette.buttonLabel)
  static let nearlyError = Color(Palette.error)
  static let nearlySuccess = Color(Palette.success)
}

enum Spacing {
  static let s: CGFloat = 8
  static let m: CGFloat = 16
  static let l: CGFloat = 24
  static let xl: CGFloat = 40
}

struct NearlyPrimaryButtonStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.headline)
      .multilineTextAlignment(.center)
      .frame(maxWidth: .infinity, minHeight: 50)
      .padding(.horizontal, Spacing.m)
      .foregroundStyle(Color.nearlyButtonLabel)
      .background(Color.nearlyButton, in: RoundedRectangle(cornerRadius: 14))
      .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
  }
}

extension ButtonStyle where Self == NearlyPrimaryButtonStyle {
  static var nearlyPrimary: NearlyPrimaryButtonStyle { NearlyPrimaryButtonStyle() }
}
