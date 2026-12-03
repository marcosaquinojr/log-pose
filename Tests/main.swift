// Testes da primeira abertura e das Novidades (./test.sh). Sem framework: cada check falha com exit 1.
import Foundation

var falhas = 0
func check(_ ok: Bool, _ msg: String, line: Int = #line) {
  if !ok { falhas += 1; print("FALHOU (linha \(line)): \(msg)") }
}

// Qual tela abre.
check(Novidades.screen(onboarded: false, seen: nil, current: "1.0.0") == .onboarding, "instalação nova: onboarding")
check(Novidades.screen(onboarded: false, seen: "0.9.0", current: "1.0.0") == .onboarding, "onboarding vem antes das Novidades")
check(Novidades.screen(onboarded: true, seen: "1.0.0", current: "1.0.0") == nil, "mesma versão: nada")
check(Novidades.screen(onboarded: true, seen: "1.0.0", current: "1.1.0") == .whatsNew, "versão nova: Novidades")
check(Novidades.screen(onboarded: true, seen: nil, current: "1.0.0") == .whatsNew, "sem versão vista: Novidades")

// Notas tiradas do CHANGELOG.
let exemplo = """
# Changelog
## [1.1.0] - 2027-01-01
- Novo A
- Novo B
## [1.0.0] - 2026-12-03
- Primeira
"""
check(Novidades.notes(for: "1.1.0", in: exemplo) == ["Novo A", "Novo B"], "seção da versão")
check(Novidades.notes(for: "1.0.0", in: exemplo) == ["Primeira"], "última seção")
check(Novidades.notes(for: "2.0.0", in: exemplo).isEmpty, "versão sem seção")

// Cor principal: contraste garantido em qualquer cor escolhida.
check(Accent.hex == Accent.defaultHex || UserDefaults.standard.object(forKey: Accent.key) != nil, "sem escolha: laranja padrão")
check(abs(Accent.contrast(0x000000, 0xFFFFFF) - 21) < 0.01, "contraste preto/branco é 21:1")
check(Accent.mix(0x000000, 0xFFFFFF, 0.5) == 0x808080, "mistura no meio")
for c: UInt32 in [0xFF6A1A, 0xFFFF00, 0xFFFFFF, 0x000000, 0x0A1F44, 0x00FF7F, 0x7A00FF, 0xFFC0CB] {
  let fill = Accent.fill(c), text = Accent.text(c)
  check(Accent.contrast(fill.light, Accent.lightBg) >= 3 && Accent.contrast(fill.dark, Accent.darkBg) >= 3, "barra legível: \(String(c, radix: 16))")
  check(Accent.contrast(text.light, Accent.lightBg) >= 4.5 && Accent.contrast(text.dark, Accent.darkBg) >= 4.5, "texto legível: \(String(c, radix: 16))")
  for f in [fill.light, fill.dark] { check(Accent.contrast(Accent.onAccent(f), f) >= 4.5, "texto sobre o acento: \(String(f, radix: 16))") }
}
check(Accent.onAccent(0xFFFF00) == Accent.ink && Accent.onAccent(0x0A1F44) == Accent.paper, "texto escuro no claro, branco no escuro")
check(Accent.fill(0xFF6A1A).dark == 0xFF6A1A, "laranja padrão intacto no tema escuro")

// A versão do install.sh precisa ter seção no CHANGELOG.md de verdade.
let raiz = URL(fileURLWithPath: CommandLine.arguments[1])
let install = try! String(contentsOf: raiz.appendingPathComponent("install.sh"), encoding: .utf8)
let versao = install.components(separatedBy: "\n").first { $0.hasPrefix("VERSION=") }?
  .replacingOccurrences(of: "VERSION=", with: "").replacingOccurrences(of: "\"", with: "") ?? ""
let changelog = try! String(contentsOf: raiz.appendingPathComponent("CHANGELOG.md"), encoding: .utf8)
check(!versao.isEmpty && !Novidades.notes(for: versao, in: changelog).isEmpty, "CHANGELOG tem a versão \(versao)")

print(falhas == 0 ? "ok: todos os testes passaram" : "\(falhas) teste(s) falharam")
exit(falhas == 0 ? 0 : 1)
