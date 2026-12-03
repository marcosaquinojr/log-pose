// Processos, limpeza, armazenamento e manutenção. Toda ação destrutiva sai de uma lista fixa montada aqui.
import Foundation
import AppKit
import CryptoKit

struct ActionResult { let ok: Bool; let message: String }

// ---------- processos ----------

struct ProcGroup: Identifiable {
  let id: String
  let name: String
  let appPath: String?
  var cpu: Double
  var mem: Double
  var pids: [Int32]
  var canQuit: Bool
  var isApp: Bool { appPath != nil }
}

enum Processes {
  static let protected: Set<String> = ["Finder", "Dock", "WindowServer", "loginwindow",
                                       "SystemUIServer", "ControlCenter", "Log Pose", "LogPose"]
  // Processos do próprio macOS se reabrem sozinhos ou deixam o sistema instável; ficam sem o botão Encerrar.
  static let systemPrefixes = ["/System/", "/usr/", "/sbin/", "/bin/", "/Library/Apple/"]

  static func list() -> [ProcGroup] {
    let r = sh("/bin/ps", ["-axo", "pid=,uid=,pcpu=,rss=,comm="])
    let me = getuid(), myPid = getpid()
    var groups: [String: ProcGroup] = [:]
    var mine: [String: Bool] = [:], system: [String: Bool] = [:]
    for line in r.out.split(separator: "\n") {
      let parts = line.split(separator: " ", maxSplits: 4, omittingEmptySubsequences: true)
      guard parts.count == 5, let pid = Int32(parts[0]), let uid = UInt32(parts[1]),
            let cpu = Double(parts[2]), let rss = Double(parts[3]) else { continue }
      let comm = String(parts[4])
      var appPath: String?
      if let range = comm.range(of: ".app/") { appPath = String(comm[..<range.lowerBound]) + ".app" }
      let name = appPath.map { (($0 as NSString).lastPathComponent as NSString).deletingPathExtension }
        ?? (comm as NSString).lastPathComponent
      let key = appPath != nil ? "app:\(name)" : "proc:\(name)"
      var g = groups[key] ?? ProcGroup(id: key, name: name, appPath: appPath, cpu: 0, mem: 0, pids: [], canQuit: false)
      g.cpu += cpu
      g.mem += rss * 1024
      g.pids.append(pid)
      groups[key] = g
      if uid != me { mine[key] = false }
      if !comm.hasPrefix("/") || systemPrefixes.contains(where: comm.hasPrefix) { system[key] = true }
      if pid == myPid { system[key] = true }
    }
    return groups.values.map { g in
      var g = g
      g.canQuit = mine[g.id] != false && system[g.id] != true && !protected.contains(g.name)
      return g
    }
  }

  static func quit(_ g: ProcGroup) -> ActionResult {
    guard g.canQuit else { return ActionResult(ok: false, message: "\(g.name) é protegido ou pertence ao sistema.") }
    if let path = g.appPath {
      // Pede para o app fechar como no menu Encerrar, dando chance de salvar documentos.
      let apps = NSWorkspace.shared.runningApplications.filter { $0.bundleURL?.path == path }
      if !apps.isEmpty {
        apps.forEach { $0.terminate() }
        return ActionResult(ok: true, message: "Pedi para \(g.name) encerrar.")
      }
    }
    var n = 0
    for pid in g.pids where pid != getpid() {
      if kill(pid, SIGTERM) == 0 { n += 1 }
    }
    return n > 0 ? ActionResult(ok: true, message: "\(n) processo(s) de \(g.name) encerrado(s).")
                 : ActionResult(ok: false, message: "O macOS não deixou encerrar \(g.name).")
  }
}

// ---------- limpeza ----------

struct CleanTarget: Identifiable {
  enum Kind { case command([String]), contents(String), files([String]), trash([String]) }
  let id: String
  let group: String
  let name: String
  let desc: String
  let kind: Kind
  var path: String?
  var minSize: Double = 1_000_000
  var size: Double = 0
  var fixedSize: Double? = nil   // tamanho já informado pela ferramenta (docker, ollama), sem medir pasta
  var count: Int? {
    switch kind { case .files(let f), .trash(let f): return f.count; default: return nil }
  }
}

enum Cleanup {
  static let caches = HOME + "/Library/Caches"
  static let downloads = HOME + "/Downloads"
  static let trash = HOME + "/.Trash"
  static let groupOrder = ["Sistema", "Desenvolvimento", "Xcode", "Modelos de IA", "Docker", "Projetos parados", "Downloads", "Caches de apps"]
  // Só estes grupos vêm marcados após a análise; o resto (modelos, node_modules, Docker, Downloads) você marca.
  static let preselected: Set<String> = ["Sistema", "Desenvolvimento", "Caches de apps"]

  static let knownCacheNames = [
    "com.spotify.client": "Spotify", "com.google.antigravity": "Antigravity", "Google": "Google / Chrome",
    "Dia": "Navegador Dia", "Codex": "Codex", "Steam": "Steam", "com.microsoft.teams2": "Microsoft Teams",
    "com.tinyspeck.slackmacgap": "Slack", "com.apple.Safari": "Safari",
  ]
  static let specialCaches: Set<String> = ["ms-playwright", "pip", "Homebrew", "Yarn"]
  // Caches protegidos pelo macOS (biblioteca de mídia): medir pede permissão e o du trava esperando.
  static let protectedCaches: Set<String> = ["com.apple.Music", "com.apple.TV"]

  static func list(_ dir: String) -> [String] {
    (try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? []
  }

  // Mantém só a versão mais recente de cada navegador baixado pelo Playwright.
  static func playwrightOld() -> [String] {
    let dir = caches + "/ms-playwright"
    var latest: [String: Int] = [:]
    let parsed: [(String, String, Int)] = list(dir).compactMap { n in
      guard let dash = n.lastIndex(of: "-"), let v = Int(n[n.index(after: dash)...]) else { return nil }
      return (n, String(n[..<dash]), v)
    }
    for (_, base, v) in parsed { latest[base] = max(latest[base] ?? 0, v) }
    return parsed.filter { $0.2 < latest[$0.1]! }.map { dir + "/" + $0.0 }
  }

  static func installers() -> [String] {
    list(downloads).filter { ["dmg", "pkg", "mpkg"].contains(($0 as NSString).pathExtension.lowercased()) }
      .map { downloads + "/" + $0 }
  }

  static func hash(_ path: String) -> String? {
    guard let h = FileHandle(forReadingAtPath: path) else { return nil }
    defer { try? h.close() }
    var sha = SHA256()
    while let chunk = try? h.read(upToCount: 4 << 20), !chunk.isEmpty { sha.update(data: chunk) }
    return sha.finalize().map { String(format: "%02x", $0) }.joined()
  }

  // Arquivos idênticos na raiz de Downloads; em cada grupo fica o de nome mais curto.
  static func duplicates() -> [String] {
    var bySize: [UInt64: [String]] = [:]
    for n in list(downloads) {
      let p = downloads + "/" + n
      guard let a = try? FileManager.default.attributesOfItem(atPath: p),
            a[.type] as? FileAttributeType == .typeRegular,
            let size = (a[.size] as? NSNumber)?.uint64Value, size >= 1024 else { continue }
      bySize[size, default: []].append(p)
    }
    var dups: [String] = []
    for files in bySize.values where files.count > 1 {
      var byHash: [String: [String]] = [:]
      for f in files { if let h = hash(f) { byHash[h, default: []].append(f) } }
      for same in byHash.values where same.count > 1 {
        let sorted = same.sorted {
          let a = ($0 as NSString).lastPathComponent, b = ($1 as NSString).lastPathComponent
          return a.count != b.count ? a.count < b.count : a < b
        }
        dups.append(contentsOf: sorted.dropFirst())
      }
    }
    return dups
  }

  static func buildTargets() -> [CleanTarget] {
    var t: [CleanTarget] = [
      CleanTarget(id: "npm", group: "Desenvolvimento", name: "Cache do npm", desc: "Pacotes baixados pelo npm. Ele baixa de novo quando precisar.",
                  kind: .command(["npm", "cache", "clean", "--force"]), path: HOME + "/.npm/_cacache"),
      CleanTarget(id: "pip", group: "Desenvolvimento", name: "Cache do pip", desc: "Pacotes Python baixados.",
                  kind: .command(["pip3", "cache", "purge"]), path: caches + "/pip"),
      CleanTarget(id: "brew", group: "Desenvolvimento", name: "Cache do Homebrew", desc: "Instaladores e versões antigas de fórmulas.",
                  kind: .command(["brew", "cleanup", "-s", "--prune=all"]), path: caches + "/Homebrew"),
      CleanTarget(id: "playwright", group: "Desenvolvimento", name: "Navegadores antigos do Playwright",
                  desc: "Mantém só a versão mais recente de cada navegador.", kind: .files(playwrightOld())),
      CleanTarget(id: "claude-vm", group: "Sistema", name: "Imagens de VM do Claude", desc: "O app baixa de novo se precisar.",
                  kind: .contents(HOME + "/Library/Application Support/Claude/vm_bundles")),
      CleanTarget(id: "logs", group: "Sistema", name: "Logs do usuário", desc: "Registros de diagnóstico dos apps.",
                  kind: .contents(HOME + "/Library/Logs")),
      CleanTarget(id: "installers", group: "Downloads", name: "Instaladores (.dmg, .pkg)", desc: "Vão para a Lixeira, não são apagados.",
                  kind: .trash(installers())),
      CleanTarget(id: "duplicates", group: "Downloads", name: "Arquivos duplicados",
                  desc: "Cópias idênticas; fica o de nome original. Vão para a Lixeira.", kind: .trash(duplicates())),
    ]
    t += devTargets()
    let fm = FileManager.default
    for n in list(caches).sorted() where !specialCaches.contains(n) && !protectedCaches.contains(n) {
      var isDir: ObjCBool = false
      guard fm.fileExists(atPath: caches + "/" + n, isDirectory: &isDir), isDir.boolValue else { continue }
      t.append(CleanTarget(id: "cache:\(n)", group: "Caches de apps", name: knownCacheNames[n] ?? n,
                           desc: "~/Library/Caches/\(n)", kind: .contents(caches + "/" + n), minSize: 20_000_000))
    }
    return t
  }

  // ---------- caches de desenvolvimento e de IA ----------

  // Primeiro executável encontrado entre os lugares de instalação comuns (o app herda um PATH mínimo).
  static func tool(_ name: String, extra: [String] = []) -> String? {
    (["/opt/homebrew/bin/", "/usr/local/bin/", "/usr/bin/"].map { $0 + name } + extra)
      .first { FileManager.default.isExecutableFile(atPath: $0) }
  }

  static func isDir(_ p: String) -> Bool {
    var d: ObjCBool = false
    return FileManager.default.fileExists(atPath: p, isDirectory: &d) && d.boolValue
  }

  static func tilde(_ p: String) -> String { p.replacingOccurrences(of: HOME, with: "~") }

  // "4.7 GB", "1.2GB", "512MB", "12.3kB", "0B" → bytes (base 1000, como docker e ollama mostram).
  static func parseSize(_ s: String) -> Double {
    let t = s.trimmingCharacters(in: .whitespaces)
    let num = t.prefix { $0.isNumber || $0 == "." }
    guard let v = Double(num) else { return 0 }
    let unit = t.dropFirst(num.count).trimmingCharacters(in: .whitespaces).uppercased()
    let mult: Double = unit.hasPrefix("T") ? 1e12 : unit.hasPrefix("G") ? 1e9 : unit.hasPrefix("M") ? 1e6 : unit.hasPrefix("K") ? 1e3 : 1
    return v * mult
  }

  static let projectRoots = ["Developer", "Projects", "projects", "code", "Code", "src", "repos", "dev"].map { HOME + "/" + $0 }
  static let staleDays = 30

  // node_modules de projetos sem mexer há 30 dias, em pastas de código (Documents fica de fora: pediria permissão).
  static func staleNodeModules() -> [(path: String, days: Int)] {
    let fm = FileManager.default
    var found: [(String, Int)] = []
    func mtime(_ p: String) -> Date? { (try? fm.attributesOfItem(atPath: p))?[.modificationDate] as? Date }
    func walk(_ dir: String, _ depth: Int) {
      guard depth <= 4 else { return }
      for n in list(dir) where !n.hasPrefix(".") && n != "Library" {
        let p = dir + "/" + n
        guard isDir(p) else { continue }
        if n == "node_modules" {
          let marks = [p, dir, dir + "/package.json", dir + "/package-lock.json", dir + "/pnpm-lock.yaml", dir + "/yarn.lock"]
          let last = marks.compactMap(mtime).max() ?? Date()
          let days = Int(Date().timeIntervalSince(last) / 86_400)
          if days >= staleDays { found.append((p, days)) }
        } else {
          walk(p, depth + 1)
        }
      }
    }
    // O disco ignora maiúsculas: ~/code e ~/Code são a mesma pasta. Cada pasta real entra uma vez só.
    var seen = Set<Int>()
    for r in projectRoots where isDir(r) {
      guard let id = (try? fm.attributesOfItem(atPath: r))?[.systemFileNumber] as? Int, seen.insert(id).inserted else { continue }
      walk(r, 0)
    }
    return found
  }

  static func devTargets() -> [CleanTarget] {
    var t: [CleanTarget] = []
    let xcode = HOME + "/Library/Developer/Xcode"
    t.append(CleanTarget(id: "xcode-derived", group: "Xcode", name: "DerivedData do Xcode",
                         desc: "Builds intermediários. O Xcode recria no próximo build.", kind: .contents(xcode + "/DerivedData")))
    for os in ["iOS", "watchOS", "tvOS", "macOS", "visionOS"] {
      t.append(CleanTarget(id: "xcode-ds-\(os)", group: "Xcode", name: "Símbolos de dispositivos \(os)",
                           desc: "\(os) DeviceSupport. Volta ao conectar o aparelho de novo.", kind: .contents(xcode + "/\(os) DeviceSupport")))
    }
    let archives = list(xcode + "/Archives").map { xcode + "/Archives/" + $0 }
    t.append(CleanTarget(id: "xcode-archives", group: "Xcode", name: "Archives do Xcode",
                         desc: "Builds de distribuição. Vão para a Lixeira.", kind: .trash(archives)))

    // Pacotes de JavaScript e Python.
    t.append(CleanTarget(id: "yarn", group: "Desenvolvimento", name: "Cache do Yarn", desc: "Pacotes baixados pelo Yarn.",
                         kind: .contents(caches + "/Yarn")))
    t.append(CleanTarget(id: "bun", group: "Desenvolvimento", name: "Cache do Bun", desc: "Pacotes baixados pelo Bun.",
                         kind: .contents(HOME + "/.bun/install/cache")))
    t.append(CleanTarget(id: "uv", group: "Desenvolvimento", name: "Cache do uv", desc: "Pacotes Python baixados pelo uv.",
                         kind: .contents(HOME + "/.cache/uv")))
    if let pnpm = tool("pnpm") {
      t.append(CleanTarget(id: "pnpm", group: "Desenvolvimento", name: "Store do pnpm (pacotes sem uso)",
                           desc: "Roda pnpm store prune: remove só o que nenhum projeto usa. O tamanho mostrado é o do store inteiro.",
                           kind: .command([pnpm, "store", "prune"]), path: HOME + "/Library/pnpm/store"))
    }

    // Modelos de IA: um item por modelo, sempre para a Lixeira (são downloads grandes, melhor poder desfazer).
    let hf = HOME + "/.cache/huggingface/hub"
    for n in list(hf).sorted() where n.hasPrefix("models--") || n.hasPrefix("datasets--") {
      let name = n.replacingOccurrences(of: "models--", with: "").replacingOccurrences(of: "datasets--", with: "dataset: ")
        .replacingOccurrences(of: "--", with: "/")
      t.append(CleanTarget(id: "hf:\(n)", group: "Modelos de IA", name: "Hugging Face · \(name)",
                           desc: "~/.cache/huggingface/hub. Vai para a Lixeira; baixa de novo quando um app pedir.", kind: .trash([hf + "/" + n]),
                           minSize: 20_000_000))
    }
    for (label, dir) in [("whisper.cpp", HOME + "/.cache/whisper-cpp"), ("LM Studio", HOME + "/.lmstudio/models"),
                         ("LM Studio", HOME + "/.cache/lm-studio/models"), ("PyTorch Hub", HOME + "/.cache/torch/hub")] {
      for n in list(dir).sorted() where !n.hasPrefix(".") {
        t.append(CleanTarget(id: "model:\(dir)/\(n)", group: "Modelos de IA", name: "\(label) · \(n)",
                             desc: "\(tilde(dir)). Vai para a Lixeira.", kind: .trash([dir + "/" + n]), minSize: 20_000_000))
      }
    }
    // Ollama guarda os modelos em blobs compartilhados: só o próprio ollama rm remove direito.
    if let ollama = tool("ollama", extra: ["/Applications/Ollama.app/Contents/Resources/ollama"]) {
      let r = sh(ollama, ["list"], timeout: 10)
      if r.ok {
        for line in r.out.split(separator: "\n").dropFirst() {
          let cols = line.components(separatedBy: "  ").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
          guard cols.count >= 3 else { continue }
          t.append(CleanTarget(id: "ollama:\(cols[0])", group: "Modelos de IA", name: "Ollama · \(cols[0])",
                               desc: "Roda ollama rm \(cols[0]). Não vai para a Lixeira.", kind: .command([ollama, "rm", cols[0]]),
                               fixedSize: parseSize(cols[2])))
        }
      }
    }

    // Docker: só pelos comandos oficiais e só se estiver instalado e rodando. O tamanho é o "recuperável" do docker system df.
    if let docker = tool("docker", extra: ["/Applications/Docker.app/Contents/Resources/bin/docker"]) {
      let r = sh(docker, ["system", "df", "--format", "{{.Type}}\t{{.Reclaimable}}"], timeout: 15)
      if r.ok {
        var rec: [String: Double] = [:]
        for line in r.out.split(separator: "\n") {
          let c = line.split(separator: "\t")
          if c.count == 2 { rec[String(c[0])] = parseSize(String(c[1])) }
        }
        t.append(CleanTarget(id: "docker-build", group: "Docker", name: "Cache de build",
                             desc: "docker builder prune -f", kind: .command([docker, "builder", "prune", "-f"]), fixedSize: rec["Build Cache"] ?? 0))
        t.append(CleanTarget(id: "docker-containers", group: "Docker", name: "Containers parados",
                             desc: "docker container prune -f", kind: .command([docker, "container", "prune", "-f"]), fixedSize: rec["Containers"] ?? 0))
        t.append(CleanTarget(id: "docker-images", group: "Docker", name: "Imagens sem uso",
                             desc: "docker image prune -a -f (imagens que nenhum container usa; baixam de novo no próximo pull)",
                             kind: .command([docker, "image", "prune", "-a", "-f"]), fixedSize: rec["Images"] ?? 0))
      }
    }

    for (p, days) in staleNodeModules() {
      let project = ((p as NSString).deletingLastPathComponent as NSString).lastPathComponent
      t.append(CleanTarget(id: "nm:\(p)", group: "Projetos parados", name: "\(project) · node_modules",
                           desc: "\(tilde(p)) · sem mexer há \(days) dias. Vai para a Lixeira; npm install recria.",
                           kind: .trash([p]), minSize: 10_000_000))
    }
    return t
  }

  /// `progress` recebe a fração dos itens já medidos (chamado de várias threads).
  static func scan(progress: ((Double) -> Void)? = nil) -> (items: [CleanTarget], trash: Double) {
    let targets = buildTargets()
    var sized = targets
    let lock = NSLock()
    var done = 0
    sized.withUnsafeMutableBufferPointer { buf in
      let count = buf.count
      DispatchQueue.concurrentPerform(iterations: count) { i in
        defer { lock.lock(); done += 1; let f = Double(done) / Double(count); lock.unlock(); progress?(f) }
        let t = buf[i]
        let fm = FileManager.default
        if let fs = t.fixedSize { buf[i].size = fs; return }
        switch t.kind {
        case .files(let f), .trash(let f): buf[i].size = f.reduce(0) { $0 + sizeOf($1) }
        case .contents(let p): buf[i].size = fm.fileExists(atPath: p) ? sizeOf(p) : 0
        case .command: buf[i].size = t.path.map { fm.fileExists(atPath: $0) ? sizeOf($0) : 0 } ?? 0
        }
      }
    }
    return (sized.filter { $0.size > $0.minSize }, sizeOf(trash))
  }

  // Apaga o conteúdo de uma pasta da lista fixa; nunca a pasta em si.
  static func emptyDir(_ dir: String) -> (removed: Int, failed: Int) {
    var removed = 0, failed = 0
    for e in list(dir) {
      do { try FileManager.default.removeItem(atPath: dir + "/" + e); removed += 1 } catch { failed += 1 }
    }
    return (removed, failed)
  }

  static func clean(_ t: CleanTarget) -> ActionResult {
    switch t.kind {
    case .command(let c):
      let r = sh(c[0], Array(c.dropFirst()), timeout: 180)
      return ActionResult(ok: r.ok, message: r.ok ? "Limpo" : (r.err.split(separator: "\n").last.map(String.init) ?? "Falhou"))
    case .contents(let dir):
      let r = emptyDir(dir)
      return ActionResult(ok: r.failed == 0, message: r.failed > 0 ? "\(r.removed) itens removidos, \(r.failed) em uso" : "Limpo")
    case .files(let files):
      var n = 0
      for f in files { if (try? FileManager.default.removeItem(atPath: f)) != nil { n += 1 } }
      return ActionResult(ok: n == files.count, message: "\(n) removidos")
    case .trash(let files):
      var n = 0
      for f in files { if (try? FileManager.default.trashItem(at: URL(fileURLWithPath: f), resultingItemURL: nil)) != nil { n += 1 } }
      return ActionResult(ok: n == files.count, message: "\(n) enviados para a Lixeira")
    }
  }

  static func emptyTrash() -> ActionResult {
    let r = sh("/usr/bin/osascript", ["-e", "tell application \"Finder\" to empty trash"], timeout: 180)
    return r.ok ? ActionResult(ok: true, message: "Lixeira esvaziada.")
                : ActionResult(ok: false, message: "O Finder não esvaziou a Lixeira: \(r.err.trimmingCharacters(in: .whitespacesAndNewlines))")
  }
}

// ---------- armazenamento ----------

struct SizedItem: Codable, Identifiable, Hashable {
  var id: String { path }
  let name: String
  let path: String
  let size: Double
}

struct StorageReport: Codable {
  var home: [SizedItem] = []
  var library: [SizedItem] = []
  var big: [SizedItem] = []
  var at: Date?
}

enum Storage {
  static let homeDirs = ["Downloads", "Desktop", "Movies", "Library", "Documents", "Developer", "Pictures", "Music", ".npm", ".cache", ".Trash"]
  static let detailDirs: Set<String> = ["Downloads", "Desktop", "Movies", "Library"]
  static let cacheFile: URL = {
    let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("Log Pose", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir.appendingPathComponent("storage.json")
  }()

  static func load() -> StorageReport? {
    guard let d = try? Data(contentsOf: cacheFile) else { return nil }
    let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
    return try? dec.decode(StorageReport.self, from: d)
  }

  static func save(_ r: StorageReport) {
    let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
    try? enc.encode(r).write(to: cacheFile)
  }

  // du -d 1 numa pasta: devolve o total e o tamanho de cada filho numa única varredura.
  static func duChildren(_ dir: String) -> (total: Double, children: [SizedItem]) {
    let r = sh("/usr/bin/du", ["-k", "-d", "1", dir], timeout: 15 * 60)
    var total = 0.0
    var children: [SizedItem] = []
    for line in r.out.split(separator: "\n") {
      guard let tab = line.firstIndex(of: "\t"), let kb = Double(line[..<tab]) else { continue }
      let p = String(line[line.index(after: tab)...])
      if p == dir { total = kb * 1024 } else {
        children.append(SizedItem(name: (p as NSString).lastPathComponent, path: p, size: kb * 1024))
      }
    }
    return (total, children)
  }

  // Mede a pasta pessoal uma pasta por vez e avisa o progresso a cada passo (leva minutos).
  static func run(progress: @escaping (StorageReport, String?) -> Void) -> StorageReport {
    var rep = StorageReport()
    for d in homeDirs {
      let p = HOME + "/" + d
      guard FileManager.default.fileExists(atPath: p) else { continue }
      progress(rep, d)
      if detailDirs.contains(d) {
        let (total, children) = duChildren(p)
        rep.home.append(SizedItem(name: d, path: p, size: total))
        if d == "Library" {
          rep.library = Array(children.sorted { $0.size > $1.size }.prefix(10))
        } else {
          rep.big.append(contentsOf: children.filter { $0.size > 200_000_000 })
        }
      } else {
        rep.home.append(SizedItem(name: d, path: p, size: sizeOf(p)))
      }
      rep.home.sort { $0.size > $1.size }
      rep.big.sort { $0.size > $1.size }
    }
    rep.big = Array(rep.big.prefix(20))
    rep.at = Date()
    save(rep)
    return rep
  }
}

// ---------- inicialização e manutenção ----------

struct LaunchItem: Identifiable {
  var id: String { file }
  let label: String
  let scope: String
  let file: String
  let running: Bool
}

enum Maintenance {
  static func launchItems() -> [LaunchItem] {
    let dirs = [(HOME + "/Library/LaunchAgents", "Usuário"), ("/Library/LaunchAgents", "Todos os usuários"),
                ("/Library/LaunchDaemons", "Sistema")]
    let loaded = sh("/bin/launchctl", ["list"]).out
    var out: [LaunchItem] = []
    for (dir, scope) in dirs {
      for n in Cleanup.list(dir).sorted() where n.hasSuffix(".plist") {
        let label = String(n.dropLast(6))
        out.append(LaunchItem(label: label, scope: scope, file: dir + "/" + n, running: loaded.contains(label)))
      }
    }
    return out
  }

  static func quickLook() -> ActionResult {
    let r = sh("/usr/bin/qlmanage", ["-r", "cache"])
    return ActionResult(ok: r.ok, message: r.ok ? "Cache do Quick Look limpo." : "Não foi possível limpar o Quick Look.")
  }

  static func reloadDock() -> ActionResult {
    let r = sh("/usr/bin/killall", ["Dock"])
    return ActionResult(ok: r.ok, message: r.ok ? "A Dock foi recarregada." : "Não foi possível recarregar a Dock.")
  }

  static func eject(_ v: VolumeInfo) -> ActionResult {
    do {
      try NSWorkspace.shared.unmountAndEjectDevice(at: URL(fileURLWithPath: v.mount))
      return ActionResult(ok: true, message: "\(v.name) foi ejetado. Já pode desconectar.")
    } catch {
      return ActionResult(ok: false, message: "Não foi possível ejetar \(v.name): algum app está usando o disco.")
    }
  }

  static func reveal(_ path: String) {
    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
  }
}
