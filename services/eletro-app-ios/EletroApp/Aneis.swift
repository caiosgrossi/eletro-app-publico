import Foundation

struct GrupoDeAneis: Identifiable {
    let titulo: String
    let codigos: [String]
    var id: String { titulo }
}

enum Aneis {
    // Provisório: escolhidos pela avaliação do ECGFounder. Trocar pela avaliação por classe do classificador atual
    // no fold 10 (com foto e digitalização) quando ela sair.
    static let grupos = [
        GrupoDeAneis(titulo: "Ritmo e condução", codigos: ["AFIB", "CLBBB", "CRBBB", "LAFB", "PVC"]),
        GrupoDeAneis(titulo: "Isquemia e estrutura", codigos: ["ASMI", "LMI", "IMI", "LVH"]),
    ]
}

enum Formato {
    /// Probabilidade crua do modelo; os extremos não viram 0% nem 100% para não sugerir certeza.
    static func percentual(_ p: Double?) -> String {
        guard let p else { return "—" }
        if p >= 0.995 { return ">99%" }
        if p < 0.005 { return "<1%" }
        return p.formatted(.percent.precision(.fractionLength(0)))
    }
}
