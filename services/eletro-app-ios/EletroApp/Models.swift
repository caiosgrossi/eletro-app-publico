import Foundation

/// Espelha o `Result.to_dict()` do `pipeline/analyze.py` (sem o sinal).
struct AnalysisResult: Decodable {
    struct Finding: Decodable, Hashable {
        let label: String
        let prob: Double
    }

    struct Score: Decodable, Hashable {
        let code: String  // código SCP
        let prob: Double
    }

    let status: String
    let reason: String?
    let detail: String?
    let layout: String?
    let layoutCost: Double?
    let coverage: [String: Double]
    let top: [Finding]
    let scores: [Score]?  // os 71 códigos; ausente em servidores antigos
    let disclaimer: String

    var isOK: Bool { status == "ok" }

    func prob(_ codigo: String) -> Double? { scores?.first { $0.code == codigo }?.prob }
}

struct Health: Decodable {
    let status: String
    let mock: Bool
}

enum Disclaimer {
    static let text = "Protótipo de pesquisa. Não é um dispositivo médico e não substitui a avaliação de um médico."
}

/// Texto para o usuário a partir do `reason` devolvido pelo servidor.
enum Rejection {
    static func title(for reason: String?) -> String {
        switch reason {
        case "digitization_error": "Não foi possível ler o traçado"
        case "unknown_layout": "Formato do ECG não reconhecido"
        case "missing_leads": "Faltam derivações na foto"
        default: "Foto rejeitada"
        }
    }

    static func hint(for reason: String?) -> String {
        switch reason {
        case "unknown_layout":
            "O app aceita ECG de 12 derivações em formato padrão (por exemplo, 3×4 com tira de ritmo). "
                + "Enquadre o papel inteiro."
        case "missing_leads":
            "O papel inteiro precisa aparecer, sem cortes nas bordas."
        default:
            "Fotografe de novo com o papel plano, bem iluminado e sem sombra forte."
        }
    }
}
