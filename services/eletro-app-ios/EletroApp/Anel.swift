import SwiftUI

/// Anel preenchido pela probabilidade crua do modelo.
struct Anel: View {
    let prob: Double?
    var diametro: CGFloat = 58
    var espessura: CGFloat = 7
    var mostraTexto = true
    @State private var visivel = false

    // abaixo de 1% a ponta arredondada viraria uma bolinha solta no topo do anel
    private var fracao: CGFloat {
        guard visivel, let prob, prob >= 0.01 else { return 0 }
        return CGFloat(prob)
    }

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: espessura)
            Circle()
                .trim(from: 0, to: fracao)
                .stroke(.tint, style: StrokeStyle(lineWidth: espessura, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if mostraTexto {
                Text(Formato.percentual(prob))
                    .font(.system(size: diametro * 0.24, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .padding(espessura)
            }
        }
        .frame(width: diametro, height: diametro)
        .onAppear { withAnimation(.easeOut(duration: 0.8)) { visivel = true } }
    }
}

struct CelulaAnel: View {
    let rotulo: Rotulo
    let prob: Double?
    let emPortugues: Bool

    var body: some View {
        VStack(spacing: 6) {
            Anel(prob: prob)
            Text(rotulo.nomeCurto(emPortugues: emPortugues))
                .font(.caption.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(rotulo.nome(emPortugues: emPortugues)): \(Formato.percentual(prob))")
        .accessibilityAddTraits(.isButton)
    }
}

struct LinhaRotulo: View {
    let rotulo: Rotulo
    let prob: Double?
    let emPortugues: Bool

    var body: some View {
        HStack(spacing: 12) {
            Anel(prob: prob, diametro: 26, espessura: 4, mostraTexto: false)
            VStack(alignment: .leading, spacing: 2) {
                Text(rotulo.nome(emPortugues: emPortugues))
                Text(rotulo.id)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(Formato.percentual(prob))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }
}
