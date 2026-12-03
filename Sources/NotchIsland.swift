// Ilha dinâmica no notch: uma pílula preta que continua o recorte da tela.
// Recolhida, mostra só um ponto de estado e a CPU; ao passar o mouse ou quando chega um aviso,
// ela cresce para baixo com quatro números. Clicar nela abre o painel.
import SwiftUI
import AppKit

final class NotchIsland {
  static let shared = NotchIsland()
  static let enabledKey = "ilha.notch"
  static var enabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

  private var panel: NSPanel?
  private var screenObserver: Any?
  let state = IslandState()

  // Tamanho da ilha recolhida e aberta (o recorte do notch fica no meio da faixa de cima).
  static let wing: CGFloat = 46
  static let openSize = CGSize(width: 460, height: 104)

  func setEnabled(_ on: Bool) {
    UserDefaults.standard.set(on, forKey: Self.enabledKey)
    on ? install() : remove()
  }

  func install() {
    guard panel == nil else { return }
    let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    p.isOpaque = false
    p.backgroundColor = .clear
    p.hasShadow = false
    p.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)   // acima da barra de menus
    p.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
    p.isMovable = false
    p.hidesOnDeactivate = false
    p.contentView = NSHostingView(rootView: IslandView(island: self).environmentObject(Monitor.shared).environmentObject(state))
    panel = p
    layout(open: false)
    p.orderFrontRegardless()
    screenObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                                            object: nil, queue: .main) { [weak self] _ in
      self?.layout(open: self?.state.open ?? false)
    }
  }

  func remove() {
    if let o = screenObserver { NotificationCenter.default.removeObserver(o) }
    screenObserver = nil
    panel?.orderOut(nil)
    panel = nil
    state.open = false
    Monitor.shared.islandOpen = false
  }

  // Tela com notch (a do MacBook); sem notch, a ilha fica no alto da tela principal, sobre a barra de menus.
  private var geometry: (screen: NSScreen, notch: CGRect)? {
    if let s = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }),
       let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea {
      return (s, CGRect(x: l.maxX, y: s.frame.maxY - s.safeAreaInsets.top, width: r.minX - l.maxX, height: s.safeAreaInsets.top))
    }
    guard let s = NSScreen.main else { return nil }
    let h = max(24, s.frame.maxY - s.visibleFrame.maxY)
    return (s, CGRect(x: s.frame.midX - 90, y: s.frame.maxY - h, width: 180, height: h))
  }

  // O painel acompanha o tamanho da ilha, para não roubar cliques da barra de menus ao lado.
  func layout(open: Bool) {
    guard let panel, let g = geometry else { return }
    state.notch = g.notch.size
    let size = open ? Self.openSize : CGSize(width: g.notch.width + Self.wing * 2, height: g.notch.height)
    panel.setFrame(CGRect(x: g.notch.midX - size.width / 2, y: g.screen.frame.maxY - size.height,
                          width: size.width, height: size.height), display: true)
  }

  func setOpen(_ open: Bool) {
    guard open != state.open else { return }
    Monitor.shared.islandOpen = open
    if open {
      layout(open: true)
      withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) { state.open = true }
    } else {
      withAnimation(.spring(response: 0.32, dampingFraction: 0.9)) { state.open = false }
      // Encolhe a janela só depois que a pílula terminou de recolher.
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) { [weak self] in
        if self?.state.open == false { self?.layout(open: false) }
      }
    }
  }
}

final class IslandState: ObservableObject {
  @Published var open = false
  @Published var notch = CGSize(width: 180, height: 32)
}

struct IslandView: View {
  let island: NotchIsland
  @EnvironmentObject var m: Monitor
  @EnvironmentObject var state: IslandState
  @State private var hovering = false
  @State private var toastTimer: DispatchWorkItem?

  var body: some View {
    let w = state.open ? NotchIsland.openSize.width : state.notch.width + NotchIsland.wing * 2
    let h = state.open ? NotchIsland.openSize.height : state.notch.height
    ZStack(alignment: .top) {
      UnevenRoundedRectangle(bottomLeadingRadius: state.open ? 22 : 10, bottomTrailingRadius: state.open ? 22 : 10,
                             style: .continuous)
        .fill(.black)
        .frame(width: w, height: h)
        .shadow(color: .black.opacity(state.open ? 0.4 : 0), radius: 14, y: 6)

      VStack(spacing: 0) {
        // Faixa do notch: ponto de estado à esquerda, CPU à direita, o recorte da câmera no meio.
        // Aberta, a faixa fica vazia: a CPU já aparece na coluna (sem duplicar).
        HStack(spacing: 0) {
          if !state.open {
            Circle().fill(statusColor).frame(width: 6, height: 6)   // indicador de status: círculo perfeito
              .frame(width: NotchIsland.wing - 14, alignment: .leading)
              .help("Verde: tudo certo. Amarelo: CPU, memória, disco ou bateria pedindo atenção.")
            Spacer(minLength: state.notch.width)
            Text(m.overview.map { pct($0.cpu) } ?? "–")
              .font(CS.mono(11, .semibold)).monospacedDigit().foregroundStyle(CS.textBrand)
              .frame(width: NotchIsland.wing - 14, alignment: .trailing)
          }
        }
        .padding(.horizontal, state.open ? 22 : 8)
        .frame(width: w, height: state.notch.height)

        if state.open {
          IslandBody(island: island)
            .padding(.horizontal, 24).padding(.top, 10)
            .frame(width: w, height: h - state.notch.height, alignment: .top)
            .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .top)))
        }
      }
    }
    .frame(width: w, height: h, alignment: .top)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .environment(\.colorScheme, .dark)
    .contentShape(Rectangle())
    .onTapGesture {
      m.openMain()
      NSApp.activate(ignoringOtherApps: true)
      island.setOpen(false)
    }
    .onHover { inside in
      hovering = inside
      if inside { island.setOpen(true) } else if m.toast == nil { island.setOpen(false) }
    }
    // Aviso novo (limpeza, encerrar processo): a ilha abre sozinha por alguns segundos.
    .onChange(of: m.toast?.id) { _, id in
      toastTimer?.cancel()
      guard id != nil else { if !hovering { island.setOpen(false) }; return }
      island.setOpen(true)
      let work = DispatchWorkItem { if !hovering { island.setOpen(false) } }
      toastTimer = work
      DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: work)
    }
  }

  // Verde quando está tudo certo, âmbar quando a visão geral aponta algum problema.
  var statusColor: Color {
    guard let ov = m.overview else { return .white.opacity(0.3) }
    return HealthBadge(ov: ov).problems.isEmpty ? CS.success : CS.warning
  }
}

private struct IslandBody: View {
  let island: NotchIsland
  @EnvironmentObject var m: Monitor

  var body: some View {
    if let t = m.toast {
      HStack(spacing: 10) {
        Image(systemName: t.ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
          .font(.system(size: 16)).foregroundStyle(t.ok ? CS.success : CS.warning)
        Text(t.text).font(CS.inter(13, .medium)).foregroundStyle(.white.opacity(0.9)).lineLimit(2)
        Spacer(minLength: 0)
      }
    } else if let ov = m.overview {
      IslandStats(stats: IslandStats.from(ov))
    }
  }
}

// Quatro colunas de largura fixa, rótulo e valor centralizados na mesma coluna, valores em fonte
// monoespaçada e abreviados com uma casa ("11,4 GB"), para nunca colar nem encavalar.
struct IslandStats: View {
  static let column: CGFloat = 96
  let stats: [(label: String, value: String)]

  static func short(_ bytes: Double) -> String {
    let f = NumberFormatter()
    f.locale = Locale(identifier: "pt_BR"); f.numberStyle = .decimal
    f.minimumFractionDigits = 1; f.maximumFractionDigits = 1
    let gb = bytes / 1e9
    if gb >= 1 { return (f.string(from: gb as NSNumber) ?? "") + " GB" }
    return (f.string(from: bytes / 1e6 as NSNumber) ?? "") + " MB"
  }

  static func from(_ ov: Overview) -> [(label: String, value: String)] {
    var s: [(label: String, value: String)] = [("CPU", pct(ov.cpu)), ("Memória", short(ov.mem.used))]
    if let d = ov.root { s.append(("Livre", short(d.avail))) }
    if let b = ov.battery { s.append(("Bateria", "\(b.percent)%")) }
    return s
  }

  var body: some View {
    HStack(alignment: .top, spacing: 8) {
      ForEach(Array(stats.enumerated()), id: \.offset) { _, s in
        VStack(spacing: 4) {
          Text(s.label.uppercased()).font(CS.mono(9, .semibold)).tracking(1.3).foregroundStyle(.white.opacity(0.45))
          Text(s.value).font(CS.mono(15, .semibold)).monospacedDigit().foregroundStyle(.white)
            .lineLimit(1).minimumScaleFactor(0.75)
        }
        .frame(width: Self.column)
      }
    }
    .frame(maxWidth: .infinity)
  }
}
