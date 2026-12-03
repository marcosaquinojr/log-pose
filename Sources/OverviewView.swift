// Visão geral: StatCards, AreaChartCard da CPU, composição da memória, rede e discos.
import SwiftUI
import Charts

struct OverviewView: View {
  @EnvironmentObject var m: Monitor

  var body: some View {
    Page {
      if let ov = m.overview {
        PageHeader(breadcrumbs: ["Log Pose", "Visão geral"], title: ov.hw.computerName,
                   description: "\(ov.hw.model) com \(ov.hw.chip), \(fmtMem(ov.hw.memory)) de memória e macOS \(ov.hw.macos).",
                   meta: [PageMeta(icon: "clock", label: "Ligado há", value: fmtUptime(ov.uptime)),
                          PageMeta(icon: "cpu", label: "Núcleos", value: "\(ov.hw.cores)")]) {
          HealthBadge(ov: ov)
        }

        LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 180), spacing: CS.gap), count: 4), spacing: CS.gap) {
          StatCard(icon: "cpu", tone: .blue, label: "CPU", value: pct(ov.cpu), gauge: ov.cpu,
                   footer: "Carga média \(String(format: "%.2f", ov.load.first ?? 0))")
          StatCard(icon: "memorychip", tone: .purple, label: "Memória em uso", value: fmtMem(ov.mem.used),
                   gauge: ov.mem.used / ov.mem.total,
                   // A cor segue a pressão, não o uso: o macOS sempre ocupa a RAM livre com cache.
                   gaugeColor: CS.level((ov.mem.pressure ?? 0) * 1.25),
                   footer: "de \(fmtMem(ov.mem.total))" + (ov.mem.pressure.map { " · pressão \(pct($0))" } ?? ""),
                   footerTone: pressureTone(ov.mem.pressure))
          if let d = ov.root {
            StatCard(icon: "internaldrive", tone: .sky, label: "Disco livre", value: fmtBytes(d.avail), gauge: d.fraction,
                     footer: "\(pct(d.fraction)) de \(fmtBytes(d.size)) ocupados",
                     footerTone: d.avail < 20e9 ? .danger : d.fraction > 0.85 ? .warning : .success)
          }
          if let b = ov.battery {
            StatCard(icon: b.onAC ? "battery.100percent.bolt" : "battery.75percent", tone: .emerald, label: "Bateria",
                     value: "\(b.percent)%", gauge: Double(b.percent) / 100,
                     gaugeColor: b.percent <= 15 && !b.onAC ? CS.danger : CS.success,
                     footer: batteryFooter(b), footerTone: b.onAC ? .success : b.percent <= 15 ? .danger : nil)
          }
        }

        HStack(alignment: .top, spacing: CS.gap) {
          CPUChartCard(ov: ov, history: m.cpuHistory)
          MemoryCard(ov: ov)
        }

        if let b = ov.battery { BatteryCard(b: b) }

        DisksCard(volumes: ov.volumes)
      } else {
        EmptyState(icon: "hourglass", title: "Lendo o sistema", description: "Os indicadores aparecem em instantes.")
      }
    }
  }

  func pressureTone(_ p: Double?) -> Tone? {
    guard let p else { return nil }
    return p > 0.7 ? .danger : p > 0.55 ? .warning : .success
  }

  func batteryFooter(_ b: BatteryInfo) -> String {
    var s = b.state
    if let min = b.minutesLeft { s += " · \(min / 60)h\(String(format: "%02d", min % 60))" }
    if let h = b.health { s += " · saúde \(pct(h))" }
    if let c = b.cycles { s += " · \(c) ciclos" }
    return s
  }
}

struct HealthBadge: View {
  let ov: Overview

  var body: some View {
    let issues = problems
    Badge(text: issues.isEmpty ? "Tudo certo" : issues.joined(separator: " · "),
          tone: issues.isEmpty ? .success : .warning, dot: true)
  }

  var problems: [String] {
    var p: [String] = []
    if ov.cpu > 0.85 { p.append("CPU alta") }
    if (ov.mem.pressure ?? 0) > 0.7 { p.append("Memória apertada") }
    if let d = ov.root, d.avail < 20e9 { p.append("Pouco espaço") }
    if let b = ov.battery, b.percent <= 15, !b.onAC { p.append("Bateria baixa") }
    return p
  }
}

// AreaChartCard: título, número de destaque, variação e série com área.
struct CPUChartCard: View {
  let ov: Overview
  let history: [Double]

  var average: Double { history.isEmpty ? 0 : history.reduce(0, +) / Double(history.count) }

  var body: some View {
    Card(padding: CS.chartPad) {
      VStack(alignment: .leading, spacing: 24) {
        VStack(alignment: .leading, spacing: 8) {
          CardHeader(title: "Processador", subtitle: "Últimos 3 minutos, uma leitura a cada 3 s") {
            Badge(text: "média \(pct(average))", tone: .neutral)
          }
          HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(pct(ov.cpu)).font(CS.dot(64)).foregroundStyle(CS.textBrand).monospacedDigit()
            Overline(text: "agora")
          }
        }
        Chart(Array(history.enumerated()), id: \.offset) { i, v in
          AreaMark(x: .value("t", i), y: .value("CPU", v))
            .interpolationMethod(.monotone)
            .foregroundStyle(LinearGradient(colors: [CS.chart1.opacity(0.28), CS.chart1.opacity(0.02)], startPoint: .top, endPoint: .bottom))
          LineMark(x: .value("t", i), y: .value("CPU", v))
            .interpolationMethod(.monotone)
            .foregroundStyle(CS.chart1)
            .lineStyle(StrokeStyle(lineWidth: 2))
        }
        .chartYScale(domain: 0...1)
        .chartXScale(domain: 0...(Monitor.historySize - 1))
        .chartXAxis(.hidden)
        .chartYAxis {
          AxisMarks(position: .leading, values: [0, 0.5, 1]) { v in
            AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [3, 3])).foregroundStyle(CS.border)
            AxisValueLabel { Text(pct(v.as(Double.self) ?? 0)).font(CS.caption).foregroundStyle(CS.textTertiary) }
          }
        }
        .frame(height: 140)

        VStack(alignment: .leading, spacing: 8) {
          Overline(text: "Por núcleo")
          HStack(alignment: .bottom, spacing: 4) {
            ForEach(Array(ov.cores.enumerated()), id: \.offset) { _, c in
              VStack(spacing: 0) {
                Spacer(minLength: 0)
                Rectangle().fill(CS.level(c)).frame(height: max(3, 36 * c))
              }
              .frame(maxWidth: .infinity).frame(height: 36)
              .background(CS.track.opacity(0.6))
            }
          }
        }
      }
    }
  }
}

struct MemoryCard: View {
  let ov: Overview

  var parts: [(String, Double, Color)] {
    [("Apps", ov.mem.app, CS.chart1), ("Sistema", ov.mem.wired, CS.chart5),
     ("Comprimida", ov.mem.compressed, CS.chart2), ("Cache de arquivos", ov.mem.cached, CS.borderStrong)]
  }

  var body: some View {
    Card(padding: CS.chartPad) {
      VStack(alignment: .leading, spacing: 24) {
        CardHeader(title: "Memória", subtitle: "\(fmtMem(ov.mem.used)) de \(fmtMem(ov.mem.total)) em uso") {
          if let p = ov.mem.pressure {
            Badge(text: "Pressão \(pct(p))", tone: p > 0.7 ? .danger : p > 0.55 ? .warning : .success, dot: true)
          }
        }
        VStack(alignment: .leading, spacing: 16) {
            StackedSegmentedBar(parts: parts.map { ($0.1 / ov.mem.total, $0.2) }).frame(height: 16)

          VStack(spacing: 10) {
            ForEach(parts, id: \.0) { name, v, c in
              HStack(spacing: 8) {
                Rectangle().fill(c).frame(width: 8, height: 8)
                Text(name).font(CS.bodySM).foregroundStyle(CS.textBody)
                Spacer()
                Text(fmtMem(v)).font(CS.dot(16)).foregroundStyle(CS.textPrimary).monospacedDigit()
              }
            }
          }
        }

        Rectangle().fill(CS.border).frame(height: 1)
        HStack(spacing: 0) {
          InlineStat(label: "Download", value: fmtRate(ov.rx)).frame(maxWidth: .infinity, alignment: .leading)
          InlineStat(label: "Upload", value: fmtRate(ov.tx)).frame(maxWidth: .infinity, alignment: .leading)
          InlineStat(label: "Swap", value: ov.mem.swapUsed > 0 ? fmtMem(ov.mem.swapUsed) : "0").frame(maxWidth: .infinity, alignment: .leading)
        }
      }
    }
  }
}

struct DisksCard: View {
  @EnvironmentObject var m: Monitor
  let volumes: [VolumeInfo]

  var body: some View {
    Card(padding: 0) {
      VStack(alignment: .leading, spacing: 0) {
        CardHeader(title: "Discos", subtitle: "\(volumes.count) volumes montados").padding(CS.chartPad)
        Rectangle().fill(CS.border).frame(height: 1)
        ForEach(volumes) { v in
          TableRowView { _ in
            Image(systemName: v.isInternal ? "internaldrive.fill" : v.readOnly ? "opticaldiscdrive.fill" : "externaldrive.fill")
              .font(.system(size: 16)).foregroundStyle(v.readOnly ? CS.textTertiary : CS.textBrand).frame(width: 24)
            VStack(alignment: .leading, spacing: 6) {
              HStack(spacing: 8) {
                Text(v.name).font(CS.inter(14, .semibold)).foregroundStyle(CS.textPrimary)
                if v.readOnly { Badge(text: "Somente leitura", tone: .neutral) }
                if !v.isInternal && !v.readOnly { Badge(text: "Externo", tone: .primary) }
                Spacer()
                Text(fmtBytes(v.avail)).font(CS.dot(16)).foregroundStyle(CS.textPrimary)
                Text("livres de \(fmtBytes(v.size))").font(CS.bodySM).foregroundStyle(CS.textSecondary)
              }
              MeterBar(value: v.fraction, color: v.readOnly ? CS.borderStrong : CS.level(v.fraction))
            }
            .padding(.vertical, 12)
            if v.ejectable {
              Button { m.perform({ Maintenance.eject(v) }) } label: { Label("Ejetar", systemImage: "eject.fill") }
                .buttonStyle(.ds(.secondary, .small))
            }
          }
        }
      }
    }
  }
}
