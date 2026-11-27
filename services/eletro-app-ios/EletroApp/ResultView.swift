import SwiftUI

struct ResultView: View {
    let image: UIImage
    let result: AnalysisResult
    let onRetry: () -> Void

    var body: some View {
        List {
            Section {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 200)
                    .frame(maxWidth: .infinity)
            }
            if result.isOK {
                Section {
                    ForEach(result.top, id: \.self) { finding in
                        HStack {
                            Text(finding.label)
                            Spacer()
                            Text(finding.prob, format: .percent.precision(.fractionLength(0)))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Achados")
                } footer: {
                    Text("Probabilidade estimada por um modelo treinado no PTB-XL, sem calibração clínica.")
                }
            } else {
                Section {
                    Label(Rejection.title(for: result.reason), systemImage: "exclamationmark.triangle.fill")
                        .font(.headline)
                        .foregroundStyle(.orange)
                    Text(Rejection.hint(for: result.reason))
                }
            }
            Section("Qualidade da leitura") {
                LabeledContent("Formato", value: result.layout ?? "—")
                if let cost = result.layoutCost {
                    LabeledContent("Custo do encaixe", value: cost, format: .number.precision(.fractionLength(3)))
                }
                if let detail = result.detail {
                    LabeledContent("Detalhe", value: detail)
                }
            }
            Section {
                Text(result.disclaimer)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section {
                Button(result.isOK ? "Analisar outro ECG" : "Tirar outra foto", action: onRetry)
            }
        }
    }
}
