// Alertas nativos do macOS (Central de Notificações) para CPU, memória, disco e bateria.
// Mesmos critérios do HealthBadge, mas só avisa quando a condição se sustenta e nunca repete o mesmo
// alerta antes do intervalo mínimo (guardado em UserDefaults, vale também entre aberturas do app).
import AppKit
import UserNotifications

final class Alerts: NSObject, UNUserNotificationCenterDelegate {
  static let shared = Alerts()
  static let enabledKey = "alertas.ativos"
  static var enabled: Bool { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }

  struct Rule {
    let id: String
    let sustain: TimeInterval     // quanto tempo a condição precisa durar antes de avisar
    let cooldown: TimeInterval    // intervalo mínimo entre dois avisos iguais
    let section: Section          // tela aberta ao clicar no aviso
    let test: (Overview) -> Bool
    let text: (Overview) -> (title: String, body: String)
  }

  static let rules: [Rule] = [
    Rule(id: "cpu", sustain: 60, cooldown: 30 * 60, section: .processes, test: { $0.cpu > 0.85 },
         text: { ("CPU alta", "Processador em \(pct($0.cpu)) há mais de 1 minuto. Veja o que está pesando em Processos.") }),
    Rule(id: "memoria", sustain: 30, cooldown: 30 * 60, section: .processes, test: { ($0.mem.pressure ?? 0) > 0.70 },
         text: { ("Memória apertada", "Pressão de memória em \(pct($0.mem.pressure ?? 0)). Fechar apps pesados evita o swap.") }),
    Rule(id: "disco", sustain: 0, cooldown: 6 * 3600, section: .cleanup, test: { ($0.root?.avail ?? .infinity) < 20e9 },
         text: { ("Pouco espaço em disco", "Só \(fmtBytes($0.root?.avail ?? 0)) livres. A Limpeza mostra o que pode sair.") }),
    Rule(id: "bateria", sustain: 0, cooldown: 3600, section: .overview,
         test: { b in b.battery.map { $0.percent <= 15 && !$0.onAC } ?? false },
         text: { ("Bateria baixa", "\($0.battery?.percent ?? 0)% restantes. Conecte o carregador.") }),
  ]

  private lazy var center = UNUserNotificationCenter.current()
  private var since: [String: Date] = [:]
  var onPost: ((String) -> Void)?   // só para o autoteste: recebe o aviso em vez de mandar à Central

  func install() {
    center.delegate = self
    // Na primeira abertura quem pede é o onboarding, com a explicação antes do diálogo do sistema.
    if Self.enabled && UserDefaults.standard.bool(forKey: Novidades.onboardedKey) { requestPermission() }
  }

  // Pedido padrão do sistema: o macOS mostra o diálogo só na primeira vez.
  func requestPermission(_ done: ((Bool) -> Void)? = nil) {
    center.requestAuthorization(options: [.alert, .sound]) { ok, err in
      if let err { NSLog("Alertas: pedido de permissão falhou: \(err)") }
      DispatchQueue.main.async { done?(ok) }
    }
  }

  func status(_ done: @escaping (UNAuthorizationStatus) -> Void) {
    center.getNotificationSettings { s in DispatchQueue.main.async { done(s.authorizationStatus) } }
  }

  // Chamado a cada leitura do Monitor (3 s com a janela à vista, 30 s em segundo plano).
  func check(_ ov: Overview, now: Date = Date()) {
    guard Self.enabled else { since = [:]; return }
    for r in Self.rules {
      guard r.test(ov) else { since[r.id] = nil; continue }
      let start = since[r.id] ?? now
      since[r.id] = start
      let key = "alertas.ultimo.\(r.id)"
      let last = UserDefaults.standard.object(forKey: key) as? Date ?? .distantPast
      guard now.timeIntervalSince(start) >= r.sustain, now.timeIntervalSince(last) >= r.cooldown else { continue }
      UserDefaults.standard.set(now, forKey: key)
      let t = r.text(ov)
      post(id: r.id, title: t.title, body: t.body, section: r.section)
    }
  }

  func post(id: String, title: String, body: String, section: Section) {
    if let onPost { onPost(id); return }
    let c = UNMutableNotificationContent()
    c.title = title
    c.body = body
    c.sound = .default
    c.threadIdentifier = id
    c.userInfo = ["secao": section.rawValue]
    // Mesmo identificador: um aviso novo do mesmo tipo substitui o anterior na Central, sem empilhar.
    center.add(UNNotificationRequest(identifier: "logpose.\(id)", content: c, trigger: nil))
  }

  // Aviso aparece mesmo com o app em primeiro plano.
  func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                              withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
    done([.banner, .sound])
  }

  // Clicar no aviso abre o Log Pose na tela certa.
  func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                              withCompletionHandler done: @escaping () -> Void) {
    let raw = response.notification.request.content.userInfo["secao"] as? String
    DispatchQueue.main.async {
      if let raw, let s = Section(rawValue: raw) { Monitor.shared.section = s }
      Monitor.shared.openMain()
      NSApp.activate(ignoringOtherApps: true)
      done()
    }
  }
}
