// Primeira abertura: pede, uma a uma, as permissões que o Log Pose usa. Cada passo explica o motivo,
// tem um botão para o painel certo dos Ajustes do Sistema, confere se foi concedida e pode ser pulado.
import SwiftUI
import AppKit
import CoreServices
import UserNotifications
import ServiceManagement

enum Permission: String, CaseIterable, Identifiable {
  case login, notifications, automation, fullDisk
  var id: String { rawValue }

  var title: String {
    switch self {
    case .login: return "Abrir ao iniciar o Mac"
    case .notifications: return "Notificações"
    case .automation: return "Automação do Finder"
    case .fullDisk: return "Acesso Total ao Disco"
    }
  }
  var symbol: String {
    switch self {
    case .login: return "power"
    case .notifications: return "bell.badge"
    case .automation: return "trash"
    case .fullDisk: return "internaldrive"
    }
  }
  var why: String {
    switch self {
    case .login:
      return "O Log Pose fica na barra de menus e só avisa sobre CPU, memória, disco e bateria enquanto está aberto. Com esta opção ele abre sozinho quando você entra no Mac."
    case .notifications:
      return "Os alertas chegam pela Central de Notificações: CPU alta por mais de 1 minuto, memória apertada, pouco espaço em disco e bateria baixa. No máximo um aviso igual a cada 30 minutos."
    case .automation:
      return "Para esvaziar a Lixeira, o Log Pose pede ao Finder, como você faria pelo menu. O macOS pergunta uma vez se o Log Pose pode controlar o Finder."
    case .fullDisk:
      return "Opcional. Sem ele, o Armazenamento não mede pastas protegidas (Mail, Safari, Mensagens) e o macOS pode perguntar pastas como Downloads e Documentos uma a uma. Nada é enviado para fora do Mac."
    }
  }
  /// O que o botão principal faz: pedir pelo próprio macOS ou, quando não há pedido, abrir os Ajustes.
  var actionTitle: String {
    switch self {
    case .login: return "Ativar"
    case .notifications, .automation: return "Permitir"
    case .fullDisk: return "Abrir Ajustes do Sistema"
    }
  }
  var settingsHint: String {
    switch self {
    case .login: return "Ajustes do Sistema › Geral › Itens de Início"
    case .notifications: return "Ajustes do Sistema › Notificações › Log Pose"
    case .automation: return "Ajustes do Sistema › Privacidade e Segurança › Automação"
    case .fullDisk: return "Ajustes do Sistema › Privacidade e Segurança › Acesso Total ao Disco (ative o Log Pose ou use + para adicioná-lo)"
    }
  }

  func openSettings() {
    let id = Bundle.main.bundleIdentifier ?? ""
    switch self {
    case .login: SMAppService.openSystemSettingsLoginItems()
    case .notifications: open("x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)")
    case .automation: open("x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")
    case .fullDisk: open("x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
    }
  }
  private func open(_ s: String) { if let u = URL(string: s) { NSWorkspace.shared.open(u) } }

  /// Pede pelo macOS (diálogo do sistema) quando existe pedido; senão abre o painel dos Ajustes.
  func request(_ done: @escaping () -> Void) {
    switch self {
    case .login: LoginItem.set(true); done()
    case .notifications:
      Alerts.shared.status { s in
        if s == .denied { openSettings(); done() } else { Alerts.shared.requestPermission { _ in done() } }
      }
    case .automation:
      DispatchQueue.global(qos: .userInitiated).async {
        let r = Self.finderAutomation(ask: true)
        DispatchQueue.main.async {
          if r == OSStatus(errAEEventNotPermitted) { openSettings() }
          done()
        }
      }
    case .fullDisk: openSettings(); done()
    }
  }

  func check(_ done: @escaping (Bool) -> Void) {
    switch self {
    case .login: done(LoginItem.enabled)
    case .notifications: Alerts.shared.status { done($0 == .authorized || $0 == .provisional) }
    case .automation:
      DispatchQueue.global(qos: .utility).async {
        let ok = Self.finderAutomation(ask: false) == noErr
        DispatchQueue.main.async { done(ok) }
      }
    case .fullDisk: done(Self.hasFullDiskAccess)
    }
  }

  /// noErr: liberado; -1743: negado; -1744: ainda não perguntado. Com `ask`, mostra o diálogo e espera a resposta.
  static func finderAutomation(ask: Bool) -> OSStatus {
    var target = AEAddressDesc()
    let bid = "com.apple.finder"
    guard bid.withCString({ AECreateDesc(DescType(typeApplicationBundleID), $0, bid.utf8.count, &target) }) == noErr else { return -1 }
    defer { AEDisposeDesc(&target) }
    return AEDeterminePermissionToAutomateTarget(&target, AEEventClass(typeWildCard), AEEventID(typeWildCard), ask)
  }

  /// Sem Acesso Total ao Disco, o banco de permissões do próprio usuário não abre nem para leitura.
  static var hasFullDiskAccess: Bool {
    let fd = Darwin.open(NSHomeDirectory() + "/Library/Application Support/com.apple.TCC/TCC.db", O_RDONLY)
    if fd >= 0 { close(fd) }
    return fd >= 0
  }
}

struct OnboardingView: View {
  var onFinish: () -> Void
  @State private var step = 0                                  // 0 boas-vindas, 1…4 permissões, 5 pronto
  @State private var granted: [Permission: Bool] = [:]
  @State private var busy = false
  private let tick = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()
  private let perms = Permission.allCases
  private var last: Int { perms.count + 1 }

  var body: some View {
    VStack(alignment: .leading, spacing: 20) {
      HStack(spacing: 6) {
        ForEach(0...last, id: \.self) { i in
          Capsule().fill(i <= step ? CS.accent : CS.track).frame(height: 4)
        }
      }
      Group {
        if step == 0 { welcome } else if step == last { done } else { permissionStep(perms[step - 1]) }
      }
      .frame(maxWidth: .infinity, minHeight: 250, alignment: .topLeading)
    }
    .padding(28)
    .frame(width: 560)
    .background(CS.bgPageSolid)
    .environment(\.colorScheme, .dark)
    .onAppear(perform: refresh)
    .onReceive(tick) { _ in refresh() }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh() }
  }

  private var welcome: some View {
    VStack(alignment: .leading, spacing: 14) {
      Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 72, height: 72)
      Text("Boas-vindas ao Log Pose").font(CS.headingXL).foregroundStyle(CS.textPrimary)
      Text("Um painel do seu Mac: CPU, memória, disco, bateria e rede, mais limpeza de caches e um resumo na barra de menus. Tudo fica neste Mac.")
        .font(CS.body).foregroundStyle(CS.textSecondary).fixedSize(horizontal: false, vertical: true)
      Text("A seguir, \(perms.count) permissões, uma por vez. Cada uma explica para que serve, e você pode pular qualquer uma e mudar depois em Log Pose › Permissões.")
        .font(CS.body).foregroundStyle(CS.textSecondary).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
      HStack {
        Button("Pular tudo") { finish() }.buttonStyle(.ds(.ghost))
        Spacer()
        Button("Começar") { step = 1 }.buttonStyle(.ds(.primary)).keyboardShortcut(.defaultAction)
      }
    }
  }

  private func permissionStep(_ p: Permission) -> some View {
    let ok = granted[p] == true
    return VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 12) {
        Image(systemName: p.symbol).font(.system(size: 18, weight: .medium)).foregroundStyle(CS.textBrand)
          .frame(width: 44, height: 44).background(CS.accentSoft, in: RoundedRectangle(cornerRadius: CS.radiusSmall))
        VStack(alignment: .leading, spacing: 4) {
          Overline(text: "Permissão \(step) de \(perms.count)")
          Text(p.title).font(CS.headingMD).foregroundStyle(CS.textPrimary)
        }
        Spacer()
        Badge(text: ok ? "Concedida" : "Pendente", tone: ok ? .success : .neutral, dot: true)
      }
      Text(p.why).font(CS.body).foregroundStyle(CS.textBody).fixedSize(horizontal: false, vertical: true)
      Text(p.settingsHint).font(CS.caption).foregroundStyle(CS.textTertiary).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
      HStack(spacing: 8) {
        Button("Voltar") { step -= 1 }.buttonStyle(.ds(.ghost))
        Spacer()
        if ok {
          Button("Continuar") { step += 1 }.buttonStyle(.ds(.primary)).keyboardShortcut(.defaultAction)
        } else {
          Button("Pular") { step += 1 }.buttonStyle(.ds(.ghost))
          if p != .fullDisk { Button("Abrir Ajustes") { p.openSettings() }.buttonStyle(.ds(.secondary)) }
          Button(p.actionTitle) {
            busy = true
            p.request { busy = false; refresh() }
          }
          .buttonStyle(.ds(.primary)).disabled(busy).keyboardShortcut(.defaultAction)
        }
      }
    }
  }

  private var done: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("Tudo pronto").font(CS.headingXL).foregroundStyle(CS.textPrimary)
      Text("O que ficou pendente pode ser liberado depois em Log Pose › Permissões.").font(CS.body).foregroundStyle(CS.textSecondary)
      VStack(spacing: 8) {
        ForEach(perms) { p in
          HStack(spacing: 10) {
            Image(systemName: p.symbol).frame(width: 18).foregroundStyle(CS.textBrand)
            Text(p.title).font(CS.inter(14, .medium)).foregroundStyle(CS.textPrimary)
            Spacer()
            Badge(text: granted[p] == true ? "Concedida" : "Pulada", tone: granted[p] == true ? .success : .neutral, dot: true)
          }
        }
      }
      Spacer(minLength: 0)
      HStack {
        Button("Voltar") { step -= 1 }.buttonStyle(.ds(.ghost))
        Spacer()
        Button("Abrir o Log Pose") { finish() }.buttonStyle(.ds(.primary)).keyboardShortcut(.defaultAction)
      }
    }
  }

  private func refresh() {
    for p in perms { p.check { granted[p] = $0 } }
  }

  private func finish() {
    UserDefaults.standard.set(true, forKey: Novidades.onboardedKey)
    UserDefaults.standard.set(Novidades.currentVersion, forKey: Novidades.seenVersionKey)
    onFinish()
  }
}

struct WhatsNewView: View {
  var onClose: () -> Void
  private let notes = Novidades.bundledNotes

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(spacing: 14) {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 56, height: 56)
        VStack(alignment: .leading, spacing: 4) {
          Overline(text: "Versão \(Novidades.currentVersion)")
          Text("Novidades do Log Pose").font(CS.headingXL).foregroundStyle(CS.textPrimary)
        }
      }
      VStack(alignment: .leading, spacing: 10) {
        ForEach(Array(notes.enumerated()), id: \.offset) { _, n in
          HStack(alignment: .firstTextBaseline, spacing: 10) {
            Rectangle().fill(CS.accent).frame(width: 5, height: 5)
            Text(n).font(CS.body).foregroundStyle(CS.textBody).fixedSize(horizontal: false, vertical: true)
          }
        }
        if notes.isEmpty { Text("Correções e melhorias.").font(CS.body).foregroundStyle(CS.textBody) }
      }
      HStack {
        Spacer()
        Button("Continuar") {
          UserDefaults.standard.set(Novidades.currentVersion, forKey: Novidades.seenVersionKey)
          onClose()
        }
        .buttonStyle(.ds(.primary)).keyboardShortcut(.defaultAction)
      }
    }
    .padding(28)
    .frame(width: 520)
    .background(CS.bgPageSolid)
    .environment(\.colorScheme, .dark)
  }
}
