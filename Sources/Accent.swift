// Cor principal escolhida pela pessoa (Ajustes › Aparência). Só Foundation, para os testes rodarem sem o app.
// Daqui saem as variações (hover, suave, texto) com o contraste corrigido para cada fundo.
import Foundation

enum Accent {
  static let key = "aparencia.destaque"
  static let defaultHex: UInt32 = 0xFF6A1A           // laranja do Log Pose

  /// Fundos de referência para o contraste: cartão do tema escuro e cartão do tema claro.
  static let darkBg: UInt32 = 0x161618, lightBg: UInt32 = 0xFFFFFF
  static let ink: UInt32 = 0x0B0B0C, paper: UInt32 = 0xFFFFFF

  static var hex: UInt32 {
    let v = UserDefaults.standard.object(forKey: key) as? Int
    return v.map { UInt32(truncatingIfNeeded: $0) & 0xFFFFFF } ?? defaultHex
  }

  // ---------- cor e contraste (WCAG 2) ----------
  static func channels(_ c: UInt32) -> (Double, Double, Double) {
    (Double((c >> 16) & 0xff) / 255, Double((c >> 8) & 0xff) / 255, Double(c & 0xff) / 255)
  }
  static func luminance(_ c: UInt32) -> Double {
    func lin(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
    let (r, g, b) = channels(c)
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
  }
  static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
    let (x, y) = (luminance(a), luminance(b))
    return (max(x, y) + 0.05) / (min(x, y) + 0.05)
  }
  /// Mistura `a` com `b` (t = 0 é só `a`, t = 1 é só `b`).
  static func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
    let (ar, ag, ab) = channels(a), (br, bg, bb) = channels(b)
    func ch(_ x: Double, _ y: Double) -> UInt32 { UInt32(((x + (y - x) * t) * 255).rounded()) }
    return ch(ar, br) << 16 | ch(ag, bg) << 8 | ch(ab, bb)
  }
  /// Clareia (fundo escuro) ou escurece (fundo claro) a cor só o necessário para chegar ao contraste mínimo.
  static func ensure(_ c: UInt32, on bg: UInt32, min ratio: Double) -> UInt32 {
    if contrast(c, bg) >= ratio { return c }
    let target = luminance(bg) < 0.5 ? paper : ink
    var t = 0.0
    while t < 1 { t += 0.02; let m = mix(c, target, t); if contrast(m, bg) >= ratio { return m } }
    return target
  }
  /// Texto sobre o acento: escuro ou branco, o que contrastar mais.
  static func onAccent(_ c: UInt32) -> UInt32 { contrast(c, ink) >= contrast(c, paper) ? ink : paper }

  // ---------- tokens: (cor do tema claro, cor do tema escuro) ----------
  typealias Pair = (light: UInt32, dark: UInt32)
  static func fill(_ c: UInt32) -> Pair { (ensure(c, on: lightBg, min: 3), ensure(c, on: darkBg, min: 3)) }   // barras, botões, gráficos
  static func text(_ c: UInt32) -> Pair { (ensure(c, on: lightBg, min: 4.5), ensure(c, on: darkBg, min: 4.5)) }
  static func soft(_ c: UInt32) -> Pair { (mix(c, paper, 0.84), mix(c, 0x0D0D0F, 0.84)) }
  static func selected(_ c: UInt32) -> Pair { (mix(c, paper, 0.9), mix(c, darkBg, 0.95)) }  // item ativo do menu lateral
}
