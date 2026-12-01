import SwiftUI
import WidgetKit

/// Version 3: every account and their total.
struct AccountsWidget: Widget {
  static let id = "AccountsBalance"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: Self.id, provider: BalanceProvider(widget: Self.id)) { entry in
      AccountsView(shown: entry.shown)
        .containerBackground(for: .widget) {
          ZStack {
            LinearGradient(colors: [Color(0x1A2656), Color(0x0A1030), .canvas], startPoint: .top, endPoint: .bottom)
            Glow(color: Color(0x1E6FD9, 0.30), at: .topTrailing, radius: 190)
          }
        }
    }
    .configurationDisplayName("Accounts")
    .description("All your accounts and the total.")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    .contentMarginsDisabled()
  }
}

private struct AccountsView: View {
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
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text("Total balance").font(pn(11)).foregroundStyle(Color.soft)
        Spacer(minLength: 0)
        EyeButton(widget: AccountsWidget.id, shown: shown, side: 28)
      }
      Amount(widget: AccountsWidget.id, shown: shown, whole: "11,44,440", paisa: ".50", size: 25, showPaisa: false)
      Spacer(minLength: 6)
      VStack(spacing: 5) {
        ForEach(Account.all) { account in
          HStack(spacing: 6) {
            Circle().fill(account.tint).frame(width: 7, height: 7)
            Text(account.name).font(pn(10.5, .semibold)).foregroundStyle(.white)
            Spacer(minLength: 2)
            Text("•• \(account.id)").font(pn(10)).foregroundStyle(Color.muted)
          }
        }
      }
      .padding(.horizontal, 9)
      .padding(.vertical, 8)
      .background(FrostFill(radius: 14))
    }
    .padding(11)
  }

  private var wide: some View {
    let large = family == .systemLarge
    return VStack(alignment: .leading, spacing: large ? 8 : 0) {
      HStack(alignment: .top) {
        VStack(alignment: .leading, spacing: 0) {
          Text("Total balance · 3 accounts").font(pn(large ? 12.5 : 11)).foregroundStyle(Color.soft)
          Amount(widget: AccountsWidget.id, shown: shown, whole: "11,44,440", paisa: ".50", size: large ? 36 : 28)
        }
        Spacer(minLength: 0)
        EyeButton(widget: AccountsWidget.id, shown: shown)
      }
      .padding(.horizontal, 4)

      if large {
        ForEach(Account.all) { row($0) }
        HStack(spacing: 8) {
          // Both open the app.
          pill("Transfer", fill: .white, ink: .ink)
          pill("Add money", fill: .white.opacity(0.08), ink: .white)
        }
        .padding(.top, 2)
      } else {
        Spacer(minLength: 6)
        HStack(spacing: 7) {
          ForEach(Account.all) { tile($0) }
        }
        .frame(height: 70)
      }
    }
    .padding(large ? 14 : 12)
  }

  private func row(_ account: Account) -> some View {
    HStack(spacing: 11) {
      MiniCard(tint: account.tint)
      VStack(alignment: .leading, spacing: 0) {
        Text(account.name).font(pn(13.5, .bold)).foregroundStyle(.white)
        Text("•••• \(account.id)").font(pn(11)).foregroundStyle(Color.muted)
      }
      Spacer(minLength: 4)
      Amount(widget: AccountsWidget.id, shown: shown, account: account, size: 16)
    }
    .padding(.horizontal, 13)
    .frame(maxHeight: .infinity)
    .background(FrostFill(radius: 18, streak: account.tint.opacity(0.28)))
  }

  private func tile(_ account: Account) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(account.name).font(pn(10.5, .semibold)).foregroundStyle(Color.soft).lineLimit(1).minimumScaleFactor(0.8)
      Amount(widget: AccountsWidget.id, shown: shown, account: account, size: 15, showPaisa: false)
      Text("•••• \(account.id)").font(pn(9.5)).foregroundStyle(Color.muted)
    }
    .padding(.horizontal, 9)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .background(FrostFill(radius: 17, streak: account.tint.opacity(0.55)))
  }

  private func pill(_ title: String, fill: Color, ink: Color) -> some View {
    Text(title)
      .font(pn(13.5, .bold))
      .foregroundStyle(ink)
      .frame(maxWidth: .infinity)
      .frame(height: 38)
      .background(Capsule().fill(fill))
  }
}

private struct MiniCard: View {
  let tint: Color

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
    ZStack {
      Color(0x0B0C12)
      Glow(color: tint, at: .topLeading, radius: 40)
    }
    .frame(width: 40, height: 28)
    .clipShape(shape)
    .overlay(shape.strokeBorder(.white.opacity(0.6), lineWidth: 1))
  }
}
