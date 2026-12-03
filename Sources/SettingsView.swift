// Janela de Ajustes (⌘,): cor principal com prévia ao vivo e atualizações automáticas.
// Fica numa janela própria: a janela principal se redesenha inteira quando a cor muda, e o seletor não pode sumir no meio.
import SwiftUI
import AppKit

struct SettingsView: View {
  @AppStorage(Accent.key) private var accentHex = Int(Accent.defaultHex)
  @AppStorage(CS.liquidKey) private var liquid = false
  @AppStorage(CS.glassKey) private var glass = false
  @ObservedObject private var updater = Updater.shared

  private var color: Binding<Color> {
    Binding(get: { Color(hex: UInt32(accentHex)) }, set: { new in
      guard let c = NSColor(new).usingColorSpace(.sRGB) else { return }
      func ch(_ v: CGFloat) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
      accentHex = ch(c.redComponent) << 16 | ch(c.greenComponent) << 8 | ch(c.blueComponent)
    })
  }

  var body: some View {
    VStack(alignment: .leading, spacing: CS.gap) {
      Card(padding: 0) {
        VStack(alignment: .leading, spacing: 0) {
          CardHeader(title: "Cor principal", subtitle: "Destaques, números, barras, gráficos e ícones do app inteiro.").padding(CS.chartPad)
          Rectangle().fill(CS.border).frame(height: 1)
          MaintRow(icon: "paintpalette", title: "Cor", text: "Qualquer cor do espectro. O texto e os tons se ajustam para continuar legíveis.") {
            ColorPicker("Cor principal", selection: color, supportsOpacity: false).labelsHidden()
          }
          MaintRow(icon: "arrow.counterclockwise", title: "Restaurar padrão", text: "Volta para o laranja do Log Pose.") {
            Button("Restaurar padrão") { UserDefaults.standard.removeObject(forKey: Accent.key); accentHex = Int(Accent.defaultHex) }
              .buttonStyle(.ds(.secondary, .small)).disabled(UInt32(accentHex) == Accent.defaultHex)
          }
          AccentPreview().padding(CS.chartPad).id(accentHex)   // prévia ao vivo, redesenhada a cada cor
        }
      }
      Card(padding: 0) {
        VStack(alignment: .leading, spacing: 0) {
          CardHeader(title: "Atualizações", subtitle: "Versões novas chegam pelos Releases do GitHub, assinadas.").padding(CS.chartPad)
          Rectangle().fill(CS.border).frame(height: 1)
          MaintRow(icon: "arrow.down.circle", title: "Procurar automaticamente", text: "Confere uma vez por dia e avisa quando houver versão nova.") {
            Toggle("", isOn: Binding(get: { updater.automatic }, set: { updater.automatic = $0 }))
              .toggleStyle(.switch).labelsHidden().tint(CS.accent)
          }
          MaintRow(icon: "magnifyingglass", title: "Procurar agora", text: "Versão instalada: \(Novidades.currentVersion).") {
            Button("Procurar atualizações…") { updater.check() }.buttonStyle(.ds(.secondary, .small)).disabled(!updater.canCheck)
          }
        }
      }
    }
    .padding(CS.gutter)
    .frame(width: 560)
    .background { if liquid { LiquidBackdrop().ignoresSafeArea() } else { CS.bgPageSolid.ignoresSafeArea() } }
    .preferredColorScheme(liquid ? nil : .dark)
    .tint(CS.accent)
    .id("\(glass)-\(liquid)")
  }
}

/// Amostra dos lugares onde a cor aparece: número de LED, barra de sintonia, botão, selo e caixa marcada.
private struct AccentPreview: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Overline(text: "Prévia")
      HStack(alignment: .center, spacing: 20) {
        BigNumber(text: "12,4 GB")
        Spacer()
        VStack(alignment: .trailing, spacing: 10) {
          Badge(text: "Destaque", tone: .primary)
          Toggle("Selecionado", isOn: .constant(true)).toggleStyle(DSCheckbox())
        }
      }
      RadioDial(progress: 0.62, label: "62%")
      BigActionButton(title: "Analisar", symbol: "sparkles") {}
    }
  }
}
