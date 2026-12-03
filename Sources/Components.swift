// Componentes de interface recriados em SwiftUI (botões, cartões, tabelas, estados).
// Cada um segue a anatomia e as variantes documentadas no MCP (Button, Badge, SegmentedControl,
// Checkbox, PageHeader, StatCards, BarListCard, EmptyState, Notification, Table).
import SwiftUI

// ---------- moldura de página ----------

private struct SnapshotKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
  // Ligado no modo --snapshot: o ImageRenderer não desenha ScrollView.
  var snapshot: Bool {
    get { self[SnapshotKey.self] }
    set { self[SnapshotKey.self] = newValue }
  }
}

struct Page<Content: View>: View {
  @Environment(\.snapshot) private var snapshot
  @ViewBuilder var content: Content

  var body: some View {
    let stack = VStack(alignment: .leading, spacing: CS.gap) { content }
      .padding(CS.gutter)
      .frame(maxWidth: 1600, alignment: .leading)   // dashboard executivo
      .frame(maxWidth: .infinity)
    if snapshot {
      stack.frame(maxHeight: .infinity, alignment: .top).background(CS.bgPage)
    } else {
      ScrollView { stack }.background(CS.bgPage)
    }
  }
}

// Material translúcido do macOS por trás da janela (o "vidro" da janela e do painel da barra).
struct WindowGlass: NSViewRepresentable {
  var material: NSVisualEffectView.Material = .underWindowBackground
  var blending: NSVisualEffectView.BlendingMode = .behindWindow
  func makeNSView(context: Context) -> NSVisualEffectView {
    let v = NSVisualEffectView()
    v.material = material
    v.blendingMode = blending
    v.state = .followsWindowActiveState
    return v
  }
  func updateNSView(_ v: NSVisualEffectView, context: Context) { v.material = material }
}

extension View {
  // Elemento flutuante (aviso, painel): Liquid Glass no macOS 26, material nas versões anteriores.
  @ViewBuilder func floatingGlass<S: Shape>(_ shape: S) -> some View {
    if !CS.glass {
      background(CS.bgSurfaceSolid, in: shape)
    } else if #available(macOS 26, *) {
      glassEffect(.regular, in: shape)
    } else {
      background(.regularMaterial, in: shape)
    }
  }
}


// ---------- tipografia utilitária ----------

struct Overline: View {
  let text: String
  var color: Color = CS.textTertiary
  var body: some View {
    Text(text.uppercased()).font(CS.overline).tracking(1.6).foregroundStyle(color)
  }
}

// ---------- Card ----------

struct Card<Content: View>: View {
  var padding: CGFloat = CS.cardPad
  @ViewBuilder var content: Content

  var body: some View {
    content
      .padding(padding)
      .frame(maxWidth: .infinity, alignment: .leading)
      .modifier(CardBackground())
      .overlay(CS.cardShape.strokeBorder(CS.border))
            .cardShadow()
  }
}

// Cabeçalho de cartão: título (headline), apoio opcional e ação à direita.
struct CardHeader<Trailing: View>: View {
  let title: String
  var subtitle: String? = nil
  @ViewBuilder var trailing: Trailing

  var body: some View {
    HStack(alignment: .center, spacing: 12) {
      VStack(alignment: .leading, spacing: 2) {
        Text(title.uppercased()).font(CS.mono(12, .semibold)).tracking(1.4).foregroundStyle(CS.textPrimary)
        if let subtitle { Text(subtitle).font(CS.bodySM).foregroundStyle(CS.textSecondary) }
      }
      Spacer(minLength: 8)
      trailing
    }
  }
}

extension CardHeader where Trailing == EmptyView {
  init(title: String, subtitle: String? = nil) { self.init(title: title, subtitle: subtitle) { EmptyView() } }
}

// ---------- PageHeader: trilha, título, descrição, meta e ações ----------

struct PageMeta: Identifiable {
  var id: String { label }
  var icon: String? = nil
  let label: String
  let value: String
}

struct PageHeader<Actions: View>: View {
  var breadcrumbs: [String] = []
  let title: String
  var description: String? = nil
  var meta: [PageMeta] = []
  @ViewBuilder var actions: Actions

  var body: some View { heading.padding(.bottom, 8) }

  private var heading: some View {
    VStack(alignment: .leading, spacing: 12) {
      if !breadcrumbs.isEmpty {
        // "CANAL 02 · MONITORAR · PROCESSOS": a trilha vira o rótulo técnico do topo.
        let n = Section.allCases.firstIndex(of: Monitor.shared.section) ?? 0
        Overline(text: (["Canal " + String(format: "%02d", n)] + breadcrumbs.dropFirst()).joined(separator: "  ·  "))
      }
      HStack(alignment: .top, spacing: 16) {
        VStack(alignment: .leading, spacing: 6) {
          Text(title).font(CS.headingXL).foregroundStyle(CS.textPrimary).lineLimit(1).minimumScaleFactor(0.7)
          if let description { Text(description).font(CS.body).foregroundStyle(CS.textSecondary) }
        }
        Spacer(minLength: 16)
        HStack(spacing: 8) { actions }
      }
      if !meta.isEmpty {
        HStack(spacing: 20) {
          ForEach(meta) { m in
            HStack(spacing: 6) {
              if let icon = m.icon { Image(systemName: icon).font(.system(size: 11)).foregroundStyle(CS.textTertiary) }
              Text(m.label.uppercased()).font(CS.mono(10.5, .medium)).tracking(1.2).foregroundStyle(CS.textTertiary)
              Text(m.value).font(CS.mono(12, .medium)).foregroundStyle(CS.textBody)
            }
          }
        }
      }
    }
  }
}

extension PageHeader where Actions == EmptyView {
  init(breadcrumbs: [String] = [], title: String, description: String? = nil, meta: [PageMeta] = []) {
    self.init(breadcrumbs: breadcrumbs, title: title, description: description, meta: meta) { EmptyView() }
  }
}

// ---------- Button: primary, secondary, ghost, danger × medium, small, xs ----------

struct DSButton: ButtonStyle {
  enum Variant { case primary, secondary, ghost, danger }
  enum Size { case medium, small, xs }
  var variant: Variant = .primary
  var size: Size = .medium

  func makeBody(configuration: Configuration) -> some View {
    DSButtonBody(configuration: configuration, variant: variant, size: size)
  }
}

private struct DSButtonBody: View {
  let configuration: ButtonStyle.Configuration
  let variant: DSButton.Variant
  let size: DSButton.Size
  @Environment(\.isEnabled) private var isEnabled
  @State private var hover = false

  var height: CGFloat { size == .medium ? 36 : size == .small ? 32 : 24 }
  var radius: CGFloat { size == .medium ? CS.radiusControl : size == .small ? CS.radiusSmall : CS.radiusXS }
  var font: Font {
    CS.mono(size == .xs ? 10.5 : size == .small ? 11 : 12, .semibold)
  }

  var body: some View {
    let pressed = configuration.isPressed
    configuration.label
      .font(font)
      .textCase(.uppercase)
      .tracking(1.1)
      .labelStyle(DSLabelStyle())
      .padding(.horizontal, size == .medium ? 14 : size == .small ? 12 : 8)
      .frame(height: height)
      .foregroundStyle(foreground)
      .background(background(pressed: pressed), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
        .strokeBorder(borderColor))
      .modifier(ShadowIf(on: variant == .secondary || variant == .primary))
      .scaleEffect(pressed ? 0.98 : 1)
      .opacity(isEnabled ? 1 : 0.45)
      .contentShape(RoundedRectangle(cornerRadius: radius))
      .onHover { hover = $0 }
      .animation(CS.hover, value: hover)
      .animation(.easeOut(duration: 0.22), value: pressed)
  }

  // Tema padrão: secundário com borda fina e perigo com borda vermelha (sem preenchimento).
  var borderColor: Color {
    switch variant {
    case .secondary: return (hover && isEnabled ? CS.borderStrong : CS.border)
    case .danger: return CS.danger.opacity(0.6)
    default: return .clear
    }
  }

  var foreground: Color {
    switch variant {
    case .primary: return CS.textOnAccent
    case .danger: return CS.dangerText
    case .secondary: return CS.textPrimary
    case .ghost: return CS.textBrand
    }
  }

  func background(pressed: Bool) -> Color {
    let active = isEnabled && hover
    switch variant {
    case .primary: return pressed ? CS.accentPressed : active ? CS.accentHover : CS.accent
    case .danger:
      return pressed || active ? CS.dangerSoft : .clear
    case .secondary:
      return pressed || active ? CS.tone(0xD6D6DB, 0x2A2A2E) : CS.tone(0xE6E6EA, 0x1F1F22)
    case .ghost: return pressed || active ? CS.accentSoft : .clear
    }
  }
}

private struct DSLabelStyle: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack(spacing: 6) { configuration.icon.font(.system(size: 12, weight: .semibold)); configuration.title }
  }
}

private struct ShadowIf: ViewModifier {
  let on: Bool
  func body(content: Content) -> some View {
    if on { content.controlShadow() } else { content }
  }
}

extension ButtonStyle where Self == DSButton {
  static func ds(_ variant: DSButton.Variant = .primary, _ size: DSButton.Size = .medium) -> DSButton {
    DSButton(variant: variant, size: size)
  }
}

// IconButton: quadrado, só ícone, com dica obrigatória.
struct IconButton: View {
  let symbol: String
  let help: String
  let action: () -> Void
  @State private var hover = false

  var body: some View {
    Button(action: action) {
      Image(systemName: symbol).font(.system(size: 12, weight: .medium))
        .frame(width: 28, height: 28)
        .foregroundStyle(hover ? CS.textPrimary : CS.textTertiary)
        .background(hover ? CS.bgHover : .clear, in: RoundedRectangle(cornerRadius: CS.radiusSmall))
    }
    .buttonStyle(.plain)
    .onHover { hover = $0 }
    .animation(CS.hover, value: hover)
    .help(help)
    .accessibilityLabel(help)
  }
}

// ---------- Badge e status ----------

enum Tone { case primary, neutral, success, warning, danger }

struct Badge: View {
  let text: String
  var tone: Tone = .primary
  var dot = false

  var colors: (Color, Color) {
    switch tone {
    case .primary: return (CS.accentSoft, CS.textBrand)
    case .neutral: return (CS.bgHover, CS.textSecondary)
    case .success: return (CS.successSoft, CS.successText)
    case .warning: return (CS.warningSoft, CS.warningText)
    case .danger: return (CS.dangerSoft, CS.dangerText)
    }
  }

  var body: some View {
      // Tag técnica: caixa alta monoespaçada com borda fina, sem preenchimento.
      HStack(spacing: 5) {
        if dot { Rectangle().fill(colors.1).frame(width: 5, height: 5) }
        Text(text.uppercased()).font(CS.mono(9.5, .semibold)).tracking(1.1)
      }
      .padding(.horizontal, 6).frame(height: 18)
      .foregroundStyle(tone == .neutral ? CS.textSecondary : colors.1)
      .overlay(RoundedRectangle(cornerRadius: CS.radiusXS).strokeBorder(tone == .neutral ? CS.borderStrong : colors.1.opacity(0.55)))
  }
}

// ---------- SegmentedControl (variante solid) ----------

struct SegmentedControl<Value: Hashable>: View {
  @Binding var selection: Value
  let items: [(Value, String)]
  @Namespace private var ns

  var body: some View {
    HStack(spacing: 2) {
      ForEach(items, id: \.0) { value, label in
        let on = value == selection
        Text(label.uppercased())
          .font(CS.mono(11, .semibold))
          .tracking(1)
          .foregroundStyle(on ? (CS.textBrand) : CS.textSecondary)
          .padding(.horizontal, 12).frame(height: 28)
          .background {
            if on {
              RoundedRectangle(cornerRadius: CS.radiusSmall, style: .continuous).fill(CS.tone(0xFFFFFF, 0x232327))
                .controlShadow().matchedGeometryEffect(id: "sel", in: ns)
            }
          }
          .contentShape(Rectangle())
          .onTapGesture { withAnimation(.easeInOut(duration: 0.3)) { selection = value } }
      }
    }
    .padding(2)
    .background(CS.bgHover, in: RoundedRectangle(cornerRadius: CS.radiusControl, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: CS.radiusControl, style: .continuous).strokeBorder(CS.border))
  }
}

// ---------- Checkbox ----------

struct DSCheckbox: ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    Button { configuration.isOn.toggle() } label: {
      HStack(alignment: .center, spacing: 12) {
        ZStack {
          RoundedRectangle(cornerRadius: CS.radiusXS, style: .continuous)
            .fill(configuration.isOn ? CS.accent : Color(hex: 0xD9D9DC))
          RoundedRectangle(cornerRadius: CS.radiusXS, style: .continuous)
            .strokeBorder(configuration.isOn ? CS.accent : .clear, lineWidth: 1)
          if configuration.isOn {
            Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)).foregroundStyle(CS.textOnAccent)
          } else {
            Rectangle().fill(Color(hex: 0x2A2A2E)).frame(width: 8, height: 2)
          }
        }
        .frame(width: 18, height: 18)
        configuration.label
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .animation(.easeOut(duration: 0.1), value: configuration.isOn)
  }
}

// ---------- medidores ----------

struct RingGauge: View {
  let value: Double
  var color: Color = CS.accent
  var lineWidth: CGFloat = 8

  var body: some View {
    ZStack {
      Circle().stroke(CS.track, lineWidth: lineWidth)
      Circle()
        .trim(from: 0, to: max(0.005, min(value, 1)))
        .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
        .rotationEffect(.degrees(-90))
    }
  }
}

// Barra de progresso. Sem animação: muda a cada amostra e animar custaria layout por quadro.
struct MeterBar: View {
  let value: Double
  var color: Color = CS.accent
  var height: CGFloat = 6

  var body: some View {
    SegmentedBar(value: value, color: color).frame(height: max(height, 8))
  }
}

// Barra segmentada: muitos retângulos finos lado a lado, os primeiros preenchidos na proporção do valor.
struct SegmentedBar: View {
  let value: Double
  var color: Color = CS.accent
  var segment: CGFloat = 4
  var gap: CGFloat = 2.5
  /// Trabalhando: um brilho corre pela barra e a opacidade pulsa de leve. O valor e o formato não mudam.
  var working = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    Group {
      if working && !reduceMotion {
        TimelineView(.animation) { tl in
          let t = tl.date.timeIntervalSinceReferenceDate
          let sweep = (t / 1.6).truncatingRemainder(dividingBy: 1)          // brilho atravessa a barra a cada 1,6 s
          bar(value)
            .opacity(0.82 + 0.18 * (0.5 + 0.5 * cos(t * 2 * .pi / 1.2)))  // pulsação leve
            .overlay {
              GeometryReader { geo in
                let band = max(40, geo.size.width * 0.18)
                LinearGradient(colors: [.white.opacity(0), .white.opacity(0.45), .white.opacity(0)], startPoint: .leading, endPoint: .trailing)
                  .frame(width: band)
                  .offset(x: -band + (geo.size.width + band) * sweep)
              }
              .mask(bar(1))   // o brilho só aparece sobre os segmentos, sem mudar o formato
              .allowsHitTesting(false)
            }
        }
      } else {
        bar(value)
      }
    }
    .accessibilityElement()
    .accessibilityValue(pct(value))
  }

  private func bar(_ value: Double) -> some View {
    Canvas { g, size in
      let n = max(1, Int((size.width + gap) / (segment + gap)))
      let v = min(max(value.isFinite ? value : 0, 0), 1)
      // Valor acima de zero sempre acende ao menos um segmento.
      let lit = v > 0 ? max(1, Int((Double(n) * v).rounded())) : 0
      for i in 0..<n {
        let r = CGRect(x: CGFloat(i) * (segment + gap), y: 0, width: segment, height: size.height)
        g.fill(Path(r), with: .color(i < lit ? color : CS.track))
      }
    }
  }
}

// Barra segmentada empilhada: cada categoria acende seus segmentos na própria cor, o resto fica apagado.
struct StackedSegmentedBar: View {
  let parts: [(Double, Color)]
  var segment: CGFloat = 4
  var gap: CGFloat = 2.5

  var body: some View {
    Canvas { g, size in
      let n = max(1, Int((size.width + gap) / (segment + gap)))
      var colors: [Color] = []
      var acc = 0.0
      for (v, c) in parts {
        acc += max(0, v.isFinite ? v : 0)
        while colors.count < min(n, Int((Double(n) * acc).rounded())) { colors.append(c) }
      }
      for i in 0..<n {
        let r = CGRect(x: CGFloat(i) * (segment + gap), y: 0, width: segment, height: size.height)
        g.fill(Path(r), with: .color(i < colors.count ? colors[i] : CS.track))
      }
    }
  }
}

// Número principal enorme em pontos, laranja, com a unidade ("GB") menor ao lado.
struct BigNumber: View {
  let text: String
  var dim = false          // sem dado ainda: o mesmo número, apagado
  var body: some View {
    let parts = text.split(separator: " ", maxSplits: 1).map(String.init)
    HStack(alignment: .firstTextBaseline, spacing: 14) {
      Text(parts.first ?? text).font(CS.dot(80, .black)).foregroundStyle(dim ? CS.track : CS.textBrand)
      if parts.count > 1 { Text(parts[1]).font(CS.mono(30, .medium)).foregroundStyle(dim ? CS.track : CS.textBody) }
    }
    .lineLimit(1).minimumScaleFactor(0.5)
  }
}

// Valor de linha: número em pontos branco e a unidade menor e cinza ao lado ("5,89 GB").
struct DotValue: View {
  let text: String
  var size: CGFloat = 22
  var color: Color = CS.textPrimary
  var body: some View {
    let parts = text.split(separator: " ", maxSplits: 1).map(String.init)
    HStack(alignment: .firstTextBaseline, spacing: 4) {
      Text(parts.first ?? text).font(CS.dot(size)).foregroundStyle(color)
      if parts.count > 1 { Text(parts[1]).font(CS.mono(size * 0.5, .semibold)).foregroundStyle(CS.textSecondary) }
    }
    .lineLimit(1)
  }
}

// Botão de ação principal: grande, na cor principal, com o texto em matriz de pontos escura.
struct BigActionButton: View {
  let title: String
  var value: String? = nil
  var symbol: String? = nil
  var height: CGFloat = 60
  let action: () -> Void
  @Environment(\.isEnabled) private var isEnabled
  @State private var hover = false

  var body: some View {
    let big = height >= 80
    Button(action: action) {
      HStack(alignment: .firstTextBaseline, spacing: big ? 22 : 12) {
        if let symbol, !big { Image(systemName: symbol).font(.system(size: 15, weight: .bold)) }
        Text(title.uppercased()).font(CS.dot(big ? 40 : 26, .black)).tracking(1.5)
        if let value { Text(value.uppercased()).font(CS.dot(big ? 24 : 20, .black)).opacity(0.7) }
      }
      .foregroundStyle(CS.textOnAccent)
      .frame(maxWidth: .infinity).frame(height: height)
      .background(hover && isEnabled ? CS.accentHover : CS.accent, in: RoundedRectangle(cornerRadius: CS.radiusCard))
      .opacity(isEnabled ? 1 : 0.35)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .onHover { hover = $0 }
    .animation(CS.hover, value: hover)
  }
}

// ---------- StatCard (blocos-statcards, variante footer) ----------

enum StatTone {
  case blue, sky, emerald, orange, purple, pink
  var color: Color {
    switch self {
    case .blue: return CS.chart1
    case .sky: return CS.chart2
    case .emerald: return CS.chart3
    case .orange: return CS.chart4
    case .purple: return CS.chart5
    case .pink: return Color.adaptive(0xDB2777, 0xF472B6)
    }
  }
}

struct StatCard: View {
  let icon: String
  var tone: StatTone = .blue
  let label: String
  let value: String
  var gauge: Double? = nil
  var gaugeColor: Color? = nil
  let footer: String
  var footerTone: Tone? = nil

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 6) {
        Image(systemName: icon).font(.system(size: 10, weight: .semibold)).foregroundStyle(CS.textTertiary)
        Overline(text: label)
        Spacer(minLength: 4)
        if let gauge { Text(pct(gauge)).font(CS.mono(11, .semibold)).foregroundStyle(CS.textSecondary).monospacedDigit() }
      }
      Text(value).font(CS.dot(36)).foregroundStyle(CS.textPrimary).lineLimit(1).minimumScaleFactor(0.5)
      if let gauge { SegmentedBar(value: gauge, color: gaugeColor ?? CS.level(gauge)).frame(height: 14) }
      HStack(spacing: 8) {
        if let footerTone { Rectangle().fill(Badge(text: "", tone: footerTone).colors.1).frame(width: 5, height: 5) }
        Text(footer).font(CS.caption).foregroundStyle(CS.textSecondary).lineLimit(1).minimumScaleFactor(0.85)
      }
    }
    .padding(CS.chartPad)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(CS.bgSurface, in: CS.cardShape)
    .overlay(CS.cardShape.strokeBorder(CS.border))
  }

}

// ---------- BarList (charts-barlistcard): barra atrás do rótulo, valor à direita ----------

struct BarListItem: Identifiable {
  let id: String
  let name: String
  let value: Double
  let display: String
  var icon: NSImage? = nil
}

struct BarList: View {
  let items: [BarListItem]
  var color: Color = CS.accent
  var action: ((BarListItem) -> Void)? = nil

  var body: some View {
    let top = items.map(\.value).max() ?? 1
    VStack(spacing: 6) {
      ForEach(items) { it in
        BarListRow(item: it, fraction: top > 0 ? it.value / top : 0, color: color, action: action)
      }
    }
  }
}

private struct BarListRow: View {
  let item: BarListItem
  let fraction: Double
  let color: Color
  let action: ((BarListItem) -> Void)?
  @State private var hover = false

  var body: some View {
    HStack(spacing: 12) {
      if let icon = item.icon { Image(nsImage: icon).resizable().frame(width: 16, height: 16) }
      Text(item.name).font(CS.bodySM.weight(.medium)).foregroundStyle(hover ? CS.textPrimary : CS.textBody).lineLimit(1)
        .frame(width: 150, alignment: .leading)
      SegmentedBar(value: fraction, color: color).frame(height: 16)
      DotValue(text: item.display, size: 19).frame(minWidth: 96, alignment: .trailing)
      if action != nil {
        Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(hover ? CS.textBrand : CS.textTertiary)
      }
    }
    .frame(height: 34)
    .contentShape(Rectangle())
    .onHover { hover = $0 }
    .animation(CS.hover, value: hover)
    .onTapGesture { action?(item) }
    .help(action == nil ? "" : "Mostrar no Finder")
  }

}

// ---------- EmptyState (blocos-estados) ----------

struct EmptyState<Actions: View>: View {
  var icon: String = "tray"
  let title: String
  var description: String? = nil
  @ViewBuilder var actions: Actions

  var body: some View {
    VStack(spacing: 12) {
      Image(systemName: icon).font(.system(size: 18, weight: .medium)).foregroundStyle(CS.textTertiary)
        .frame(width: 44, height: 44)
        .background(CS.bgHover, in: RoundedRectangle(cornerRadius: CS.radiusSmall))
      VStack(spacing: 4) {
        Text(title).font(CS.inter(14, .semibold)).foregroundStyle(CS.textPrimary)
        if let description {
          Text(description).font(CS.bodySM).foregroundStyle(CS.textSecondary).multilineTextAlignment(.center)
        }
      }
      HStack(spacing: 8) { actions }
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, 28)
  }
}

extension EmptyState where Actions == EmptyView {
  init(icon: String = "tray", title: String, description: String? = nil) {
    self.init(icon: icon, title: title, description: description) { EmptyView() }
  }
}

// ---------- Notification (base-notification): neutral, information, success, error ----------

struct NotificationCard: View {
  enum Status { case neutral, information, success, error }
  let status: Status
  let title: String
  var description: String? = nil
  var timestamp: String? = "agora"
  var onClose: (() -> Void)? = nil

  var icon: (String, Color, Color) {
    switch status {
    case .neutral: return ("bell", CS.textSecondary, CS.bgHover)
    case .information: return ("info.circle.fill", CS.textBrand, CS.accentSoft)
    case .success: return ("checkmark.circle.fill", CS.successText, CS.successSoft)
    case .error: return ("exclamationmark.triangle.fill", CS.dangerText, CS.dangerSoft)
    }
  }

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      Image(systemName: icon.0).font(.system(size: 14, weight: .semibold)).foregroundStyle(icon.1)
        .frame(width: 32, height: 32).background(icon.2, in: Circle())
      VStack(alignment: .leading, spacing: 2) {
        HStack {
          Text(title).font(CS.inter(14, .semibold)).foregroundStyle(CS.textPrimary)
          Spacer(minLength: 8)
          if let timestamp { Text(timestamp).font(CS.caption).foregroundStyle(CS.textTertiary) }
        }
        if let description { Text(description).font(CS.bodySM).foregroundStyle(CS.textSecondary).lineLimit(3) }
      }
      if let onClose { IconButton(symbol: "xmark", help: "Fechar", action: onClose) }
    }
    .padding(14)
    .frame(width: 380, alignment: .leading)
    .floatingGlass(RoundedRectangle(cornerRadius: CS.radiusCard, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: CS.radiusCard, style: .continuous).strokeBorder(CS.border))
    .floatingShadow()
  }
}

// ---------- Table compacta (base-table, size sm) ----------

struct TableHeaderRow<Content: View>: View {
  @ViewBuilder var content: Content
  var body: some View {
    HStack(spacing: 12) { content }
      .font(CS.mono(10.5, .semibold)).tracking(1.3)
      .textCase(.uppercase)
      .foregroundStyle(CS.textTertiary)
      .padding(.horizontal, 16).frame(height: 36)
      .background(CS.bgSubtle)
      .overlay(alignment: .bottom) { Rectangle().fill(CS.border).frame(height: 1) }
  }
}

struct TableRowView<Content: View>: View {
  @ViewBuilder var content: (Bool) -> Content
  @State private var hover = false

  var body: some View {
    HStack(spacing: 12) { content(hover) }
      .padding(.horizontal, 16).frame(minHeight: 40)
      .background(hover ? CS.bgHover : .clear)
      .overlay(alignment: .bottom) { Rectangle().fill(CS.border).frame(height: 1) }
      .onHover { hover = $0 }
      .animation(CS.hover, value: hover)
  }
}

// ---------- Stat em linha (rótulo e valor) ----------

struct InlineStat: View {
  let label: String
  let value: String
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Overline(text: label)
      Text(value).font(CS.dot(20)).foregroundStyle(CS.textPrimary).monospacedDigit()
    }
  }
}

struct StatusDot: View {
  let color: Color
  var body: some View { Rectangle().fill(color).frame(width: 6, height: 6) }
}

// Ajustes do Liquid Glass (Inicialização › Tema). Valores de 0 a 1.
enum LiquidPrefs {
  static let veil = "liquid.veu", blur = "liquid.desfoque", clearGlass = "liquid.vidroClaro"
  static let tint = "liquid.tom", rim = "liquid.brilho"
  static let defaults: [String: Any] = [veil: 0.45, blur: 0.8, clearGlass: false, tint: 0.0, rim: 0.5]
  static func reset() { defaults.forEach { UserDefaults.standard.set($0.value, forKey: $0.key) } }
}

// Fundo do cartão: vidro de verdade (glassEffect do macOS 26) no Liquid Glass, cor do tema nos outros.
private struct CardBackground: ViewModifier {
  @AppStorage(LiquidPrefs.clearGlass) private var clearGlass = false
  @AppStorage(LiquidPrefs.tint) private var tint = 0.0
  @AppStorage(LiquidPrefs.rim) private var rim = 0.5

  func body(content: Content) -> some View {
    if CS.liquid, #available(macOS 26, *) {
      let shape = RoundedRectangle(cornerRadius: CS.radiusCard, style: .continuous)
      content
        .glassEffect((clearGlass ? Glass.clear : Glass.regular).tint(tint > 0 ? CS.accent.opacity(tint) : nil), in: shape)
        // Brilho de borda: luz vinda de cima, como a quina do vidro.
        .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.9 * rim), .white.opacity(0.15 * rim), .clear],
                                                   startPoint: .top, endPoint: .bottom), lineWidth: 1).allowsHitTesting(false))
    } else {
      content.background(CS.bgSurface, in: CS.cardShape)
    }
  }
}

// Fundo da janela no Liquid Glass: a área de trabalho por trás, com desfoque e véu ajustáveis.
struct LiquidBackdrop: View {
  @AppStorage(LiquidPrefs.veil) private var veil = 0.45
  @AppStorage(LiquidPrefs.blur) private var blur = 0.8
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    ZStack {
      ClearWindow()
      WindowGlass(material: .hudWindow).opacity(blur)
      (scheme == .dark ? Color.black : Color.white).opacity(veil)
    }
  }
}

// Tira o fundo da janela para a área de trabalho aparecer; ao sair do tema a janela volta a ser opaca.
struct ClearWindow: NSViewRepresentable {
  func makeNSView(context: Context) -> NSView { Probe() }
  func updateNSView(_ v: NSView, context: Context) {}

  private final class Probe: NSView {
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      guard let w = window else { return }
      w.isOpaque = false
      w.backgroundColor = .clear
    }
    override func viewWillMove(toWindow newWindow: NSWindow?) {
      if newWindow == nil, let w = window { w.isOpaque = true; w.backgroundColor = .windowBackgroundColor }
      super.viewWillMove(toWindow: newWindow)
    }
  }
}
