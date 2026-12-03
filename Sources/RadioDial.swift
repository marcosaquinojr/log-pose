// Barra de sintonia de rádio: escala de dial com marcas, faixa preenchida na cor principal e agulha.
// Com progresso real a agulha acompanha o valor e oscila de leve; sem progresso ela varre o dial (modo procurando).
// Com "Reduzir movimento" ligado nada oscila nem varre.
import SwiftUI

struct RadioDial: View {
  /// 0…1, ou nil quando ainda não dá para medir (modo indeterminado).
  let progress: Double?
  var label: String? = nil
  var height: CGFloat = 46
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    HStack(spacing: 16) {
      TimelineView(.animation(paused: reduceMotion)) { tl in
        let t = tl.date.timeIntervalSinceReferenceDate
        Canvas { g, size in draw(g, size, t) }
      }
      .frame(height: height)
      if let label {
        Text(label).font(CS.dot(26, .black)).foregroundStyle(CS.textBrand).monospacedDigit()
          .lineLimit(1).fixedSize()
          .frame(minWidth: 120, alignment: .trailing)   // largura fixa: o dial não pula quando o número muda
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(progress == nil ? "Procurando" : "Progresso")
    .accessibilityValue(label ?? progress.map { "\(Int(($0 * 100).rounded()))%" } ?? "")
  }

  /// Posição da agulha (0…1) no instante `t`.
  func needle(_ t: Double) -> Double {
    guard let p = progress else {
      return reduceMotion ? 0.5 : 0.5 - 0.42 * cos(t * 1.6)      // varre de ponta a ponta
    }
    let wobble = reduceMotion ? 0 : 0.006 * sin(t * 9) + 0.004 * sin(t * 23)
    return min(max(p + wobble, 0), 1)
  }

  private func draw(_ g: GraphicsContext, _ size: CGSize, _ t: Double) {
    let w = size.width, h = size.height, pad: CGFloat = 4
    let bandY = h * 0.62, bandH: CGFloat = 6
    let x = { (v: Double) in pad + CGFloat(v) * (w - pad * 2) }

    // Marcas do dial: uma grande a cada cinco, como a escala de FM.
    let ticks = max(10, Int(w / 9))
    for i in 0...ticks {
      let v = Double(i) / Double(ticks), big = i % 5 == 0
      let tick = Path(CGRect(x: x(v) - 0.5, y: bandY - (big ? 16 : 9) - 3, width: 1, height: big ? 16 : 9))
      g.fill(tick, with: .color(big ? CS.textTertiary : CS.borderStrong))
    }

    // Faixa: trilho e preenchimento até o progresso (no modo procurando, só o trilho).
    let track = Path(roundedRect: CGRect(x: pad, y: bandY, width: w - pad * 2, height: bandH), cornerRadius: bandH / 2)
    g.fill(track, with: .color(CS.track))
    if let p = progress, p > 0 {
      let fill = Path(roundedRect: CGRect(x: pad, y: bandY, width: max(bandH, x(min(p, 1)) - pad), height: bandH), cornerRadius: bandH / 2)
      g.fill(fill, with: .color(CS.accent))
    }

    // Agulha com brilho suave, como o ponteiro iluminado de um rádio antigo.
    let nx = x(needle(t))
    let glow = Path(roundedRect: CGRect(x: nx - 5, y: 1, width: 10, height: h - 2), cornerRadius: 5)
    g.fill(glow, with: .color(CS.accent.opacity(0.18)))
    let pin = Path(roundedRect: CGRect(x: nx - 1.25, y: 1, width: 2.5, height: h - 2), cornerRadius: 1.25)
    g.fill(pin, with: .color(CS.accent))
  }
}

/// O dial no lugar do botão principal enquanto o trabalho roda: título em LED à esquerda, dial à direita.
struct DialPanel: View {
  let title: String
  let progress: Double?
  var label: String? = nil
  var height: CGFloat = 60

  var body: some View {
    HStack(spacing: 20) {
      Text(title.uppercased()).font(CS.dot(height >= 80 ? 30 : 22, .black)).tracking(1.5).foregroundStyle(CS.textBrand)
        .lineLimit(1).fixedSize()
      RadioDial(progress: progress, label: label, height: min(46, height - 20))
    }
    .padding(.horizontal, 20)
    .frame(maxWidth: .infinity).frame(height: height)
    .background(CS.accentSoft, in: RoundedRectangle(cornerRadius: CS.radiusCard))
    .overlay(RoundedRectangle(cornerRadius: CS.radiusCard).strokeBorder(CS.accent.opacity(0.45)))
  }
}
