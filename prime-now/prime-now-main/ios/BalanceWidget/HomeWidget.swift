import SwiftUI
import WidgetKit

/// Version 2: the app's Home in small — account chip and balance.
struct HomeBalanceWidget: Widget {
  static let id = "HomeBalance"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: Self.id, provider: BalanceProvider(widget: Self.id)) { entry in
      HomeBalanceView(shown: entry.shown)
        .containerBackground(for: .widget) {
          ZStack {
            Color(0x0A0F22)
            Glow(color: Color(0x3A5AA8, 0.55), at: UnitPoint(x: 0.1, y: 0.1), radius: 210)
            Glow(color: Color(0x4A3A8C, 0.40), at: UnitPoint(x: 0.95, y: 0.25), radius: 190)
            LinearGradient(colors: [.clear, .canvas], startPoint: .center, endPoint: .bottom)
          }
        }
    }
    .configurationDisplayName("Balance")
    .description("The Home screen balance at a glance.")
    .supportedFamilies([.systemSmall, .systemMedium])
    .contentMarginsDisabled()
  }
}

private struct HomeBalanceView: View {
  @Environment(\.widgetFamily) private var family
  let shown: Bool

  var body: some View {
    if family == .systemMedium {
      header(amountSize: 40).frame(maxHeight: .infinity)
    } else {
      small.frame(maxHeight: .infinity)
    }
  }

  private var small: some View {
    VStack(spacing: 3) {
      Button(intent: ToggleBalanceIntent(HomeBalanceWidget.id)) {
        HStack(spacing: 8) {
          Text("•••• 4135").font(pn(12, .semibold))
          EyeGlyph(shown: shown, size: 15)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.black.opacity(0.2)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.5), lineWidth: 1))
      }
      .buttonStyle(.plain)
      .padding(.bottom, 14)
      Text("Available Balance").font(pn(12)).foregroundStyle(Color.soft)
      Amount(widget: HomeBalanceWidget.id, shown: shown, size: 28, showPaisa: false)
      Text("Smart Savers").font(pn(10.5)).foregroundStyle(Color.muted)
    }
    .padding(.horizontal, 12)
  }

  private func header(amountSize: CGFloat) -> some View {
    VStack(spacing: 3) {
      // The whole chip toggles, as on Home.
      Button(intent: ToggleBalanceIntent(HomeBalanceWidget.id)) {
        HStack(spacing: 8) {
          Text("••••••• 4135").font(pn(12, .semibold))
          Text("Smart Savers").font(pn(12)).foregroundStyle(Color.soft)
          EyeGlyph(shown: shown, size: 16)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .frame(height: 32)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(.black.opacity(0.2)))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(.white.opacity(0.5), lineWidth: 1))
      }
      .buttonStyle(.plain)
      .padding(.bottom, 5)
      Text("Available Balance").font(pn(12.5)).foregroundStyle(Color.soft)
      Amount(widget: HomeBalanceWidget.id, shown: shown, size: amountSize)
    }
    .padding(.horizontal, 16)
  }
}
