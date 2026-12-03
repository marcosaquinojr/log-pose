// Painel que abre ao clicar no ícone da barra de menus.
import SwiftUI
import AppKit

struct MenuBarPanel: View {
  @EnvironmentObject var m: Monitor
  @Environment(\.openWindow) private var openWindow
  @State private var login = LoginItem.enabled
  @AppStorage(CS.glassKey) private var glass = false
  @AppStorage(CS.liquidKey) private var liquid = false
  @AppStorage(Accent.key) private var accentHex = Int(Accent.defaultHex)
  @Environment(\.colorScheme) private var systemScheme

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      if let ov = m.overview {
        HStack(spacing: 10) {
          Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 30, height: 30)
          VStack(alignment: .leading, spacing: 1) {
            Text(ov.hw.computerName).font(CS.display(15, .bold)).foregroundStyle(CS.textPrimary)
              .lineLimit(1).minimumScaleFactor(0.8)
            Text("Ligado há \(fmtUptime(ov.uptime))").font(CS.caption).foregroundStyle(CS.textTertiary)
          }
          Spacer(minLength: 8)
          HealthBadge(ov: ov)
        }

        VStack(spacing: 12) {
          MiniMeter(symbol: "cpu", label: "CPU", value: ov.cpu, text: pct(ov.cpu))
          MiniMeter(symbol: "memorychip", label: "Memória", value: ov.mem.used / ov.mem.total,
                    text: "\(fmtMem(ov.mem.used)) de \(fmtMem(ov.mem.total))",
                    color: CS.level((ov.mem.pressure ?? 0) * 1.25))
          if let d = ov.root {
            MiniMeter(symbol: "internaldrive", label: "Disco", value: d.fraction, text: "\(fmtBytes(d.avail)) livres")
          }
          if let b = ov.battery {
            MiniMeter(symbol: b.onAC ? "battery.100percent.bolt" : "battery.75percent", label: "Bateria",
                      value: Double(b.percent) / 100, text: "\(b.percent)% · \(b.state.lowercased())" + (b.cycles.map { " · \($0) ciclos" } ?? ""),
                      color: b.percent <= 15 && !b.onAC ? CS.danger : CS.success)
          }
          Rectangle().fill(CS.border).frame(height: 1)
          HStack(spacing: 0) {
            InlineStat(label: "Download", value: fmtRate(ov.rx)).frame(maxWidth: .infinity, alignment: .leading)
            InlineStat(label: "Upload", value: fmtRate(ov.tx)).frame(maxWidth: .infinity, alignment: .leading)
          }
        }
        .padding(14)
        .overlay(alignment: .topLeading) { Overline(text: "Sistema").padding(.leading, 14).offset(y: -6).background(CS.bgSurface) }
        .background(CS.bgSurface, in: RoundedRectangle(cornerRadius: CS.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: CS.radiusCard, style: .continuous).strokeBorder(CS.border))
        .cardShadow()

        let external = ov.volumes.filter(\.ejectable)
        if !external.isEmpty {
          VStack(spacing: 2) {
            ForEach(external) { v in
              Button { m.perform({ Maintenance.eject(v) }) } label: {
                HStack(spacing: 10) {
                  Image(systemName: "eject.fill").font(.system(size: 11)).foregroundStyle(CS.textTertiary).frame(width: 16)
                  Text("Ejetar \(v.name)").foregroundStyle(CS.textPrimary).lineLimit(1)
                  Spacer()
                  Text("\(fmtBytes(v.avail)) livres").foregroundStyle(CS.textTertiary)
                }
                .font(CS.bodySM)
              }
              .buttonStyle(MenuRowStyle())
            }
          }
        }
      } else {
        EmptyState(icon: "hourglass", title: "Lendo o sistema")
      }

      VStack(spacing: 2) {
        ForEach(Array(Section.allCases.enumerated()), id: \.element) { i, s in
          Button { open(s) } label: {
            HStack(spacing: 10) {
              Text(String(format: "%02d", i + 1)).font(CS.mono(10.5, .semibold)).foregroundStyle(CS.textTertiary)
              Image(systemName: s.symbol).font(.system(size: 12, weight: .medium)).foregroundStyle(CS.textBrand).frame(width: 16)
              Text(s.title).foregroundStyle(CS.textPrimary)
              Spacer()
              Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(CS.textTertiary)
            }
            .font(CS.inter(13, .medium))
          }
          .buttonStyle(MenuRowStyle())
        }
      }

      Rectangle().fill(CS.border).frame(height: 1)

      HStack {
        Toggle("Abrir ao iniciar o Mac", isOn: $login).toggleStyle(.switch).controlSize(.mini).tint(CS.accent)
          .font(CS.bodySM).foregroundStyle(CS.textBody)
          .onChange(of: login) { _, on in LoginItem.set(on) }
        Spacer()
        Button("Sair") { NSApp.terminate(nil) }.buttonStyle(.ds(.ghost, .xs)).keyboardShortcut("q")
      }
    }
    .padding(14)
    .frame(width: 340)
    .background { if glass || liquid { Color.clear } else { CS.bgPageSolid } }
    .environment(\.colorScheme, liquid ? systemScheme : .dark)
    .id(accentHex)   // cor principal nova redesenha o painel
    .onAppear { login = LoginItem.enabled; m.menuOpen = true }
    .onDisappear { m.menuOpen = false }
  }

  func open(_ s: Section) {
    m.section = s
    openWindow(id: "main")
    NSApp.activate(ignoringOtherApps: true)
  }
}

struct MiniMeter: View {
  let symbol: String
  let label: String
  let value: Double
  let text: String
  var color: Color? = nil

  var body: some View {
    VStack(spacing: 6) {
      HStack(spacing: 8) {
        Image(systemName: symbol).font(.system(size: 11)).foregroundStyle(CS.textTertiary).frame(width: 16)
        Text(label.uppercased()).font(CS.mono(11, .semibold))
          .tracking(1.3).foregroundStyle(CS.textPrimary)
        Spacer()
        Text(text).font(CS.dot(15)).foregroundStyle(CS.textPrimary).monospacedDigit()
      }
      MeterBar(value: value, color: color ?? CS.level(value), height: 5)
    }
  }
}

struct MenuRowStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    MenuRow(configuration: configuration)
  }

  struct MenuRow: View {
    let configuration: Configuration
    @State private var hover = false
    var body: some View {
      configuration.label
        .padding(.horizontal, 10).frame(height: 32)
        .background(hover || configuration.isPressed ? CS.bgHover : .clear,
                    in: RoundedRectangle(cornerRadius: CS.radiusSmall, style: .continuous))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .animation(CS.hover, value: hover)
    }
  }
}
