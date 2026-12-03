// Estado do app: amostra o sistema em segundo plano e publica para as telas e a barra de menus.
import SwiftUI
import AppKit
import ServiceManagement

enum Section: String, CaseIterable, Identifiable {
  case overview, processes, storage, cleanup, optimize, utilities
  var id: String { rawValue }
  var title: String {
    switch self {
    case .overview: return "Visão geral"
    case .processes: return "Processos"
    case .storage: return "Armazenamento"
    case .cleanup: return "Limpeza"
    case .optimize: return "Inicialização"
    case .utilities: return "Utilitários"
    }
  }
  var symbol: String {
    switch self {
    case .overview: return "gauge.with.dots.needle.33percent"
    case .processes: return "waveform.path.ecg"
    case .storage: return "internaldrive"
    case .cleanup: return "sparkles"
    case .optimize: return "bolt.horizontal.circle"
    case .utilities: return "wrench.and.screwdriver"
    }
  }
}

struct Toast: Identifiable, Equatable {
  let id = UUID()
  let ok: Bool
  let text: String
}

final class Monitor: ObservableObject {
  static let shared = Monitor()

  @Published var section: Section = .overview
  @Published var overview: Overview?
  @Published var cpuHistory: [Double] = []
  @Published var processes: [ProcGroup] = []
  @Published var toast: Toast?
  // Onboarding na primeira abertura, Novidades na primeira abertura depois de atualizar.
  @Published var launchScreen: LaunchScreen? = Novidades.screen(
    onboarded: UserDefaults.standard.bool(forKey: Novidades.onboardedKey),
    seen: UserDefaults.standard.string(forKey: Novidades.seenVersionKey), current: Novidades.currentVersion)

  // Limpeza
  @Published var scanning = false
  @Published var cleaning = false
  /// Análise e limpeza item por item: progresso de cada barra (0 na fila, 1 pronto), o item da vez e desde quando.
  /// Só os itens com entrada aqui aparecem na lista enquanto a análise roda.
  @Published var itemProgress: [String: Double] = [:]
  @Published var activeItem: String?
  @Published var activeSince = Date()
  @Published var cleanRemaining: Double = 0
  /// Duração mínima de cada barra, para dar para ver carregando mesmo quando o item é rápido.
  static let minItemTime = 0.45
  @Published var targets: [CleanTarget] = []
  @Published var selected: Set<String> = []
  @Published var trashSize: Double = 0
  @Published var scanned = false

  // Armazenamento
  @Published var storage = Storage.load() ?? StorageReport()
  @Published var storageCurrent: String?
  @Published var storageRunning = false

  // Inicialização
  @Published var launchItems: [LaunchItem] = []

  private let sampler = SystemSampler()
  private var timer: Timer?
  private var interval: TimeInterval = 0
  private var tick = 0
  var watchProcesses = false {
    didSet { if !watchProcesses { processes = [] } }
  }
  var menuOpen = false {
    didSet { updatePace() }
  }
  // Ilha do notch aberta também conta como "à vista": leitura a cada 3 s.
  var islandOpen = false {
    didSet { if islandOpen != oldValue { updatePace() } }
  }
  // Abre a janela principal de fora das cenas do SwiftUI (a ilha do notch). Preenchido pela cena da barra de menus.
  var openMain: () -> Void = {}

  // Leitura em ciclos: a cada 3 s com a janela ou o painel da barra à vista, a cada 30 s só na barra de menus.
  static let liveInterval: TimeInterval = 3
  static let idleInterval: TimeInterval = 30
  static let historySize = 60

  init() {
    refresh()
    updatePace()
    let nc = NotificationCenter.default
    for name in [NSWindow.didChangeOcclusionStateNotification, NSWindow.willCloseNotification,
                 NSWindow.didMiniaturizeNotification, NSWindow.didDeminiaturizeNotification,
                 NSApplication.didHideNotification, NSApplication.didUnhideNotification] {
      nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] n in
        // willClose chega antes de a janela sumir; reavalia no ciclo seguinte do run loop.
        DispatchQueue.main.async { self?.updatePace(closing: n.name == NSWindow.willCloseNotification ? n.object as? NSWindow : nil) }
      }
    }
  }

  func updatePace(closing: NSWindow? = nil) {
    let live = menuOpen || islandOpen || NSApp.windows.contains {
      $0 !== closing && $0.identifier?.rawValue == "main" && $0.isVisible && $0.occlusionState.contains(.visible)
    }
    let next = live ? Self.liveInterval : Self.idleInterval
    guard next != interval else { return }
    interval = next
    timer?.invalidate()
    let t = Timer(timeInterval: next, repeats: true) { [weak self] _ in self?.refresh() }
    t.tolerance = next * 0.2   // deixa o macOS agrupar o disparo com outros e economizar energia
    RunLoop.main.add(t, forMode: .common)
    timer = t
    if live { refresh() } else { cpuHistory = [] }
  }

  func refresh() {
    tick += 1
    let live = interval == Self.liveInterval
    let withProcs = watchProcesses && live && tick % 2 == 1
    metricsQueue.async { [sampler] in
      let ov = sampler.overview()
      let procs = withProcs ? Processes.list() : nil
      DispatchQueue.main.async {
        self.overview = ov
        Alerts.shared.check(ov)
        if let b = ov.battery { BatteryHistory.shared.record(b) }
        // O gráfico só existe com a janela aberta; em segundo plano não guarda histórico.
        if live { self.cpuHistory = Array((self.cpuHistory + [ov.cpu]).suffix(Self.historySize)) }
        if let procs { self.processes = procs }
      }
    }
  }

  func refreshProcesses() {
    DispatchQueue.global(qos: .userInitiated).async {
      let p = Processes.list()
      DispatchQueue.main.async { self.processes = p }
    }
  }

  func show(_ ok: Bool, _ text: String) {
    let t = Toast(ok: ok, text: text)
    toast = t
    DispatchQueue.main.asyncAfter(deadline: .now() + 4) { if self.toast == t { self.toast = nil } }
  }

  func perform(_ work: @escaping () -> ActionResult, then: (() -> Void)? = nil) {
    DispatchQueue.global(qos: .userInitiated).async {
      let r = work()
      DispatchQueue.main.async { self.show(r.ok, r.message); then?() }
    }
  }

  // ---------- limpeza ----------

  var selectedTotal: Double { targets.filter { selected.contains($0.id) }.reduce(0) { $0 + $1.size } }

  /// Espera o que falta para o item da vez completar a duração mínima.
  private static func holdMinimum(since start: Date) {
    let left = minItemTime - Date().timeIntervalSince(start)
    if left > 0 { Thread.sleep(forTimeInterval: left) }
  }

  /// Itens na ordem em que aparecem na tela (por grupo), para as barras carregarem de cima para baixo.
  private static func screenOrder(_ list: [CleanTarget]) -> [CleanTarget] {
    list.enumerated().sorted {
      let a = Cleanup.groupOrder.firstIndex(of: $0.element.group) ?? 99, b = Cleanup.groupOrder.firstIndex(of: $1.element.group) ?? 99
      return a != b ? a < b : $0.offset < $1.offset
    }.map(\.element)
  }

  func scan() {
    guard !scanning else { return }
    scanning = true
    activeItem = nil
    DispatchQueue.global(qos: .userInitiated).async {
      let all = Self.screenOrder(Cleanup.buildTargets().map { var t = $0; t.size = 0; return t })
      DispatchQueue.main.async {
        self.targets = all
        // Itens fixos entram na fila já visíveis; caches de apps só aparecem se passarem do tamanho mínimo.
        self.itemProgress = Dictionary(uniqueKeysWithValues: all.filter { $0.minSize == 0 }.map { ($0.id, 0) })
      }
      for t in all {
        let start = Date()
        DispatchQueue.main.async { self.activeItem = t.id; self.activeSince = start }
        let size = Cleanup.measure(t)
        if t.minSize > 0 {
          // Cache pequeno some sem animação; o que vai para a lista aparece e carrega a barra inteira.
          guard size > t.minSize else { continue }
          let shown = Date()
          DispatchQueue.main.async { self.itemProgress[t.id] = 0; self.activeSince = shown }
          Self.holdMinimum(since: shown)
        } else {
          Self.holdMinimum(since: start)
        }
        DispatchQueue.main.async {
          if let i = self.targets.firstIndex(where: { $0.id == t.id }) { self.targets[i].size = size }
          self.itemProgress[t.id] = 1
        }
      }
      let trash = Cleanup.trashSize
      DispatchQueue.main.async {
        let found = self.targets.filter { $0.size > $0.minSize }
        self.targets = Self.screenOrder(found.sorted { $0.size > $1.size })
        // Caches de apps e de ferramentas vêm marcados; modelos, node_modules, Docker e Downloads ficam para você escolher.
        self.selected = Set(found.filter { Cleanup.preselected.contains($0.group) && $0.id != "pnpm" }.map(\.id))
        self.trashSize = trash
        self.activeItem = nil
        self.itemProgress = [:]
        self.scanning = false
        self.scanned = true
      }
    }
  }

  /// `dryRun`: só anima as barras, sem apagar nada (usado pelo --demo-limpeza para os prints).
  func clean(dryRun: Bool = false) {
    let chosen = Self.screenOrder(targets.filter { selected.contains($0.id) })
    guard !chosen.isEmpty else { return }
    cleaning = true
    let freed = selectedTotal
    cleanRemaining = freed
    itemProgress = Dictionary(uniqueKeysWithValues: chosen.map { ($0.id, 0) })
    DispatchQueue.global(qos: .userInitiated).async {
      // Um item por vez, na ordem da tela: a barra do item carrega enquanto ele é limpo.
      let results = chosen.map { t -> (CleanTarget, ActionResult) in
        let start = Date()
        DispatchQueue.main.async { self.activeItem = t.id; self.activeSince = start }
        let r = dryRun ? ActionResult(ok: true, message: "") : Cleanup.clean(t)
        Self.holdMinimum(since: start)
        DispatchQueue.main.async { self.itemProgress[t.id] = 1; self.cleanRemaining = max(0, self.cleanRemaining - t.size) }
        return (t, r)
      }
      if dryRun { DispatchQueue.main.async { self.activeItem = nil }; return }   // a demo para com as barras cheias
      DispatchQueue.main.async {
        self.cleaning = false
        self.activeItem = nil
        self.itemProgress = [:]
        let failed = results.filter { !$0.1.ok }
        if failed.isEmpty {
          self.show(true, "Pronto: cerca de \(fmtBytes(freed)) liberados.")
        } else {
          self.show(false, failed.map { "\($0.0.name): \($0.1.message)" }.joined(separator: " · "))
        }
        self.scan()
      }
    }
  }

  func emptyTrash() {
    perform(Cleanup.emptyTrash) { self.trashSize = 0 }
  }

  // ---------- armazenamento ----------

  func analyzeStorage() {
    guard !storageRunning else { return }
    storageRunning = true
    DispatchQueue.global(qos: .utility).async {
      let rep = Storage.run { partial, current in
        DispatchQueue.main.async { self.storage = partial; self.storageCurrent = current }
      }
      DispatchQueue.main.async {
        self.storage = rep
        self.storageCurrent = nil
        self.storageRunning = false
      }
    }
  }

  // ---------- inicialização ----------

  func loadLaunchItems() {
    DispatchQueue.global(qos: .userInitiated).async {
      let items = Maintenance.launchItems()
      DispatchQueue.main.async { self.launchItems = items }
    }
  }
}

// Abrir no login pelo SMAppService (Ajustes do Sistema › Geral › Itens de Início).
enum LoginItem {
  static var status: SMAppService.Status { SMAppService.mainApp.status }
  static var enabled: Bool { status == .enabled }

  /// Liga ou desliga. Se o macOS pedir aprovação, abre o painel de Itens de Início.
  @discardableResult static func set(_ on: Bool) -> Bool {
    do {
      if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
    } catch {
      NSLog("Log Pose: item de início falhou: \(error)")
    }
    if on && status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    return enabled == on
  }
}
