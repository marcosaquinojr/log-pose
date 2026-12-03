// Desenha o ícone do Log Pose (1024×1024): globo de vidro com agulha, centralizado.
// Desenho original, feito só com formas geométricas. Uso: swift icon/desenhar-icone.swift <saida.png>
import AppKit

let S: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon-1024.png"
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(S), pixelsHigh: Int(S), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext   // origem embaixo à esquerda

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
  CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
          blue: CGFloat(hex & 0xff) / 255, alpha: a)
}
func gradient(_ stops: [(CGColor, CGFloat)]) -> CGGradient {
  CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: stops.map(\.0) as CFArray,
             locations: stops.map(\.1))!
}
func linear(_ path: CGPath, _ g: CGGradient, from: CGPoint, to: CGPoint) {
  ctx.saveGState(); ctx.addPath(path); ctx.clip()
  ctx.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
  ctx.restoreGState()
}
func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGPath {
  CGPath(ellipseIn: CGRect(x: cx - w / 2, y: cy - h / 2, width: w, height: h), transform: nil)
}

// ---------- corpo: quadrado arredondado azul-oceano, na grade de ícones do macOS (824 px) ----------
let body = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: rgb(0x000000, 0.35))
ctx.addPath(body); ctx.setFillColor(rgb(0x0A2740)); ctx.fillPath()
ctx.restoreGState()
linear(body, gradient([(rgb(0x14507A), 0), (rgb(0x0A2740), 0.65), (rgb(0x061726), 1)]), from: CGPoint(x: 512, y: 924), to: CGPoint(x: 512, y: 100))

// Linhas de onda discretas no fundo.
ctx.saveGState(); ctx.addPath(body); ctx.clip()
ctx.setStrokeColor(rgb(0x5FB4E8, 0.10)); ctx.setLineWidth(6); ctx.setLineCap(.round)
for (i, y) in [250.0, 200.0, 150.0].enumerated() {
  let p = CGMutablePath(); p.move(to: CGPoint(x: 100, y: y))
  var x: CGFloat = 100
  while x < 924 { p.addQuadCurve(to: CGPoint(x: x + 80, y: y), control: CGPoint(x: x + 40, y: y + (i % 2 == 0 ? 22 : -22))); x += 80 }
  ctx.addPath(p); ctx.strokePath()
}
ctx.restoreGState()

// ---------- globo de vidro ----------
// Centralizado e grande: ~80 px de margem dentro do corpo de 824 px. `k` escala os detalhes desenhados para raio 245.
let gc = CGPoint(x: 512, y: 512), gr: CGFloat = 330, k = gr / 245
let globe = ellipse(gc.x, gc.y, gr * 2, gr * 2)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: rgb(0x000000, 0.45))
ctx.addPath(globe); ctx.setFillColor(rgb(0x0B2A44, 0.9)); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState(); ctx.addPath(globe); ctx.clip()
ctx.drawRadialGradient(gradient([(rgb(0x2E7FB8, 0.55), 0), (rgb(0x174B73, 0.75), 0.7), (rgb(0x9BD8FF, 0.85), 1)]),
                       startCenter: CGPoint(x: gc.x - 40 * k, y: gc.y + 40 * k), startRadius: 0, endCenter: gc, endRadius: gr, options: [])
// Bolhas pequenas presas no vidro.
for (dx, dy, r) in [(-120.0, -90.0, 10.0), (-95.0, -130.0, 6.0), (130.0, -40.0, 8.0), (60.0, -160.0, 5.0)] {
  ctx.addPath(ellipse(gc.x + dx * k, gc.y + dy * k, r * 2 * k, r * 2 * k)); ctx.setStrokeColor(rgb(0xCFEFFF, 0.45)); ctx.setLineWidth(3); ctx.strokePath()
}
ctx.restoreGState()

// ---------- agulha: losango vermelho e branco, apontando para o alto, levemente à direita ----------
let ang: CGFloat = .pi / 180 * 68, len: CGFloat = 165 * k, half: CGFloat = 24 * k
func needleHalf(_ dir: CGFloat) -> CGPath {
  let tip = CGPoint(x: gc.x + cos(ang) * len * dir, y: gc.y + sin(ang) * len * dir)
  let side1 = CGPoint(x: gc.x + cos(ang + .pi / 2) * half, y: gc.y + sin(ang + .pi / 2) * half)
  let side2 = CGPoint(x: gc.x - cos(ang + .pi / 2) * half, y: gc.y - sin(ang + .pi / 2) * half)
  let p = CGMutablePath(); p.move(to: tip); p.addLine(to: side1); p.addLine(to: side2); p.closeSubpath(); return p
}
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 6 * k, height: -10 * k), blur: 14 * k, color: rgb(0x000000, 0.4))
ctx.addPath(needleHalf(1)); ctx.setFillColor(rgb(0xE5432D)); ctx.fillPath()
ctx.addPath(needleHalf(-1)); ctx.setFillColor(rgb(0xEEF3F6)); ctx.fillPath()
ctx.restoreGState()
// Meia face escura em cada metade dá volume à agulha.
for (dir, color) in [(CGFloat(1), rgb(0x9E2414, 0.55)), (-1, rgb(0x9AA7B0, 0.55))] {
  let tip = CGPoint(x: gc.x + cos(ang) * len * dir, y: gc.y + sin(ang) * len * dir)
  let side = CGPoint(x: gc.x - cos(ang + .pi / 2) * half, y: gc.y - sin(ang + .pi / 2) * half)
  ctx.move(to: tip); ctx.addLine(to: side); ctx.addLine(to: gc); ctx.closePath()
  ctx.setFillColor(color); ctx.fillPath()
}
// Pino central de latão.
linear(ellipse(gc.x, gc.y, 44 * k, 44 * k), gradient([(rgb(0xF6D98C), 0), (rgb(0x8A5A1E), 1)]),
       from: CGPoint(x: gc.x - 22 * k, y: gc.y + 22 * k), to: CGPoint(x: gc.x + 22 * k, y: gc.y - 22 * k))

// ---------- reflexos do vidro ----------
ctx.saveGState(); ctx.addPath(globe); ctx.clip()
let hl = ellipse(gc.x - 85 * k, gc.y + 120 * k, 230 * k, 130 * k)
ctx.saveGState(); ctx.addPath(hl); ctx.clip()
ctx.drawLinearGradient(gradient([(rgb(0xFFFFFF, 0.75), 0), (rgb(0xFFFFFF, 0), 1)]),
                       start: CGPoint(x: gc.x - 85 * k, y: gc.y + 185 * k), end: CGPoint(x: gc.x - 85 * k, y: gc.y + 55 * k), options: [])
ctx.restoreGState()
// Brilho fino na borda de baixo à direita.
ctx.setStrokeColor(rgb(0xDFF6FF, 0.55)); ctx.setLineWidth(10 * k); ctx.setLineCap(.round)
ctx.addArc(center: gc, radius: gr - 22 * k, startAngle: -.pi * 0.42, endAngle: -.pi * 0.08, clockwise: false); ctx.strokePath()
ctx.restoreGState()
ctx.addPath(globe); ctx.setStrokeColor(rgb(0xE6F7FF, 0.7)); ctx.setLineWidth(7 * k); ctx.strokePath()

NSGraphicsContext.current = nil
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("ícone salvo em \(out)")
