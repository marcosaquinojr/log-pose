// Bateria: histórico curto guardado no Mac (um ponto a cada 10 min, 7 dias) e o cartão da Visão geral
// com ciclos, condição, capacidade e o gráfico de carga.
import SwiftUI
import Charts

struct BatterySample: Codable, Hashable {
  let at: Date
  let percent: Int
  let health: Double?
  let onAC: Bool
}

final class BatteryHistory: ObservableObject {
  static let shared = BatteryHistory()
  static let every: TimeInterval = 600          // 10 min entre pontos
  static let keep: TimeInterval = 7 * 86_400     // 7 dias (~1.000 pontos, poucos KB)
  static let file: URL = Storage.cacheFile.deletingLastPathComponent().appendingPathComponent("bateria.json")

  @Published private(set) var samples: [BatterySample]

  init(samples: [BatterySample]? = nil) {
    self.samples = samples ?? Self.load()
  }

  static func load() -> [BatterySample] {
    guard let d = try? Data(contentsOf: file) else { return [] }
    let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
    return (try? dec.decode([BatterySample].self, from: d)) ?? []
  }

  /// Chamado a cada leitura do Monitor; só guarda se passou o intervalo. Devolve true quando gravou.
  @discardableResult
  func record(_ b: BatteryInfo, now: Date = Date(), persist: Bool = true) -> Bool {
    if let last = samples.last, now.timeIntervalSince(last.at) < Self.every { return false }
    samples = (samples + [BatterySample(at: now, percent: b.percent, health: b.health, onAC: b.onAC)])
      .filter { now.timeIntervalSince($0.at) <= Self.keep }
    if persist {
      let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
      let snapshot = samples
      DispatchQueue.global(qos: .utility).async { try? enc.encode(snapshot).write(to: Self.file, options: .atomic) }
    }
    return true
  }
}

struct BatteryCard: View {
  let b: BatteryInfo
  @ObservedObject private var history = BatteryHistory.shared
  @State private var range: TimeInterval = 86_400

  var shown: [BatterySample] { history.samples.filter { Date().timeIntervalSince($0.at) <= range } }

  var body: some View {
    Card(padding: CS.chartPad) {
      VStack(alignment: .leading, spacing: 20) {
        CardHeader(title: "Bateria", subtitle: "\(b.state) · \(b.percent)%") {
          if let c = b.condition { Badge(text: c, tone: c == "Normal" ? .success : .warning, dot: true) }
        }
        HStack(alignment: .top, spacing: 0) {
          stat("Ciclos", b.cycles.map(String.init) ?? "–")
          stat("Capacidade máxima", b.health.map(pct) ?? "–")
          stat("Atual / de fábrica", b.maxMAh.flatMap { m in b.designMAh.map { "\(m) / \($0) mAh" } } ?? "–", small: true)
        }
        if let h = b.health { SegmentedBar(value: h, color: h < 0.8 ? CS.warning : CS.accent).frame(height: 14) }

        VStack(alignment: .leading, spacing: 10) {
          HStack {
            Overline(text: "Histórico de carga")
            Spacer()
            SegmentedControl(selection: $range, items: [(86_400.0, "24 h"), (7 * 86_400.0, "7 dias")])
          }
          if shown.count < 2 {
            Text("O histórico começa agora: um ponto a cada 10 minutos, guardado neste Mac por 7 dias.")
              .font(CS.bodySM).foregroundStyle(CS.textSecondary).frame(maxWidth: .infinity, minHeight: 90, alignment: .leading)
          } else {
            Chart(shown, id: \.self) { s in
              AreaMark(x: .value("Hora", s.at), y: .value("Carga", s.percent))
                .foregroundStyle(CS.chart1.opacity(0.14))
              LineMark(x: .value("Hora", s.at), y: .value("Carga", s.percent))
                .foregroundStyle(CS.chart1).lineStyle(StrokeStyle(lineWidth: 2))
            }
            .chartYScale(domain: 0...100)
            .chartYAxis {
              AxisMarks(position: .leading, values: [0, 50, 100]) { v in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [3, 3])).foregroundStyle(CS.border)
                AxisValueLabel { Text("\(v.as(Int.self) ?? 0)%").font(CS.caption).foregroundStyle(CS.textTertiary) }
              }
            }
            .chartXAxis {
              AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisValueLabel(format: range > 86_400 ? .dateTime.day().month() : .dateTime.hour().minute())
                  .font(CS.caption).foregroundStyle(CS.textTertiary)
              }
            }
            .frame(height: 120)
          }
        }
      }
    }
  }

  private func stat(_ label: String, _ value: String, small: Bool = false) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Overline(text: label)
      Text(value).font(small ? CS.dot(18) : CS.dot(30)).foregroundStyle(CS.textPrimary).lineLimit(1).minimumScaleFactor(0.6)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
