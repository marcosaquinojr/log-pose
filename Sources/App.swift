// Log Pose — app nativo: janela de dashboard + resumo na barra de menus.
import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
  func applicationDidFinishLaunching(_ n: Notification) {
    // --secao <nome>: abre direto numa tela (overview, processes, storage, cleanup, optimize, utilities); usado para tirar prints.
    if let i = CommandLine.arguments.firstIndex(of: "--secao"), i + 1 < CommandLine.arguments.count,
       let s = Section(rawValue: CommandLine.arguments[i + 1]) {
      Monitor.shared.section = s
      if s == .cleanup { Monitor.shared.scan() }   // só mede (como no --snapshot); nada é apagado
    }
    // --demo-limpeza: simula a barra da limpeza encolhendo, para prints. Nada é apagado.
    if CommandLine.arguments.contains("--demo-limpeza") {
      let m = Monitor.shared
      Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { timer in
        guard m.scanned, !m.scanning else { return }
        if !m.cleaning { m.cleanTotal = 3.6e9; m.cleanRemaining = 3.6e9; m.cleaning = true }
        m.cleanRemaining = max(0.4e9, m.cleanRemaining - 0.05e9)
        if m.cleanRemaining <= 0.4e9 { timer.invalidate() }
      }
    }
    // --ilha-preview <arquivo.png>: desenha a ilha aberta com valores longos e reais (teste de layout).
    if let i = CommandLine.arguments.firstIndex(of: "--ilha-preview"), i + 1 < CommandLine.arguments.count {
      assert(IslandStats.short(1_024e9) == "1.024,0 GB" && IslandStats.short(11.39e9) == "11,4 GB")
      let long: [(label: String, value: String)] = [("CPU", "100%"), ("Memória", IslandStats.short(128e9)),
                                                    ("Livre", IslandStats.short(1_024e9)), ("Bateria", "100%")]
      // Espera a primeira leitura do sistema para desenhar também os valores reais.
      DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
      let real = Monitor.shared.overview.map(IslandStats.from) ?? long
      let page = VStack(spacing: 16) {
        ForEach(Array([long, real].enumerated()), id: \.offset) { _, stats in
          IslandStats(stats: stats).padding(.horizontal, 24).padding(.vertical, 18)
            .frame(width: NotchIsland.openSize.width)
            .background(.black, in: UnevenRoundedRectangle(bottomLeadingRadius: 22, bottomTrailingRadius: 22))
        }
      }
      .padding(20).background(Color(hex: 0x3A3A40))
      let r = ImageRenderer(content: page.environment(\.colorScheme, .dark))
      r.scale = 2
      if let cg = r.cgImage {
        try? NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])?
          .write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1]))
      }
      }
    }
    // --snapshot <pasta>: salva um PNG de cada tela, para conferir o visual sem gravação de tela.
    if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), i + 1 < CommandLine.arguments.count {
      snapshot(Array(Section.allCases), to: CommandLine.arguments[i + 1])
    } else {
      _ = Updater.shared   // liga o Sparkle (procura sozinho se a opção estiver ativa)
      Alerts.shared.install()
      if NotchIsland.enabled { NotchIsland.shared.install() }
    }
  }

  func snapshot(_ sections: [Section], to dir: String) {
    guard let s = sections.first else {
      let windows = NSApp.windows.map { "\(type(of: $0)) \($0.frame)" }.joined(separator: "\n")
      try? windows.write(toFile: "\(dir)/janelas.txt", atomically: true, encoding: .utf8)
      return
    }
    let m = Monitor.shared
    m.section = s
    switch s {
    case .processes: m.refreshProcesses()
    case .cleanup: m.scan()
    case .optimize: m.loadLaunchItems()
    default: break
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + (s == .cleanup ? 90 : 4)) {
      for (name, scheme) in [("claro", ColorScheme.light), ("escuro", .dark)] {
        let page = MainLayout(collapsed: .constant(false))
        // O ImageRenderer não desenha o material da janela: no modo vidro, um fundo colorido faz o papel da área de trabalho.
        let wallpaper = LinearGradient(colors: [Color(hex: 0x3D86FF), Color(hex: 0x7C3AED), Color(hex: 0xF59E0B)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
        let r = ImageRenderer(content: page.environmentObject(m).environment(\.snapshot, true).frame(width: 1261, height: 900, alignment: .top)
          .background(CS.glass ? AnyView(ZStack { wallpaper; (scheme == .dark ? Color.black : Color.white).opacity(0.55) }) : AnyView(CS.bgPageSolid))
          .environment(\.colorScheme, scheme).preferredColorScheme(scheme))
        r.scale = 1
        if let cg = r.cgImage {
          try? NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])?
            .write(to: URL(fileURLWithPath: "\(dir)/\(s.rawValue)-\(name).png"))
        }
      }
      if s == .overview {
        for (name, scheme) in [("claro", ColorScheme.light), ("escuro", .dark)] {
          let extras = VStack(alignment: .leading, spacing: 24) {
            MenuBarPanel()
            NotificationCard(status: .success, title: "Pronto", description: "Cerca de 1,2 GB liberados.") {}
          }
          .padding(24).background(CS.bgPage)
          let r = ImageRenderer(content: extras.environmentObject(m).environment(\.colorScheme, scheme))
          r.scale = 1
          if let cg = r.cgImage {
            try? NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])?
              .write(to: URL(fileURLWithPath: "\(dir)/menubar-\(name).png"))
          }
        }
      }
      self.snapshot(Array(sections.dropFirst()), to: dir)
    }
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

@main
struct LogPoseApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
  @StateObject private var monitor = Monitor.shared
  // Só para o menu Visualizar › Tema marcar o tema certo quando ele muda em outro lugar.
  @AppStorage(CS.glassKey) private var themeGlass = false
  @AppStorage(CS.liquidKey) private var themeLiquid = false

  var body: some Scene {
    Window("Log Pose", id: "main") {
      ContentView()
        .environmentObject(monitor)
        .frame(minWidth: 960, minHeight: 620)
    }
    .defaultSize(width: 1200, height: 780)
    .windowStyle(.hiddenTitleBar)
    .commands {
      CommandGroup(replacing: .newItem) {}
      CommandGroup(replacing: .appInfo) {
        Button("Sobre o Log Pose") { AboutPanel.show() }
        CheckForUpdatesButton()
      }
      CommandGroup(after: .appInfo) {
        Button("Novidades") { monitor.launchScreen = .whatsNew }
        Button("Permissões…") { monitor.launchScreen = .onboarding }
      }
      CommandGroup(after: .sidebar) {
        Picker("Tema", selection: Binding(get: { _ = (themeGlass, themeLiquid); return AppTheme.current }, set: { $0.apply() })) {
          ForEach(AppTheme.allCases) { Text($0.title).tag($0) }
        }
        Button("Menu só com ícones") {
          let key = "lateral.recolhida"
          UserDefaults.standard.set(!UserDefaults.standard.bool(forKey: key), forKey: key)
        }
        .keyboardShortcut("s", modifiers: [.control, .command])
      }
      CommandMenu("Ir") {
        ForEach(Array(Section.allCases.enumerated()), id: \.element) { i, s in
          Button(s.title) { monitor.section = s }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
        }
      }
    }

    Settings {
      SettingsView()
    }

    MenuBarExtra {
      MenuBarPanel().environmentObject(monitor).tint(CS.accent)
    } label: {
      MenuBarLabel(cpu: monitor.overview?.cpu)
    }
    .menuBarExtraStyle(.window)
  }
}

struct MenuBarLabel: View {
  let cpu: Double?
  @Environment(\.openWindow) private var openWindow
  var body: some View {
    HStack(spacing: 3) {
      Image(systemName: "gauge.with.dots.needle.33percent")
      if let cpu { Text(pct(cpu)).monospacedDigit() }
    }
    .onAppear { Monitor.shared.openMain = { openWindow(id: "main") } }
  }
}

struct ContentView: View {
  @EnvironmentObject var m: Monitor
  @AppStorage(CS.glassKey) private var glass = false
  @AppStorage(CS.liquidKey) private var liquid = false
  @AppStorage("lateral.recolhida") private var collapsed = false
  @AppStorage(Accent.key) private var accentHex = Int(Accent.defaultHex)

  var body: some View {
    MainLayout(collapsed: $collapsed)
      .ignoresSafeArea(edges: .top)   // o menu sobe para a altura dos botões da janela
      // O fundo passa por baixo da barra de título, sem a faixa branca no topo.
      .background {
        if liquid { LiquidBackdrop().ignoresSafeArea() }   // janela transparente: a mesa aparece por trás dos cartões de vidro
        else if glass { WindowGlass().ignoresSafeArea() }
        else { CS.bgPageSolid.ignoresSafeArea() }
      }
      .preferredColorScheme(liquid ? nil : .dark)   // só o Liquid Glass segue o claro/escuro do macOS
      .tint(CS.accent)
      .navigationTitle(m.section.title)
      .id("\(glass)-\(liquid)-\(accentHex)")   // troca de aparência ou de cor redesenha tudo com os tokens novos
      .sheet(isPresented: Binding(get: { m.launchScreen == .onboarding }, set: { if !$0 { m.launchScreen = nil } })) {
        OnboardingView { m.launchScreen = nil }
      }
      .sheet(isPresented: Binding(get: { m.launchScreen == .whatsNew }, set: { if !$0 { m.launchScreen = nil } })) {
        WhatsNewView { m.launchScreen = nil }
      }
  }
}

// Menu lateral e conteúdo.
struct MainLayout: View {
  @EnvironmentObject var m: Monitor
  @Binding var collapsed: Bool

  var body: some View {
    HStack(spacing: 0) {
      Sidebar(collapsed: $collapsed).modifier(WindowDrag())
      SectionView(section: m.section)
        .padding(.top, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) { ToastView() }
    }
  }
}

struct SectionView: View {
  let section: Section
  var body: some View {
    switch section {
    case .overview: OverviewView()
    case .processes: ProcessesView()
    case .storage: StorageView()
    case .cleanup: CleanupView()
    case .optimize: OptimizeView()
    case .utilities: UtilitiesView()
    }
  }
}

// Arrastar a janela pela barra do topo (a barra de título está escondida).
private struct WindowDrag: ViewModifier {
  func body(content: Content) -> some View {
    if #available(macOS 15, *) {
      content.background { Color.clear.contentShape(Rectangle()).gesture(WindowDragGesture()) }
    } else {
      content
    }
  }
}

// Aviso de resultado: Notification do design system no canto superior direito.
struct ToastView: View {
  @EnvironmentObject var m: Monitor

  var body: some View {
    if let t = m.toast {
      NotificationCard(status: t.ok ? .success : .error, title: t.ok ? "Pronto" : "Não deu certo",
                       description: t.text) { m.toast = nil }
        .padding(CS.gutter)
        .transition(.move(edge: .trailing).combined(with: .opacity))
        .id(t.id)
    }
  }
}

// Painel Sobre padrão do macOS (ícone, nome e versão) com os créditos do autor.
enum AboutPanel {
  static let linkedIn = URL(string: "https://www.linkedin.com/in/marcosaquinojr/")!

  static func show() {
    let center = NSMutableParagraphStyle(); center.alignment = .center
    let base: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.labelColor, .paragraphStyle: center]
    let credits = NSMutableAttributedString(string: "Criado por Marcos Aquino\n", attributes: base)
    var link = base; link[.link] = linkedIn
    credits.append(NSAttributedString(string: "LinkedIn", attributes: link))
    NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    NSApp.activate(ignoringOtherApps: true)
  }
}
