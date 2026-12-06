import SwiftUI

enum AreteTheme {
    static let accent = Color.arete(0x263D35, 0xBBCEBF)
    static let paper = Color.arete(0xF5F3EE, 0x17211D)
    static let card = Color.arete(0xFFFEFA, 0x222E28)
    static let sage = Color.arete(0x819D8D, 0x8DAF9A)
    static let dusk = Color.arete(0x7C89AC, 0xA3AFCC)
    static let gold = Color.arete(0xC6A679, 0xD5BA91)
}
struct AreteBrandView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "leaf").font(.largeTitle).accessibilityHidden(true)
            Text("Arete").font(.system(.largeTitle, design: .serif).bold())
            Text("日臻").font(.title2)
            Text("Become through action.").font(.system(.body, design: .serif).italic()).padding(.top, 24)
            Text("以行动塑造自我。")
        }.foregroundStyle(AreteTheme.accent).frame(maxWidth: .infinity, maxHeight: .infinity).background(AreteTheme.paper)
    }
}
