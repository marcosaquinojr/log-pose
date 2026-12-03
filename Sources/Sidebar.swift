// Menu lateral do tema padrão, como na referência: uma coluna estreita de blocos numerados
// ("00 / Visão geral"), o ativo com borda e ponto laranja, e um mini cartão do disco no rodapé.
import SwiftUI

struct Sidebar: View {
  @EnvironmentObject var m: Monitor
  @Binding var collapsed: Bool

  var body: some View {
    VStack(spacing: 6) {
      // Espaço dos botões da janela (a barra de título está escondida).
      Color.clear.frame(height: 40)
      ForEach(Array(Section.allCases.enumerated()), id: \.element) { i, s in
        SidebarItem(number: i, section: s, on: m.section == s, collapsed: collapsed) { m.section = s }
      }
      Spacer(minLength: 8)
      HStack(spacing: 6) {
        IconButton(symbol: collapsed ? "sidebar.right" : "sidebar.left",
                   help: collapsed ? "Mostrar nomes no menu (⌃⌘S)" : "Menu só com ícones (⌃⌘S)") { collapsed.toggle() }
          .background(CS.bgSurface, in: RoundedRectangle(cornerRadius: CS.radiusSmall))
          .overlay(RoundedRectangle(cornerRadius: CS.radiusSmall).strokeBorder(CS.border))
        if !collapsed { Spacer(minLength: 0) }
      }
      if !collapsed, let ov = m.overview, let d = ov.root { DiskTile(disk: d, external: ov.volumes.filter { !$0.isInternal && !$0.readOnly }.count) }
    }
    .padding(.horizontal, 8).padding(.bottom, 10)
    .frame(width: collapsed ? 60 : 112)
    .frame(maxHeight: .infinity)
    .animation(.easeInOut(duration: 0.2), value: collapsed)
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Menu principal")
  }
}

private struct SidebarItem: View {
  let number: Int
  let section: Section
  let on: Bool
  let collapsed: Bool
  let action: () -> Void
  @State private var hover = false

  var body: some View {
    Button(action: action) {
      Group {
        if collapsed {
          Image(systemName: section.symbol).font(.system(size: 12, weight: .medium))
            .foregroundStyle(on ? CS.textBrand : hover ? CS.textPrimary : CS.textSecondary)
            .frame(maxWidth: .infinity).frame(height: 38)
        } else {
          VStack(alignment: .leading, spacing: 3) {
            HStack {
              Text(String(format: "%02d", number)).font(CS.mono(9.5, .semibold)).foregroundStyle(CS.textTertiary)
              Spacer(minLength: 0)
              if on { Rectangle().fill(CS.accent).frame(width: 5, height: 5) }
              else { Image(systemName: section.symbol).font(.system(size: 8, weight: .medium)).foregroundStyle(CS.textTertiary) }
            }
            Text(section.title).font(CS.inter(11, .semibold)).foregroundStyle(on || hover ? CS.textPrimary : CS.textBody)
              .lineLimit(1).minimumScaleFactor(0.75)
          }
          .padding(.horizontal, 8).padding(.vertical, 7)
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      .background(on ? CS.tone(0xFFEFE5, 0x1C1512) : hover ? CS.bgHover : CS.bgSurface, in: RoundedRectangle(cornerRadius: CS.radiusSmall))
      .overlay(RoundedRectangle(cornerRadius: CS.radiusSmall).strokeBorder(on ? CS.accent.opacity(0.8) : CS.border))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .onHover { hover = $0 }
    .animation(CS.hover, value: hover)
    .help(collapsed ? "\(String(format: "%02d", number)) \(section.title)" : "")
    .accessibilityLabel(section.title)
    .accessibilityAddTraits(on ? .isSelected : [])
  }
}

// Mini cartão do disco do sistema: nome, espaço livre em pontos e quantos discos externos estão montados.
private struct DiskTile: View {
  let disk: VolumeInfo
  let external: Int

  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      Text("DISCO").font(CS.mono(8.5, .semibold)).tracking(1.2).foregroundStyle(CS.textTertiary)
      Text(disk.name).font(CS.inter(10.5, .semibold)).foregroundStyle(CS.textBody).lineLimit(1)
      DotValue(text: fmtBytes(disk.avail), size: 14)
      if external > 0 {
        HStack(spacing: 4) {
          Rectangle().fill(CS.accent).frame(width: 4, height: 4)
          Text("+\(external) EXT").font(CS.mono(8.5, .semibold)).tracking(1).foregroundStyle(CS.textTertiary)
        }
      }
    }
    .padding(8)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(CS.bgSurface, in: RoundedRectangle(cornerRadius: CS.radiusSmall))
    .overlay(RoundedRectangle(cornerRadius: CS.radiusSmall).strokeBorder(CS.border))
  }
}
