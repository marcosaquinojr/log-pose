// Leitura das métricas do sistema direto das APIs do macOS (Mach, sysctl, IOKit, getifaddrs).
import Foundation
import AppKit
import IOKit
import IOKit.ps

let HOME = FileManager.default.homeDirectoryForCurrentUser.path

// ---------- utilitários ----------

struct ShellResult { let ok: Bool; let out: String; let err: String }

// Roda um comando e devolve a saída mesmo quando ele sai com erro (du em pastas protegidas, por exemplo).
@discardableResult
func sh(_ cmd: String, _ args: [String] = [], timeout: TimeInterval = 20) -> ShellResult {
  let p = Process()
  p.executableURL = URL(fileURLWithPath: cmd.hasPrefix("/") ? cmd : "/usr/bin/env")
  p.arguments = cmd.hasPrefix("/") ? args : [cmd] + args
  // Apps abertos pelo launchd herdam um PATH mínimo; a limpeza precisa de npm, brew e pip3.
  var env = ProcessInfo.processInfo.environment
  env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
  p.environment = env
  let out = Pipe(), err = Pipe()
  p.standardOutput = out
  p.standardError = err
  do { try p.run() } catch { return ShellResult(ok: false, out: "", err: error.localizedDescription) }

  var outData = Data(), errData = Data()
  let group = DispatchGroup()
  group.enter(); DispatchQueue.global().async { outData = out.fileHandleForReading.readDataToEndOfFile(); group.leave() }
  group.enter(); DispatchQueue.global().async { errData = err.fileHandleForReading.readDataToEndOfFile(); group.leave() }
  let killer = DispatchWorkItem { if p.isRunning { p.terminate() } }
  DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)
  group.wait()
  p.waitUntilExit()
  killer.cancel()
  return ShellResult(ok: p.terminationStatus == 0, out: String(decoding: outData, as: UTF8.self),
                     err: String(decoding: errData, as: UTF8.self))
}

func sizeOf(_ path: String) -> Double {
  let r = sh("/usr/bin/du", ["-sk", path], timeout: 120)
  return (Double(r.out.split(separator: "\t").first ?? "") ?? 0) * 1024
}

func sysctlString(_ name: String) -> String? {
  var size = 0
  guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
  var buf = [CChar](repeating: 0, count: size)
  guard sysctlbyname(name, &buf, &size, nil, 0) == 0 else { return nil }
  return String(cString: buf)
}

func sysctlValue<T>(_ name: String, _ initial: T) -> T? {
  var v = initial
  var size = MemoryLayout<T>.size
  let ok = withUnsafeMutableBytes(of: &v) { sysctlbyname(name, $0.baseAddress, &size, nil, 0) == 0 }
  return ok ? v : nil
}

// ---------- formatação ----------

private let fileFormatter: ByteCountFormatter = {
  let f = ByteCountFormatter(); f.countStyle = .file; return f
}()
private let memFormatter: ByteCountFormatter = {
  let f = ByteCountFormatter(); f.countStyle = .memory; return f
}()

func fmtBytes(_ b: Double) -> String { fileFormatter.string(fromByteCount: Int64(max(b, 0))) }
func fmtMem(_ b: Double) -> String { memFormatter.string(fromByteCount: Int64(max(b, 0))) }
func fmtRate(_ b: Double) -> String { b < 1000 ? "\(Int(b)) B/s" : "\(fmtBytes(b))/s" }
func pct(_ v: Double) -> String { "\(Int((v * 100).rounded()))%" }

func fmtUptime(_ s: TimeInterval) -> String {
  let d = Int(s) / 86400, h = Int(s) % 86400 / 3600, m = Int(s) % 3600 / 60
  return d > 0 ? "\(d) d \(h) h" : h > 0 ? "\(h) h \(m) min" : "\(m) min"
}

// ---------- modelos ----------

struct MemoryInfo {
  var total: Double, used: Double, app: Double, wired: Double, compressed: Double, cached: Double
  var swapUsed: Double, swapTotal: Double
  var pressure: Double?
}

struct VolumeInfo: Identifiable, Hashable {
  var id: String { mount }
  let name: String, mount: String
  let size: Double, avail: Double
  let isInternal: Bool, readOnly: Bool, ejectable: Bool
  var used: Double { max(size - avail, 0) }
  var fraction: Double { size > 0 ? used / size : 0 }
}

struct BatteryInfo {
  let percent: Int
  let charging: Bool, onAC: Bool, charged: Bool
  let minutesLeft: Int?
  let cycles: Int?
  let health: Double?
  var maxMAh: Int? = nil        // capacidade máxima atual (AppleRawMaxCapacity)
  var designMAh: Int? = nil     // capacidade de fábrica
  var condition: String? = nil  // "Normal" ou "Serviço recomendado", como em Ajustes › Bateria
  var source: String { onAC ? "Carregador" : "Bateria" }
  var state: String { charged ? "Carregada" : charging ? "Carregando" : onAC ? "Conectada" : "Descarregando" }
}

struct HardwareInfo {
  static let nicknameKey = "maquina.apelido"
  static let systemName = Host.current().localizedName ?? "Seu Mac"
  // Apelido salvo só no app; o nome do macOS (Ajustes › Geral › Sobre) não muda.
  var computerName: String {
    let n = (UserDefaults.standard.string(forKey: Self.nicknameKey) ?? "").trimmingCharacters(in: .whitespaces)
    return n.isEmpty ? Self.systemName : n
  }
  var model = "Mac"
  var chip = sysctlString("machdep.cpu.brand_string") ?? "Apple Silicon"
  var memory = Double(sysctlValue("hw.memsize", UInt64(0)) ?? 0)
  var macos: String = {
    let v = ProcessInfo.processInfo.operatingSystemVersion
    return "\(v.majorVersion).\(v.minorVersion)" + (v.patchVersion > 0 ? ".\(v.patchVersion)" : "")
  }()
  var cores = ProcessInfo.processInfo.processorCount
}

struct Overview {
  var cpu: Double
  var cores: [Double]
  var mem: MemoryInfo
  var volumes: [VolumeInfo]
  var battery: BatteryInfo?
  var rx: Double, tx: Double
  var hw: HardwareInfo
  var uptime: TimeInterval
  var load: [Double]
  var root: VolumeInfo? { volumes.first { $0.isInternal } }
}

// ---------- coletor ----------

let metricsQueue = DispatchQueue(label: "logpose.metrics", qos: .utility)

// Guarda as amostras anteriores (CPU e rede) para calcular taxas. Use sempre em metricsQueue.
final class SystemSampler {
  private var prevCPU: [[UInt32]] = []
  private var prevNet: [String: (rx: UInt32, tx: UInt32)] = [:]
  private var prevNetTime: Date?
  var hardware = HardwareInfo()

  init() {
    // O nome comercial do modelo ("MacBook Air") só vem do system_profiler, que é lento.
    DispatchQueue.global(qos: .utility).async { [weak self] in
      let r = sh("/usr/sbin/system_profiler", ["SPHardwareDataType", "-json"], timeout: 20)
      guard let data = r.out.data(using: .utf8),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let item = (json["SPHardwareDataType"] as? [[String: Any]])?.first,
            let name = item["machine_name"] as? String else { return }
      metricsQueue.async { self?.hardware.model = name }
    }
  }

  func overview() -> Overview {
    let (cpu, cores) = cpuUsage()
    let (rx, tx) = network()
    return Overview(cpu: cpu, cores: cores, mem: memory(), volumes: volumes(), battery: battery(),
                    rx: rx, tx: tx, hw: hardware, uptime: uptime(), load: loadAverage())
  }

  func cpuUsage() -> (Double, [Double]) {
    var count: natural_t = 0
    var info: processor_info_array_t?
    var infoCount: mach_msg_type_number_t = 0
    guard host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &count, &info, &infoCount) == KERN_SUCCESS,
          let info else { return (0, []) }
    defer {
      vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: info)),
                    vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride))
    }
    let states = Int(CPU_STATE_MAX)
    let now: [[UInt32]] = (0..<Int(count)).map { i in
      (0..<states).map { UInt32(bitPattern: info[i * states + $0]) }
    }
    let cores: [Double] = now.enumerated().map { i, t in
      let p = i < prevCPU.count ? prevCPU[i] : t
      let user = t[Int(CPU_STATE_USER)] &- p[Int(CPU_STATE_USER)]
      let sys = t[Int(CPU_STATE_SYSTEM)] &- p[Int(CPU_STATE_SYSTEM)]
      let nice = t[Int(CPU_STATE_NICE)] &- p[Int(CPU_STATE_NICE)]
      let idle = t[Int(CPU_STATE_IDLE)] &- p[Int(CPU_STATE_IDLE)]
      let busy = Double(user) + Double(sys) + Double(nice)
      let total = busy + Double(idle)
      return total > 0 ? busy / total : 0
    }
    prevCPU = now
    return (cores.isEmpty ? 0 : cores.reduce(0, +) / Double(cores.count), cores)
  }

  func memory() -> MemoryInfo {
    var stats = vm_statistics64()
    var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
    _ = withUnsafeMutablePointer(to: &stats) {
      $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
      }
    }
    let page = Double(vm_kernel_page_size)
    let total = Double(ProcessInfo.processInfo.physicalMemory)
    let wired = Double(stats.wire_count) * page
    let compressed = Double(stats.compressor_page_count) * page
    let anon = Double(stats.internal_page_count) * page
    let purgeable = Double(stats.purgeable_count) * page
    let app = max(anon - purgeable, 0)
    let cached = Double(stats.external_page_count) * page

    var swap = xsw_usage()
    var size = MemoryLayout<xsw_usage>.size
    sysctlbyname("vm.swapusage", &swap, &size, nil, 0)
    let level = sysctlValue("kern.memorystatus_level", Int32(-1)).flatMap { $0 >= 0 ? Double($0) : nil }

    return MemoryInfo(total: total, used: min(app + wired + compressed, total), app: app, wired: wired,
                      compressed: compressed, cached: cached,
                      swapUsed: Double(swap.xsu_used), swapTotal: Double(swap.xsu_total),
                      pressure: level.map { (100 - $0) / 100 })
  }

  func volumes() -> [VolumeInfo] {
    let keys: [URLResourceKey] = [.volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityKey,
                                  .volumeAvailableCapacityForImportantUsageKey, .volumeIsInternalKey,
                                  .volumeIsReadOnlyKey, .volumeIsRootFileSystemKey, .volumeIsEjectableKey,
                                  .volumeIsRemovableKey]
    let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
    var out: [VolumeInfo] = []
    for url in urls {
      guard let v = try? url.resourceValues(forKeys: Set(keys)), let size = v.volumeTotalCapacity, size > 0 else { continue }
      let isRoot = v.volumeIsRootFileSystem ?? false
      if !isRoot && !url.path.hasPrefix("/Volumes/") { continue }
      // No disco do sistema, o espaço "livre" inclui o que o macOS pode liberar sozinho, como o Finder mostra.
      let avail = isRoot ? Double(v.volumeAvailableCapacityForImportantUsage ?? Int64(v.volumeAvailableCapacity ?? 0))
                         : Double(v.volumeAvailableCapacity ?? 0)
      out.append(VolumeInfo(name: isRoot ? (v.volumeName ?? "Macintosh HD") : (v.volumeName ?? url.lastPathComponent),
                            mount: url.path, size: Double(size), avail: avail,
                            isInternal: isRoot || (v.volumeIsInternal ?? false) && !(v.volumeIsRemovable ?? false),
                            readOnly: v.volumeIsReadOnly ?? false,
                            ejectable: !isRoot && ((v.volumeIsEjectable ?? false) || (v.volumeIsRemovable ?? false) || !(v.volumeIsInternal ?? true))))
    }
    return out.sorted { a, b in a.mount == "/" ? true : b.mount == "/" ? false : a.name < b.name }
  }

  func battery() -> BatteryInfo? {
    let snap = IOPSCopyPowerSourcesInfo().takeRetainedValue()
    let list = IOPSCopyPowerSourcesList(snap).takeRetainedValue() as [CFTypeRef]
    for ps in list {
      guard let d = IOPSGetPowerSourceDescription(snap, ps)?.takeUnretainedValue() as? [String: Any],
            (d[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType else { continue }
      let cur = d[kIOPSCurrentCapacityKey] as? Int ?? 0
      let max = d[kIOPSMaxCapacityKey] as? Int ?? 100
      let onAC = (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
      let charging = d[kIOPSIsChargingKey] as? Bool ?? false
      let minutes = (charging ? d[kIOPSTimeToFullChargeKey] : d[kIOPSTimeToEmptyKey]) as? Int

      var cycles: Int?, health: Double?, maxMAh: Int?, designMAh: Int?
      let svc = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
      if svc != 0 {
        func prop(_ k: String) -> Int? {
          (IORegistryEntryCreateCFProperty(svc, k as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? NSNumber)?.intValue
        }
        cycles = prop("CycleCount")
        if let design = prop("DesignCapacity"), let raw = prop("AppleRawMaxCapacity"), design > 0 {
          // Mesmo número de Ajustes › Bateria; a conta crua (mAh atuais ÷ de fábrica) só se a Apple não responder.
          health = appleMaxCapacity() ?? Double(raw) / Double(design)
          maxMAh = raw; designMAh = design
        }
        IOObjectRelease(svc)
      }
      return BatteryInfo(percent: max > 0 ? cur * 100 / max : cur, charging: charging, onAC: onAC,
                         charged: d[kIOPSIsChargedKey] as? Bool ?? false,
                         minutesLeft: (minutes ?? -1) > 0 ? minutes : nil, cycles: cycles, health: health,
                         maxMAh: maxMAh, designMAh: designMAh,
                         condition: (d[kIOPSBatteryHealthKey] as? String).map { $0 == "Good" ? "Normal" : "Serviço recomendado" })
    }
    return nil
  }

  // Bytes por segundo somando Wi‑Fi, cabo, VPN e pontes. Os contadores são de 32 bits e dão a volta.
  func network() -> (Double, Double) {
    var head: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&head) == 0 else { return (0, 0) }
    defer { freeifaddrs(head) }
    var now: [String: (rx: UInt32, tx: UInt32)] = [:]
    var p = head
    while let a = p {
      let i = a.pointee
      p = i.ifa_next
      guard let addr = i.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK), let data = i.ifa_data else { continue }
      let name = String(cString: i.ifa_name)
      guard name.hasPrefix("en") || name.hasPrefix("utun") || name.hasPrefix("bridge") else { continue }
      let d = data.assumingMemoryBound(to: if_data.self).pointee
      now[name] = (d.ifi_ibytes, d.ifi_obytes)
    }
    let t = Date()
    defer { prevNet = now; prevNetTime = t }
    guard let last = prevNetTime else { return (0, 0) }
    let dt = t.timeIntervalSince(last)
    guard dt > 0 else { return (0, 0) }
    var rx = 0.0, tx = 0.0
    for (k, v) in now {
      guard let old = prevNet[k] else { continue }
      rx += Double(v.rx &- old.rx)
      tx += Double(v.tx &- old.tx)
    }
    return (rx / dt, tx / dt)
  }

  func uptime() -> TimeInterval {
    guard let boot = sysctlValue("kern.boottime", timeval()) else { return ProcessInfo.processInfo.systemUptime }
    return Date().timeIntervalSince1970 - Double(boot.tv_sec)
  }

  func loadAverage() -> [Double] {
    var l = [Double](repeating: 0, count: 3)
    getloadavg(&l, 3)
    return l
  }
}

// "Capacidade máxima" como a Apple mostra (conta própria, não sai dos mAh). Lida do system_profiler
// no máximo uma vez por hora, porque leva ~1 s e o valor quase não muda.
private var appleCapacityCache: (value: Double?, at: Date)?
func appleMaxCapacity(now: Date = Date()) -> Double? {
  if let c = appleCapacityCache, now.timeIntervalSince(c.at) < 3600 { return c.value }
  let p = Process()
  p.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
  p.arguments = ["SPPowerDataType", "-json"]
  let out = Pipe(); p.standardOutput = out; p.standardError = FileHandle.nullDevice
  var value: Double?
  if (try? p.run()) != nil {
    let data = out.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    value = parseAppleMaxCapacity(data)
  }
  appleCapacityCache = (value, now)
  return value
}

func parseAppleMaxCapacity(_ data: Data) -> Double? {
  guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
        let items = root["SPPowerDataType"] as? [[String: Any]] else { return nil }
  for i in items {
    if let h = i["sppower_battery_health_info"] as? [String: Any],
       let s = h["sppower_battery_health_maximum_capacity"] as? String,
       let n = Double(s.replacingOccurrences(of: "%", with: "")) { return n / 100 }
  }
  return nil
}
