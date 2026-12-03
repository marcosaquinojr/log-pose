// Desenha o ícone do Log Pose (1024×1024): globo de vidro com agulha, base de latão e pulseira de couro.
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

// ---------- pulseira: faixa de couro em anel, por trás da base ----------
let strapCY: CGFloat = 330
func strapRing(_ w: CGFloat, _ h: CGFloat) -> CGPath {
  let outer = CGMutablePath(); outer.addPath(ellipse(512, strapCY, w, h))
  outer.addPath(ellipse(512, strapCY + 6, w - 150, h - 120)); return outer
}
ctx.saveGState(); ctx.addPath(body); ctx.clip()
ctx.saveGState()
ctx.addPath(strapRing(760, 300)); ctx.clip(using: .evenOdd)
ctx.drawLinearGradient(gradient([(rgb(0x8A5230), 0), (rgb(0x5C3218), 0.55), (rgb(0x3A1E0E), 1)]),
                       start: CGPoint(x: 512, y: strapCY + 150), end: CGPoint(x: 512, y: strapCY - 150), options: [])
ctx.restoreGState()
// Costura tracejada no meio da faixa.
ctx.setStrokeColor(rgb(0xE8C18A, 0.75)); ctx.setLineWidth(5); ctx.setLineDash(phase: 0, lengths: [16, 12])
ctx.addPath(ellipse(512, strapCY + 3, 685, 240)); ctx.strokePath()
ctx.setLineDash(phase: 0, lengths: [])
ctx.restoreGState()

// ---------- base de latão: cilindro curto sob o globo ----------
let baseTop: CGFloat = 420, baseBottom: CGFloat = 330, baseW: CGFloat = 330
let cyl = CGMutablePath()
cyl.addRect(CGRect(x: 512 - baseW / 2, y: baseBottom, width: baseW, height: baseTop - baseBottom))
cyl.addPath(ellipse(512, baseBottom, baseW, 80))
linear(cyl, gradient([(rgb(0x7A4E18), 0), (rgb(0xE0B45A), 0.35), (rgb(0xF6D98C), 0.5), (rgb(0xB8862F), 0.75), (rgb(0x6E4512), 1)]),
       from: CGPoint(x: 512 - baseW / 2, y: 0), to: CGPoint(x: 512 + baseW / 2, y: 0))
linear(ellipse(512, baseTop, baseW, 80), gradient([(rgb(0xF3D488), 0), (rgb(0xA87A2C), 1)]),
       from: CGPoint(x: 512, y: baseTop + 40), to: CGPoint(x: 512, y: baseTop - 40))
// Anel escuro onde o vidro encaixa.
ctx.addPath(ellipse(512, baseTop + 4, baseW - 70, 50)); ctx.setFillColor(rgb(0x4A2E0C, 0.85)); ctx.fillPath()

// ---------- globo de vidro ----------
let gc = CGPoint(x: 512, y: 610), gr: CGFloat = 245
let globe = ellipse(gc.x, gc.y, gr * 2, gr * 2)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: rgb(0x000000, 0.45))
ctx.addPath(globe); ctx.setFillColor(rgb(0x0B2A44, 0.9)); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState(); ctx.addPath(globe); ctx.clip()
ctx.drawRadialGradient(gradient([(rgb(0x2E7FB8, 0.55), 0), (rgb(0x174B73, 0.75), 0.7), (rgb(0x9BD8FF, 0.85), 1)]),
                       startCenter: CGPoint(x: gc.x - 40, y: gc.y + 40), startRadius: 0, endCenter: gc, endRadius: gr, options: [])
// Bolhas pequenas presas no vidro.
for (dx, dy, r) in [(-120.0, -90.0, 10.0), (-95.0, -130.0, 6.0), (130.0, -40.0, 8.0), (60.0, -160.0, 5.0)] {
  ctx.addPath(ellipse(gc.x + dx, gc.y + dy, r * 2, r * 2)); ctx.setStrokeColor(rgb(0xCFEFFF, 0.45)); ctx.setLineWidth(3); ctx.strokePath()
}
ctx.restoreGState()

// ---------- agulha: losango vermelho e branco, apontando para o alto, levemente à direita ----------
let ang: CGFloat = .pi / 180 * 68, len: CGFloat = 165, half: CGFloat = 24
func needleHalf(_ dir: CGFloat) -> CGPath {
  let tip = CGPoint(x: gc.x + cos(ang) * len * dir, y: gc.y + sin(ang) * len * dir)
  let side1 = CGPoint(x: gc.x + cos(ang + .pi / 2) * half, y: gc.y + sin(ang + .pi / 2) * half)
  let side2 = CGPoint(x: gc.x - cos(ang + .pi / 2) * half, y: gc.y - sin(ang + .pi / 2) * half)
  let p = CGMutablePath(); p.move(to: tip); p.addLine(to: side1); p.addLine(to: side2); p.closeSubpath(); return p
}
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 6, height: -10), blur: 14, color: rgb(0x000000, 0.4))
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
linear(ellipse(gc.x, gc.y, 44, 44), gradient([(rgb(0xF6D98C), 0), (rgb(0x8A5A1E), 1)]),
       from: CGPoint(x: gc.x - 22, y: gc.y + 22), to: CGPoint(x: gc.x + 22, y: gc.y - 22))

// ---------- reflexos do vidro ----------
ctx.saveGState(); ctx.addPath(globe); ctx.clip()
let hl = ellipse(gc.x - 85, gc.y + 120, 230, 130)
ctx.saveGState(); ctx.addPath(hl); ctx.clip()
ctx.drawLinearGradient(gradient([(rgb(0xFFFFFF, 0.75), 0), (rgb(0xFFFFFF, 0), 1)]),
                       start: CGPoint(x: gc.x - 85, y: gc.y + 185), end: CGPoint(x: gc.x - 85, y: gc.y + 55), options: [])
ctx.restoreGState()
// Brilho fino na borda de baixo à direita.
ctx.setStrokeColor(rgb(0xDFF6FF, 0.55)); ctx.setLineWidth(10); ctx.setLineCap(.round)
ctx.addArc(center: gc, radius: gr - 22, startAngle: -.pi * 0.42, endAngle: -.pi * 0.08, clockwise: false); ctx.strokePath()
ctx.restoreGState()
ctx.addPath(globe); ctx.setStrokeColor(rgb(0xE6F7FF, 0.7)); ctx.setLineWidth(7); ctx.strokePath()

NSGraphicsContext.current = nil
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("ícone salvo em \(out)")
