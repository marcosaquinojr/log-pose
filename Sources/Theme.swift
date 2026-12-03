// Tokens do tema em SwiftUI: padrão escuro, com a cor principal escolhida (laranja por padrão).
// Use sempre o token pelo papel (texto secundário, superfície, ação), nunca o hex solto nas telas.
import SwiftUI
import AppKit

extension NSColor {
  convenience init(hex: UInt32, alpha: CGFloat = 1) {
    self.init(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
              blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
  }
}

extension Color {
  init(hex: UInt32) { self.init(nsColor: NSColor(hex: hex)) }

  // Token semântico: um valor no tema claro e outro no escuro.
  static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
    Color(nsColor: NSColor(name: nil) { appearance in
      appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(hex: dark) : NSColor(hex: light)
    })
  }
}

enum CS {
  // Tema padrão "painel técnico": fundo quase preto, cartões grafite e um único acento laranja.
  // No Liquid Glass as cores seguem o claro/escuro do macOS: `light` é o valor do tema claro.
  private static func pick(_ dflt: UInt32, light l: UInt32? = nil) -> Color {
    if liquid, let l { return .adaptive(l, dflt) }
    return Color(hex: dflt)
  }
  /// Cor fixa dos temas escuros que ganha um par claro só no Liquid Glass.
  static func tone(_ light: UInt32, _ dark: UInt32) -> Color { liquid ? .adaptive(light, dark) : Color(hex: dark) }
  private static func veil(_ light: Double, _ dark: Double) -> Color {
    Color(nsColor: NSColor(name: nil) { a in
      a.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(white: 1, alpha: dark) : NSColor(white: 0, alpha: light)
    })
  }

  // ---------- cor de ação (acento): vem da cor principal escolhida em Ajustes › Aparência ----------
  /// Par (claro, escuro) vira cor adaptativa no Liquid Glass; nos temas escuros vale o valor escuro.
  private static func accentTone(_ f: (UInt32) -> Accent.Pair) -> Color {
    let p = f(Accent.hex)
    return liquid ? .adaptive(p.light, p.dark) : Color(hex: p.dark)
  }
  private static func fillMix(_ other: UInt32, _ t: Double) -> Color {
    accentTone { c in let f = Accent.fill(c); return (Accent.mix(f.light, other, t), Accent.mix(f.dark, other, t)) }
  }
  static var accent: Color { accentTone(Accent.fill) }          // botão, barra, checkbox, item ativo
  static var accentHover: Color { fillMix(Accent.paper, 0.15) }
  static var accentPressed: Color { fillMix(Accent.ink, 0.12) }
  static var accentSoft: Color { accentTone(Accent.soft) }
  static var accentSelected: Color { accentTone(Accent.selected) }
  static var textBrand: Color { accentTone(Accent.text) }
  // Texto sobre o acento: escuro em cor clara, branco em cor escura.
  static var textOnAccent: Color { accentTone { c in let f = Accent.fill(c); return (Accent.onAccent(f.light), Accent.onAccent(f.dark)) } }

  // ---------- texto ----------
  static var textPrimary: Color { pick(0xF2F2F3, light: 0x111113) }
  static var textBody: Color { pick(0xCFCFD3, light: 0x2C2C30) }
  static var textSecondary: Color { pick(0x8E8E94, light: 0x5C5C63) }
  static var textTertiary: Color { pick(0x67676D, light: 0x86868C) }
  static let textOnFill = Color(hex: 0xFAFAFA)

  // ---------- superfícies e bordas ----------
  // Vidro agora é opcional e começa desligado (chave nova: o tema padrão é sólido, sem translucidez).
  static let glassKey = "aparencia.vidro.escuro"
  static var glass: Bool { liquid || UserDefaults.standard.bool(forKey: glassKey) }
  // Liquid Glass: vidro do macOS 26 nos cartões e cores que seguem o claro/escuro do sistema.
  static let liquidKey = "aparencia.liquid"
  static var liquid: Bool { UserDefaults.standard.bool(forKey: liquidKey) }

  static var bgPageSolid: Color { tone(0xF2F2F5, 0x0D0D0F) }
  static var bgSurfaceSolid: Color { tone(0xFFFFFF, 0x161618) }
  static var bgSubtleSolid: Color { tone(0xF0F0F3, 0x1C1C1F) }

  static var bgPage: Color { glass ? .clear : bgPageSolid }
  static var bgSurface: Color {
    liquid ? veil(0.03, 0.06) : glass ? bgSurfaceSolid.opacity(0.72) : bgSurfaceSolid
  }
  static var bgSubtle: Color {
    liquid ? veil(0.04, 0.05) : glass ? bgSubtleSolid.opacity(0.6) : bgSubtleSolid
  }
  static var bgHover: Color { liquid ? veil(0.05, 0.06) : Color.white.opacity(0.045) }
  static var border: Color { liquid ? veil(0.10, 0.12) : Color(hex: 0x232326) }
  static var borderStrong: Color { pick(0x36363C, light: 0xC6C6CC) }
  static var track: Color { pick(0x2A2A2E, light: 0xD9D9DE) }

  // ---------- status: preenchimento, texto e fundo suave do mesmo matiz ----------
  // Amarelo (não âmbar) na atenção, para não se confundir com o laranja do acento.
  static let success = Color(hex: 0x30D158)
  static var successText: Color { tone(0x1E8E3E, 0x30D158) }
  static var successSoft: Color { tone(0xDDF5E3, 0x10241A) }
  static var warning: Color { pick(0xFFD60A, light: 0xE0A800) }
  static var warningText: Color { pick(0xFFD60A, light: 0x8A6500) }
  static var warningSoft: Color { tone(0xFFF3C4, 0x2B2410) }
  static let danger = Color(hex: 0xFF453A)
  static let dangerFill = Color(hex: 0xDC2626)        // botão de perigo
  static var dangerText: Color { tone(0xC4271D, 0xFF6B61) }
  static var dangerSoft: Color { tone(0xFDE2E0, 0x2D1513) }

  // ---------- gráficos (ordem das séries): a cor principal e tons de cinza ----------
  static var chart1: Color { accent }
  static var chart2: Color { fillMix(Accent.paper, 0.45) }
  static var chart3: Color { pick(0xD8D8DC, light: 0x55555B) }
  static var chart4: Color { pick(0x8E8E94) }
  static var chart5: Color { pick(0x5A5A60, light: 0xB8B8BE) }

  // ---------- tipografia: Red Hat Display em títulos, Inter na interface, Red Hat Mono em código ----------
  static func display(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
    .custom("Red Hat Display", size: size).weight(weight)
  }
  static func inter(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    .custom("Inter", size: size).weight(weight)
  }
  static func mono(_ size: CGFloat = 13, _ weight: Font.Weight = .regular) -> Font {
    .custom("Red Hat Mono", size: size).weight(weight)
  }
  // Números em matriz de pontos (Doto, SIL OFL 1.1 — licença em Fonts/Doto-OFL.txt).
  static func dot(_ size: CGFloat, _ weight: Font.Weight = .heavy) -> Font {
    .custom("Doto", size: size).weight(weight)
  }

  static let headingXL = inter(26, .semibold)      // título da página
  static let headingMD = display(20, .semibold)
  static let headingSM = display(18, .semibold)
  static let kpi = dot(34)                         // número de impacto (matriz de pontos)
  static let headline = inter(15, .semibold)       // título de cartão
  static let bodyLG = inter(16)
  static let body = inter(14)
  static let bodySM = inter(13)
  static let caption = inter(12)
  static let overline = mono(10.5, .semibold)      // caixa alta, monoespaçado, espaçamento largo

  // ---------- espaçamento (múltiplos de 4) e raios ----------
  static let gutter: CGFloat = 24                   // moldura em 1366 px
  static let gap: CGFloat = 16                      // entre cartões
  static let cardPad: CGFloat = 24                  // cartão de produto
  static let chartPad: CGFloat = 16                 // cartão de gráfico e indicador
  static let radiusCard: CGFloat = 12               // painéis (como na referência)
  static let radiusControl: CGFloat = 8             // botão médio e campo
  static let radiusSmall: CGFloat = 6               // botão pequeno, tooltip, item do menu
  static let radiusXS: CGFloat = 4                  // botão xs, checkbox, tag

  static var cardShape: CardShape { CardShape() }

  // ---------- movimento ----------
  static let hover = Animation.easeOut(duration: 0.15)
  static let enter = Animation.easeOut(duration: 0.2)

  // Cor de um medidor: ação no normal, âmbar na atenção, vermelho no crítico.
  static func level(_ v: Double) -> Color {
    v >= 0.9 ? danger : v >= 0.75 ? warning : accent
  }
}

extension View {
  // No tema padrão os cartões e controles são planos (só borda).
  func cardShadow() -> some View { self }
  func controlShadow() -> some View { self }
  // Camadas altas, como notificações e diálogos.
  func floatingShadow() -> some View {
    shadow(color: .black.opacity(0.08), radius: 8, y: 4)
      .shadow(color: .black.opacity(0.10), radius: 24, y: 12)
  }
}

struct CardShape: InsettableShape {
  var inset: CGFloat = 0
  func path(in rect: CGRect) -> Path {
    RoundedRectangle(cornerRadius: max(0, CS.radiusCard - inset), style: .continuous).path(in: rect.insetBy(dx: inset, dy: inset))
  }
  func inset(by amount: CGFloat) -> CardShape { var s = self; s.inset += amount; return s }
}

/// Os temas num lugar só (Inicialização › Tema e menu Visualizar › Tema).
enum AppTheme: String, CaseIterable, Identifiable {
  case escuro, vidro, liquid
  var id: String { rawValue }
  var title: String {
    switch self {
    case .escuro: return "Escuro"
    case .vidro: return "Vidro escuro"
    case .liquid: return "Liquid Glass"
    }
  }
  static var current: AppTheme {
    CS.liquid ? .liquid : UserDefaults.standard.bool(forKey: CS.glassKey) ? .vidro : .escuro
  }
  func apply() {
    let d = UserDefaults.standard
    d.set(self == .vidro, forKey: CS.glassKey)
    d.set(self == .liquid, forKey: CS.liquidKey)
  }
}
