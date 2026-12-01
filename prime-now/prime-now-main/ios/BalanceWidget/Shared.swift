import AppIntents
import SwiftUI
import UIKit
import WidgetKit

// Demo data, the same figures as the app's Home (home_frost.dart).
struct Account: Identifiable {
  let id: String  // last four digits
  let name: String
  let whole: String
  let paisa: String

  static let savers = Account(id: "4135", name: "Smart Savers", whole: "9,70,800", paisa: ".00")
}

// MARK: - Show / hide

/// Balances start hidden; each widget remembers what the user chose.
enum BalanceStore {
  static func isShown(_ widget: String) -> Bool { UserDefaults.standard.bool(forKey: "shown.\(widget)") }
  static func toggle(_ widget: String) { UserDefaults.standard.set(!isShown(widget), forKey: "shown.\(widget)") }
}

struct ToggleBalanceIntent: AppIntent {
  static var title: LocalizedStringResource = "Show or hide balance"
  static var isDiscoverable: Bool = false

  @Parameter(title: "Widget") var widget: String

  init() {}
  init(_ widget: String) { self.widget = widget }

  func perform() async throws -> some IntentResult {
    BalanceStore.toggle(widget)
    return .result()
  }
}

struct BalanceEntry: TimelineEntry {
  let date: Date
  let shown: Bool
}

struct BalanceProvider: TimelineProvider {
  let widget: String

  func placeholder(in context: Context) -> BalanceEntry { BalanceEntry(date: .now, shown: false) }

  func getSnapshot(in context: Context, completion: @escaping (BalanceEntry) -> Void) {
    completion(BalanceEntry(date: .now, shown: BalanceStore.isShown(widget)))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<BalanceEntry>) -> Void) {
    completion(Timeline(entries: [BalanceEntry(date: .now, shown: BalanceStore.isShown(widget))], policy: .never))
  }
}

// MARK: - Look (lib/design_system/tokens/pn_frost.dart)

extension Color {
  init(_ hex: UInt32, _ opacity: Double = 1) {
    self.init(
      .sRGB,
      red: Double((hex >> 16) & 0xFF) / 255,
      green: Double((hex >> 8) & 0xFF) / 255,
      blue: Double(hex & 0xFF) / 255,
      opacity: opacity)
  }

  static let canvas = Color(0x040716)
  static let ink = Color(0x0B1230)
  static let soft = Color(0xCBCBCB)
  static let muted = Color.white.opacity(0.5)
}

enum Weight: String {
  case regular = "Regular", medium = "Medium", semibold = "SemiBold", bold = "Bold"
}

/// Urbanist; ৳ falls back to Noto Sans Bengali, as in the app.
func pn(_ size: CGFloat, _ weight: Weight = .medium) -> Font {
  let bengali = UIFontDescriptor(fontAttributes: [
    .name: weight == .regular ? "NotoSansBengali-Regular" : "NotoSansBengali-SemiBold"
  ])
  let descriptor = UIFontDescriptor(fontAttributes: [.name: "Urbanist-\(weight.rawValue)", .cascadeList: [bengali]])
  return Font(UIFont(descriptor: descriptor, size: size))
}

struct Asset: View {
  let name: String
  let width: CGFloat
  let height: CGFloat

  var body: some View {
    Image(uiImage: UIImage(named: name) ?? UIImage())
      .resizable()
      .scaledToFit()
      .frame(width: width, height: height)
  }
}

/// "৳ 9,70,800.00", or dots while hidden. Tapping it toggles too.
struct Amount: View {
  let widget: String
  let shown: Bool
  var account: Account = .savers
  let size: CGFloat
  var showPaisa = true

  var body: some View {
    Button(intent: ToggleBalanceIntent(widget)) {
      text
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .foregroundStyle(.white)
        .contentTransition(.numericText())
        .frame(height: size * 1.2)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(shown ? "Balance \(account.whole) taka" : "Balance hidden")
  }

  private var text: Text {
    guard shown else { return Text("৳ ••••••").font(pn(size, .bold)) }
    let main = Text("৳ \(account.whole)").font(pn(size, .bold))
    guard showPaisa else { return main }
    return main + Text(account.paisa).font(pn(size * 0.66, .bold)).foregroundColor(.white.opacity(0.55))
  }
}

struct EyeGlyph: View {
  let shown: Bool
  var size: CGFloat = 18

  var body: some View {
    Asset(name: "w_eye", width: size, height: size)
      .overlay {
        if !shown {
          Capsule().fill(.white).frame(width: 1.6, height: size * 1.15).rotationEffect(.degrees(-45))
        }
      }
  }
}

struct EyeButton: View {
  let widget: String
  let shown: Bool
  var side: CGFloat = 34

  var body: some View {
    Button(intent: ToggleBalanceIntent(widget)) {
      EyeGlyph(shown: shown, size: side * 0.53)
        .frame(width: side, height: side)
        .background(Circle().fill(.white.opacity(0.07)))
        .overlay(Circle().strokeBorder(.white.opacity(0.18), lineWidth: 1))
    }
    .buttonStyle(.plain)
    .accessibilityLabel(shown ? "Hide balance" : "Show balance")
  }
}

/// A soft round light, placed by unit point.
struct Glow: View {
  let color: Color
  let at: UnitPoint
  let radius: CGFloat

  var body: some View {
    RadialGradient(colors: [color, color.opacity(0)], center: at, startRadius: 0, endRadius: radius)
  }
}

/// A quick action on Wallet large: the app's colour icon in a round glass
/// button, its name below. Widgets can't blur what is behind them, so the
/// glass is drawn: a faint fill, a lit rim and a soft shadow.
struct ActionButton: View {
  enum Kind {
    case transfer, topup, payments, add

    var title: String {
      switch self {
      case .transfer: return "Transfer"
      case .topup: return "Top up"
      case .payments: return "Payments"
      case .add: return "Add money"
      }
    }
  }

  let kind: Kind

  var body: some View {
    VStack(spacing: 6) {
      icon
        .frame(width: 58, height: 58)
        .background(GlassCircle())
      Text(kind.title).font(pn(11, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
    }
    .foregroundStyle(.white)
    .frame(maxWidth: .infinity)
  }

  // The PNGs carry different transparent padding; these sizes give equal glyphs.
  @ViewBuilder private var icon: some View {
    switch kind {
    case .transfer: Asset(name: "ic_transfer", width: 53, height: 53)
    case .topup: Asset(name: "ic_topup", width: 72, height: 72)
    case .payments: Asset(name: "ic_payments", width: 66, height: 66)
    case .add: Asset(name: "w_add_money", width: 29, height: 25)
    }
  }
}

struct GlassCircle: View {
  var body: some View {
    Circle()
      .fill(LinearGradient(colors: [.white.opacity(0.14), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom))
      .overlay(
        Circle().strokeBorder(
          LinearGradient(
            colors: [.white.opacity(0.42), .white.opacity(0.08), .white.opacity(0.18)],
            startPoint: .topLeading, endPoint: .bottomTrailing),
          lineWidth: 1)
      )
      .shadow(color: .black.opacity(0.28), radius: 7, y: 4)
  }
}
