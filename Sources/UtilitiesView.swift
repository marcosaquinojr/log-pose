// Utilitários: ferramentas pequenas, uma por cartão (por enquanto, o modo cafeína).
import SwiftUI
import AppKit
import IOKit.pwr_mgt

// ---------- Modo cafeína: impede o Mac e a tela de dormirem por inatividade ----------

final class Caffeine: ObservableObject {
  static let shared = Caffeine()
  @Published private(set) var until: Date?        // .distantFuture = até desligar
  @Published var duration: TimeInterval = 0       // 0 = até desligar
  private var assertion: IOPMAssertionID = 0
  private var timer: Timer?

  var on: Bool { until != nil }

  // Mesmo mecanismo do `caffeinate -d`: uma "assertion" do macOS, que some sozinha se o Log Pose fechar.
  func set(_ on: Bool) {
    timer?.invalidate(); timer = nil
    if assertion != 0 { IOPMAssertionRelease(assertion); assertion = 0 }
    until = nil
    guard on, IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                                          IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                          "Log Pose: modo cafeína" as CFString, &assertion) == kIOReturnSuccess
    else { return }
    until = duration > 0 ? Date().addingTimeInterval(duration) : .distantFuture
    if duration > 0 { timer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in self?.set(false) } }
  }

  var status: String {
    guard let until else { return "Desligado" }
    return until == .distantFuture ? "Ligado" : "Ligado até \(until.formatted(date: .omitted, time: .shortened))"
  }
}

struct UtilitiesView: View {
  @ObservedObject private var caf = Caffeine.shared

  var body: some View {
    Page {
      PageHeader(breadcrumbs: ["Log Pose", "Otimizar", "Utilitários"], title: "Utilitários") { EmptyView() }
      CaffeineCard(caf: caf)
    }
  }
}

struct ValueSlider: View {
  @Binding var value: Double
  let range: ClosedRange<Double>
  let step: Double
  let label: String

  var body: some View {
    HStack(spacing: 10) {
      Slider(value: $value, in: range, step: step).tint(CS.accent).frame(width: 200)
      Text(label).font(CS.mono(12)).foregroundStyle(CS.textBody).frame(width: 58, alignment: .trailing)
    }
  }
}

private struct CaffeineCard: View {
  @ObservedObject var caf: Caffeine
  @AppStorage("utilitarios.cafeina.aberto") private var expanded = false

  var body: some View {
    Card(padding: 0) {
      VStack(alignment: .leading, spacing: 0) {
        UtilityHeader(title: "Modo cafeína", subtitle: "Mantém o Mac e a tela acordados, sem descanso de tela. Fechar a tampa ainda faz dormir.", expanded: $expanded) {
          Image(systemName: caf.on ? "cup.and.saucer.fill" : "cup.and.saucer").font(.system(size: 15, weight: .medium))
        } trailing: {
          Badge(text: caf.status, tone: caf.on ? .success : .neutral, dot: true)
          Toggle("Modo cafeína", isOn: Binding(get: { caf.on }, set: { caf.set($0) }))
            .toggleStyle(.switch).labelsHidden().tint(CS.accent)
        }
        if expanded {
        Rectangle().fill(CS.border).frame(height: 1)
        MaintRow(icon: "timer", title: "Por quanto tempo", text: "Depois desse tempo o Mac volta a dormir normalmente. Fechar o Log Pose também desliga.") {
          SegmentedControl(selection: $caf.duration, items: [(0.0, "Até desligar"), (3600.0, "1 h"), (7200.0, "2 h"), (14400.0, "4 h")])
            .onChange(of: caf.duration) { _, _ in if caf.on { caf.set(true) } }
        }
        }
      }
    }
  }
}

/// Cabeçalho comum dos cartões de Utilitários: ícone, nome, controles principais e a seta que abre os ajustes.
struct UtilityHeader<Icon: View, Trailing: View>: View {
  let title: String
  let subtitle: String
  @Binding var expanded: Bool
  @ViewBuilder var icon: Icon
  @ViewBuilder var trailing: Trailing

  var body: some View {
    HStack(spacing: 14) {
      icon.foregroundStyle(CS.textBrand)
        .frame(width: 36, height: 36).background(CS.accentSoft, in: RoundedRectangle(cornerRadius: CS.radiusSmall))
        .overlay(RoundedRectangle(cornerRadius: CS.radiusSmall).strokeBorder(CS.accent.opacity(0.25)))
      CardHeader(title: title, subtitle: subtitle) {
        HStack(spacing: 8) {
          trailing
          IconButton(symbol: expanded ? "chevron.up" : "chevron.down", help: expanded ? "Fechar ajustes" : "Mostrar ajustes") {
            withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() }
          }
        }
      }
    }
    .padding(CS.chartPad)
  }
}
