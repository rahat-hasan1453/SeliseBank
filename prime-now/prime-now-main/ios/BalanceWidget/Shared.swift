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
  let tint: Color

  static let savers = Account(id: "4135", name: "Smart Savers", whole: "9,70,800", paisa: ".00", tint: Color(0x7A5CE0))
  static let current = Account(id: "2290", name: "Current", whole: "1,25,430", paisa: ".50", tint: Color(0x2A8C8C))
  static let salary = Account(id: "7781", name: "Salary", whole: "48,210", paisa: ".00", tint: Color(0xA8445F))
  static let all = [savers, current, salary]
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
  var whole: String? = nil
  var paisa: String? = nil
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
    .accessibilityLabel(shown ? "Balance \(whole ?? account.whole) taka" : "Balance hidden")
  }

  private var text: Text {
    guard shown else { return Text("৳ ••••••").font(pn(size, .bold)) }
    let main = Text("৳ \(whole ?? account.whole)").font(pn(size, .bold))
    guard showPaisa else { return main }
    return main + Text(paisa ?? account.paisa).font(pn(size * 0.66, .bold)).foregroundColor(.white.opacity(0.55))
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

/// The app's dark frosted card.
struct FrostFill: View {
  var radius: CGFloat = 18
  var streak: Color = Color(0x1E6FD9, 0.42)
  var topGlow: Color? = nil

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    ZStack {
      Color(0x0B1224, 0.55)
      LinearGradient(colors: [.white.opacity(0.128), .white.opacity(0.024)], startPoint: .top, endPoint: .bottom)
      Glow(color: streak, at: UnitPoint(x: 0.4, y: 1.05), radius: 56)
      if let topGlow { Glow(color: topGlow, at: UnitPoint(x: 0.9, y: 0), radius: 60) }
    }
    .clipShape(shape)
    .overlay(shape.strokeBorder(.white.opacity(0.08), lineWidth: 1))
  }
}

/// A quick action from Home: the app's colour icon over its name.
struct ActionTile: View {
  enum Kind {
    case transfer, topup, payments, card, add
    var title: String {
      switch self {
      case .transfer: return "Transfer"
      case .topup: return "Top up"
      case .payments: return "Payments"
      case .card: return "Card payment"
      case .add: return "Add money"
      }
    }
  }

  let kind: Kind

  var body: some View {
    VStack(spacing: 4) {
      ActionIcon(kind: kind)
      Text(kind.title).font(pn(11, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
    }
    .foregroundStyle(.white)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(FrostFill(topGlow: kind == .transfer ? Color(0xD7262E, 0.42) : nil))
  }
}

struct ActionIcon: View {
  let kind: ActionTile.Kind

  var body: some View {
    // The PNGs carry their own glow padding, so they are drawn larger than the slot.
    Group {
      switch kind {
      case .transfer: Asset(name: "ic_transfer", width: 52, height: 52)
      case .topup: Asset(name: "ic_topup", width: 50, height: 50)
      case .payments: Asset(name: "ic_payments", width: 50, height: 50)
      case .card: Asset(name: "ic_card_payment", width: 52, height: 52)
      case .add: Asset(name: "w_add_money", width: 28, height: 24)
      }
    }
    .frame(width: 32, height: 32)
  }
}
