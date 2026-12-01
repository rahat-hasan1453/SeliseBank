import SwiftUI
import WidgetKit

/// Version 1: the card pocket from the app's My Cards.
struct WalletWidget: Widget {
  static let id = "WalletBalance"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: Self.id, provider: BalanceProvider(widget: Self.id)) { entry in
      WalletView(shown: entry.shown)
        .containerBackground(for: .widget) {
          ZStack {
            LinearGradient(colors: [Color(0x121A30), Color(0x080C1B), .canvas], startPoint: .top, endPoint: .bottom)
            Glow(color: Color(0x344E8C, 0.45), at: UnitPoint(x: 0.85, y: 0), radius: 200)
          }
        }
    }
    .configurationDisplayName("Wallet")
    .description("Your balance in the card pocket.")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    .contentMarginsDisabled()
  }
}

private struct WalletView: View {
  @Environment(\.widgetFamily) private var family
  let shown: Bool

  var body: some View {
    if family == .systemSmall {
      small
    } else {
      wide
    }
  }

  private var small: some View {
    GeometryReader { geo in
      ZStack(alignment: .top) {
        PeekCard(tag: "Credit", number: nil, a: Color(0xA8445F), b: Color(0x5A1A2C), large: false)
          .padding(.horizontal, 15)
          .padding(.top, 9)
        PeekCard(tag: "Debit", number: nil, a: Color(0x7A5CE0), b: Color(0x2A8C8C), large: false)
          .padding(.horizontal, 8)
          .padding(.top, 31)
        VStack(spacing: 0) {
          Spacer(minLength: 0)
          VStack(spacing: 2) {
            HStack(alignment: .top) {
              VStack(alignment: .leading, spacing: 0) {
                Text("Smart Savers").font(pn(11)).foregroundStyle(Color.soft)
                Text("•• 4135").font(pn(10)).foregroundStyle(Color.muted)
              }
              Spacer(minLength: 0)
              EyeButton(widget: WalletWidget.id, shown: shown, side: 30)
            }
            Amount(widget: WalletWidget.id, shown: shown, size: 26, showPaisa: false)
            Text("Available Balance").font(pn(10)).foregroundStyle(Color.muted)
          }
          .padding(.horizontal, 10)
          .frame(height: geo.size.height - 62)
          .background(PocketFill(radius: 16))
          .padding([.horizontal, .bottom], 4)
        }
      }
      .frame(width: geo.size.width, height: geo.size.height)
    }
  }

  private var wide: some View {
    GeometryReader { geo in
      let large = family == .systemLarge
      ZStack(alignment: .top) {
        PeekCard(tag: "Credit card", number: "5678", a: Color(0xA8445F), b: Color(0x5A1A2C), large: large)
          .padding(.horizontal, large ? 28 : 30)
          .padding(.top, large ? 14 : 9)
        PeekCard(tag: "Debit card", number: "0989", a: Color(0x7A5CE0), b: Color(0x2A8C8C), large: large)
          .padding(.horizontal, large ? 13 : 16)
          .padding(.top, large ? 56 : 32)
        VStack(spacing: 0) {
          Spacer(minLength: 0)
          pocket(large: large)
            .frame(height: geo.size.height - (large ? 104 : 64))
            .background(PocketFill(radius: large ? 26 : 20))
            .padding([.horizontal, .bottom], 4)
        }
      }
      .frame(width: geo.size.width, height: geo.size.height)
    }
  }

  @ViewBuilder private func pocket(large: Bool) -> some View {
    if large {
      VStack(alignment: .leading, spacing: 0) {
        HStack {
          Text("Available Balance").font(pn(13)).foregroundStyle(Color.soft)
          Spacer()
          EyeButton(widget: WalletWidget.id, shown: shown)
        }
        Amount(widget: WalletWidget.id, shown: shown, size: 40)
        Text("Smart Savers · ••••• 4135").font(pn(12)).foregroundStyle(Color.muted)
        Spacer(minLength: 8)
        HStack(spacing: 8) {
          ForEach([ActionTile.Kind.transfer, .topup, .payments, .add], id: \.self) { ActionTile(kind: $0) }
        }
        .frame(height: 72)
        .padding(.horizontal, -6)
      }
      .padding(.horizontal, 18)
      .padding(.top, 14)
      .padding(.bottom, 8)
    } else {
      HStack(spacing: 8) {
        VStack(alignment: .leading, spacing: 1) {
          Text("Available Balance").font(pn(11)).foregroundStyle(Color.soft)
          Amount(widget: WalletWidget.id, shown: shown, size: 30)
          Text("Smart Savers · ••••• 4135").font(pn(10.5)).foregroundStyle(Color.muted)
        }
        Spacer(minLength: 0)
        VStack(alignment: .trailing, spacing: 7) {
          EyeButton(widget: WalletWidget.id, shown: shown)
          // Opens the app.
          Text("Send ↗")
            .font(pn(12, .bold))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 13)
            .frame(height: 28)
            .background(Capsule().fill(.white))
        }
      }
      .padding(.leading, 17)
      .padding(.trailing, 12)
      .frame(maxHeight: .infinity)
    }
  }
}

private struct PeekCard: View {
  let tag: String
  let number: String?
  let a: Color
  let b: Color
  let large: Bool

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
    ZStack(alignment: .top) {
      Color(0x0B0C12)
      Glow(color: a, at: UnitPoint(x: 0.35, y: 0), radius: large ? 180 : 140)
      Glow(color: b, at: UnitPoint(x: 1, y: 0.35), radius: large ? 150 : 120)
      HStack {
        Text(tag)
          .padding(.horizontal, 8)
          .padding(.vertical, 2)
          .background(RoundedRectangle(cornerRadius: 9).fill(.black.opacity(0.4)))
        Spacer()
        if let number {
          Text("•••• \(number)")
          Spacer()
        }
        Asset(name: "w_visa", width: large ? 36 : 31, height: large ? 12 : 10)
      }
      .font(pn(large ? 12 : 10, .semibold))
      .foregroundStyle(.white)
      .padding(.horizontal, large ? 15 : 11)
      .padding(.top, large ? 10 : 5)
    }
    .frame(height: large ? 110 : 76)
    .clipShape(shape)
    .overlay(shape.strokeBorder(.white.opacity(0.72), lineWidth: 1))
  }
}

private struct PocketFill: View {
  let radius: CGFloat

  var body: some View {
    let shape = UnevenRoundedRectangle(
      topLeadingRadius: radius, bottomLeadingRadius: 22, bottomTrailingRadius: 22, topTrailingRadius: radius,
      style: .continuous)
    ZStack {
      // Opaque: a widget can't blur what is under it, and the card's rim would show through.
      Color(0x0E1220)
      LinearGradient(colors: [.white.opacity(0.10), .white.opacity(0.02), .clear], startPoint: .top, endPoint: .bottom)
      Glow(color: Color(0x2A8C8C, 0.28), at: .topTrailing, radius: 170)
      Glow(color: Color(0x1E6FD9, 0.34), at: .bottomLeading, radius: 180)
    }
    .clipShape(shape)
    .overlay(
      shape.strokeBorder(
        LinearGradient(colors: [.white.opacity(0.26), .white.opacity(0.03)], startPoint: .top, endPoint: .bottom),
        lineWidth: 1)
    )
    .shadow(color: .black.opacity(0.45), radius: 9, y: -6)
  }
}
