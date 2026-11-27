import Foundation

// Gerado a partir do scp_statements.csv do PTB-XL e da tabela de exemplos do LITFL; textos em português revisáveis.

enum TipoRotulo: String {
    case diagnostico, forma, ritmo

    var titulo: String {
        switch self {
        case .diagnostico: "Diagnóstico"
        case .forma: "Forma do traçado"
        case .ritmo: "Ritmo"
        }
    }
}

/// Superclasse diagnóstica do PTB-XL.
enum ClasseDiagnostica: String {
    case norm, mi, sttc, cd, hyp

    var titulo: String {
        switch self {
        case .norm: "Normal"
        case .mi: "Infarto"
        case .sttc: "Alterações de ST/T"
        case .cd: "Distúrbios de condução"
        case .hyp: "Hipertrofia e sobrecarga"
        }
    }
}

struct Figura: Hashable, Identifiable {
    enum Secao: String {
        case comoReconhecer = "Como reconhecer"
        case exemplos = "Exemplos"
    }

    let asset: String
    let secao: Secao
    let legenda: String
    let pagina: URL  // página de origem no LITFL, para o crédito
    let fonte: String  // título dessa página

    var id: String { asset }
}

struct Rotulo: Identifiable, Hashable {
    let id: String  // código SCP
    let en: String  // descrição original do PTB-XL
    let pt: String
    let sigla: String
    let tipo: TipoRotulo
    let classe: ClasseDiagnostica?
    let resumo: String
    let exemplosAproximados: Bool  // as figuras mostram padrões relacionados, não exatamente o do código
    let figuras: [Figura]

    func nome(emPortugues: Bool) -> String { emPortugues ? pt : en }
    func nomeCurto(emPortugues: Bool) -> String { emPortugues ? sigla : id }
}

enum Catalogo {
    static let porCodigo = Dictionary(uniqueKeysWithValues: todos.map { ($0.id, $0) })

    static let todos: [Rotulo] = [
        Rotulo(id: "NDT", en: "Non-diagnostic T abnormalities", pt: "Alterações de T não diagnósticas", sigla: "T n/diag.", tipo: .diagnostico, classe: .sttc,
               resumo: "Mudanças discretas na forma da onda T que não apontam para uma causa específica. Podem aparecer em qualquer derivação e costumam precisar de comparação com exames anteriores.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-Dynamic-T-wave-flattening-due-to-anterior-ischaemia", secao: .comoReconhecer, legenda: "Achatamento da onda T por isquemia anterior", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-Biphasic-T-waves-due-to-ischaemia", secao: .comoReconhecer, legenda: "Onda T bifásica por isquemia", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-T-wave-flattening-in-hypokalaemia", secao: .exemplos, legenda: "Ondas T achatadas na hipocalemia", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
               ]),
        Rotulo(id: "NST_", en: "Non-specific ST changes", pt: "Alterações inespecíficas de ST", sigla: "ST inesp.", tipo: .diagnostico, classe: .sttc,
               resumo: "Desvios pequenos do segmento ST, sem o padrão típico de isquemia ou lesão. Têm muitas causas possíveis, inclusive medicamentos e alterações de repolarização sem doença.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-ECG-Complex-ST-Morphology-1", secao: .comoReconhecer, legenda: "Formas do segmento ST", pagina: URL(string: "https://litfl.com/st-segment-ecg-library/")!, fonte: "The ST Segment"),
                   Figura(asset: "litfl-ST-segment-depression-upsloping-downsloping-horizontal", secao: .comoReconhecer, legenda: "Tipos de infradesnivelamento de ST", pagina: URL(string: "https://litfl.com/st-segment-ecg-library/")!, fonte: "The ST Segment"),
                   Figura(asset: "litfl-ECG-Complex-ST-segment-elevation", secao: .comoReconhecer, legenda: "Formas de supradesnivelamento de ST", pagina: URL(string: "https://litfl.com/st-segment-ecg-library/")!, fonte: "The ST Segment"),
               ]),
        Rotulo(id: "DIG", en: "Digitalis-effect", pt: "Efeito digitálico", sigla: "Digital", tipo: .diagnostico, classe: .sttc,
               resumo: "Infradesnivelamento de ST em \"colher\" (côncavo), com T achatada e QT curto, em quem usa digoxina. Indica uso do remédio, não intoxicação. Mais visível nas derivações com onda R alta.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-T-waves-digoxin-effect", secao: .comoReconhecer, legenda: "ST \"em colher\" (reverse tick) do efeito digitálico", pagina: URL(string: "https://litfl.com/digoxin-effect-ecg-library/")!, fonte: "Digoxin Effect"),
                   Figura(asset: "litfl-Digoxin-effect-1", secao: .exemplos, legenda: "Efeito digitálico", pagina: URL(string: "https://litfl.com/digoxin-effect-ecg-library/")!, fonte: "Digoxin Effect"),
                   Figura(asset: "litfl-Digoxin-effect-Atrial-Fibrillation-2", secao: .exemplos, legenda: "Efeito digitálico com fibrilação atrial", pagina: URL(string: "https://litfl.com/digoxin-effect-ecg-library/")!, fonte: "Digoxin Effect"),
               ]),
        Rotulo(id: "LNGQT", en: "Long QT-interval", pt: "QT longo", sigla: "QT longo", tipo: .diagnostico, classe: .sttc,
               resumo: "Intervalo QT corrigido pela frequência acima do normal (cerca de 450 ms em homens e 460 ms em mulheres). Medido do início do QRS ao fim da onda T, em geral em II ou V5.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-QT-interval-with-u-waves-maximum-T-wave-slope-intersection", secao: .comoReconhecer, legenda: "Como achar o fim da onda T quando há onda U", pagina: URL(string: "https://litfl.com/qt-interval-ecg-library/")!, fonte: "QT Interval"),
                   Figura(asset: "litfl-Congenital-Long-QT-Syndrome-ECG-LQTS-2", secao: .exemplos, legenda: "Síndrome do QT longo congênita", pagina: URL(string: "https://litfl.com/qt-interval-ecg-library/")!, fonte: "QT Interval"),
                   Figura(asset: "litfl-Hypokalaemia-QTc-500-potassium-1-9", secao: .exemplos, legenda: "QT longo por hipocalemia (QTc 500 ms)", pagina: URL(string: "https://litfl.com/qt-interval-ecg-library/")!, fonte: "QT Interval"),
               ]),
        Rotulo(id: "NORM", en: "Normal ECG", pt: "ECG normal", sigla: "Normal", tipo: .diagnostico, classe: .norm,
               resumo: "Laudo sem alterações: ritmo sinusal, intervalos, eixo, voltagens e repolarização dentro do esperado.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-ECG-Normal-sinus-rhythm-strip", secao: .exemplos, legenda: "Ritmo sinusal normal: cada QRS estreito precedido de uma onda P normal", pagina: URL(string: "https://litfl.com/normal-sinus-rhythm-ecg-library/")!, fonte: "Normal Sinus Rhythm"),
               ]),
        Rotulo(id: "IMI", en: "Inferior myocardial infarction", pt: "Infarto inferior", sigla: "IAM inf.", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto da parede inferior do ventrículo esquerdo, como ondas Q patológicas, em II, III e aVF. No PTB-XL inclui infartos antigos.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-Q-waves-with-old-inferior-AMI", secao: .comoReconhecer, legenda: "Ondas Q de um infarto inferior antigo em II, III e aVF", pagina: URL(string: "https://litfl.com/q-wave-ecg-library/")!, fonte: "Q Wave"),
                   Figura(asset: "litfl-ECG-Inferior-AMI-STEMI-3", secao: .exemplos, legenda: "Infarto inferior agudo: supradesnivelamento de ST em II, III e aVF", pagina: URL(string: "https://litfl.com/inferior-stemi-ecg-library/")!, fonte: "Inferior STEMI"),
               ]),
        Rotulo(id: "ASMI", en: "Anteroseptal myocardial infarction", pt: "Infarto anterosseptal", sigla: "IAM AS", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto no septo e na parede anterior, como ondas Q ou perda da onda R, de V1 a V3 ou V4. No PTB-XL inclui infartos antigos.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-Anterior-Q-waves-recent-MI", secao: .comoReconhecer, legenda: "Ondas Q e T invertida nas derivações anteriores após um infarto recente", pagina: URL(string: "https://litfl.com/q-wave-ecg-library/")!, fonte: "Q Wave"),
                   Figura(asset: "litfl-ECG-AMI-anteroseptal-Prolonged-Qtc", secao: .exemplos, legenda: "Infarto anterosseptal (com QT prolongado)", pagina: URL(string: "https://litfl.com/qt-interval-ecg-library/")!, fonte: "QT Interval"),
               ]),
        Rotulo(id: "LVH", en: "Left ventricular hypertrophy", pt: "Hipertrofia ventricular esquerda", sigla: "HVE", tipo: .diagnostico, classe: .hyp,
               resumo: "Parede do ventrículo esquerdo espessada, que aumenta a voltagem do QRS (S alta em V1–V2, R alta em V5–V6 e aVL), às vezes com alteração de ST-T nas mesmas derivações (\"strain\").",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-LVH-V1-V5-diagram", secao: .comoReconhecer, legenda: "Critério de Sokolow-Lyon: S em V1 + R em V5 ≥ 35 mm", pagina: URL(string: "https://litfl.com/left-ventricular-hypertrophy-lvh-ecg-library/")!, fonte: "Left Ventricular Hypertrophy (LVH)"),
                   Figura(asset: "litfl-ECG-LV-Strain-V6", secao: .comoReconhecer, legenda: "Padrão de \"strain\": infra de ST e T invertida nas derivações laterais", pagina: URL(string: "https://litfl.com/left-ventricular-hypertrophy-lvh-ecg-library/")!, fonte: "Left Ventricular Hypertrophy (LVH)"),
                   Figura(asset: "litfl-ECG-Left-ventricular-hypertrophy-LVH-2", secao: .exemplos, legenda: "Hipertrofia ventricular esquerda", pagina: URL(string: "https://litfl.com/left-ventricular-hypertrophy-lvh-ecg-library/")!, fonte: "Left Ventricular Hypertrophy (LVH)"),
               ]),
        Rotulo(id: "LAFB", en: "Left anterior fascicular block", pt: "Bloqueio divisional anterossuperior esquerdo", sigla: "BDAS", tipo: .diagnostico, classe: .cd,
               resumo: "Bloqueio do fascículo anterior do ramo esquerdo. Desvia o eixo para a esquerda (cerca de −45° ou mais), com qR em I e aVL e rS em II, III e aVF. O QRS continua estreito.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-Left-Anterior-Fascicular-Block-LAFB-overview-1", secao: .comoReconhecer, legenda: "qR em I e aVL, rS em II e aVF, com desvio do eixo para a esquerda", pagina: URL(string: "https://litfl.com/left-anterior-fascicular-block-lafb-ecg-library/")!, fonte: "Left Anterior Fascicular Block (LAFB)"),
                   Figura(asset: "litfl-Left-Anterior-Fascicular-Block-LAFB", secao: .exemplos, legenda: "Bloqueio divisional anterossuperior esquerdo", pagina: URL(string: "https://litfl.com/left-anterior-fascicular-block-lafb-ecg-library/")!, fonte: "Left Anterior Fascicular Block (LAFB)"),
               ]),
        Rotulo(id: "ISC_", en: "Non-specific ischemic", pt: "Isquemia inespecífica", sigla: "Isquemia", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações de ST e T sugestivas de falta de oxigênio no músculo cardíaco, sem uma parede definida: infradesnivelamento de ST ou ondas T invertidas.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ST-segment-morphology-in-myocardial-ischaemia", secao: .comoReconhecer, legenda: "Formas do segmento ST na isquemia miocárdica", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
                   Figura(asset: "litfl-ST-segment-depression-upsloping-downsloping-horizontal", secao: .comoReconhecer, legenda: "Tipos de infradesnivelamento de ST", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
                   Figura(asset: "litfl-Ischaemia1-2", secao: .exemplos, legenda: "Isquemia miocárdica", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
                   Figura(asset: "litfl-Lateral-TWI-2", secao: .exemplos, legenda: "T invertida difusa por isquemia, mais evidente nas laterais", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
               ]),
        Rotulo(id: "IRBBB", en: "Incomplete right bundle branch block", pt: "Bloqueio incompleto do ramo direito", sigla: "BIRD", tipo: .diagnostico, classe: .cd,
               resumo: "Padrão rSr' em V1 como no bloqueio de ramo direito, mas com QRS entre 110 e 120 ms. É comum em pessoas saudáveis, sobretudo jovens.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-ECG-Right-Bundle-Branch-Block-RBBB-V1-RSR-Complex", secao: .comoReconhecer, legenda: "Padrão rSR' em V1, como no bloqueio de ramo direito (no incompleto, com QRS < 120 ms)", pagina: URL(string: "https://litfl.com/right-bundle-branch-block-rbbb-ecg-library/")!, fonte: "Right Bundle Branch Block (RBBB)"),
                   Figura(asset: "litfl-ECG-Incomplete-RBBB-Normal-Pediatric-2-year-old", secao: .exemplos, legenda: "BRD incompleto, achado normal numa criança de 2 anos", pagina: URL(string: "https://litfl.com/right-bundle-branch-block-rbbb-ecg-library/")!, fonte: "Right Bundle Branch Block (RBBB)"),
               ]),
        Rotulo(id: "1AVB", en: "First degree AV block", pt: "Bloqueio AV de 1º grau", sigla: "BAV 1º", tipo: .diagnostico, classe: .cd,
               resumo: "Intervalo PR maior que 200 ms (5 quadradinhos), com toda onda P seguida de QRS. Mais fácil de medir na tira de ritmo (II).",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ECG-Rhythm-strip-PR-interval-prolonged-1st-degree-AV-block", secao: .comoReconhecer, legenda: "Intervalo PR prolongado (mais de 200 ms)", pagina: URL(string: "https://litfl.com/first-degree-heart-block-ecg-library/")!, fonte: "First Degree Heart Block"),
                   Figura(asset: "litfl-ECG-Rhythm-strip-PR-interval-prolonged-extreme-1st-degree-AV-block", secao: .comoReconhecer, legenda: "Intervalo PR muito prolongado", pagina: URL(string: "https://litfl.com/first-degree-heart-block-ecg-library/")!, fonte: "First Degree Heart Block"),
                   Figura(asset: "litfl-ECG-1st-degree-AV-block-2", secao: .exemplos, legenda: "Bloqueio AV de 1º grau", pagina: URL(string: "https://litfl.com/first-degree-heart-block-ecg-library/")!, fonte: "First Degree Heart Block"),
               ]),
        Rotulo(id: "IVCD", en: "Non-specific intraventricular conduction disturbance (block)", pt: "Distúrbio de condução intraventricular inespecífico", sigla: "DCIV", tipo: .diagnostico, classe: .cd,
               resumo: "QRS alargado (110 ms ou mais) sem o formato típico de bloqueio de ramo direito ou esquerdo.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-ECG-Strip-QRS-narrow-and-wide", secao: .comoReconhecer, legenda: "QRS estreito e QRS largo no mesmo traçado", pagina: URL(string: "https://litfl.com/qrs-interval-ecg-library/")!, fonte: "QRS Interval"),
               ]),
        Rotulo(id: "ISCAL", en: "Ischemic in anterolateral leads", pt: "Isquemia anterolateral", sigla: "Isq. AL", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações isquêmicas de ST e T nas derivações anteriores e laterais: V3 a V6, I e aVL.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-Dynamic-T-wave-flattening-due-to-anterior-ischaemia", secao: .comoReconhecer, legenda: "Achatamento da onda T por isquemia anterior", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-T-waves-return-to-normal-as-ischaemia-resolves", secao: .comoReconhecer, legenda: "As ondas T voltam ao normal quando a isquemia passa", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-Lateral-TWI-2", secao: .exemplos, legenda: "T invertida difusa por isquemia, mais evidente nas laterais", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
               ]),
        Rotulo(id: "CRBBB", en: "Complete right bundle branch block", pt: "Bloqueio completo do ramo direito", sigla: "BRD", tipo: .diagnostico, classe: .cd,
               resumo: "QRS de 120 ms ou mais, com rSR' (\"orelha de coelho\") em V1–V2 e S larga e arrastada em I e V6. A onda T costuma estar invertida de V1 a V3.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-Right-Bundle-Branch-Block-RBBB-ECG-Strip-LITFL", secao: .comoReconhecer, legenda: "Critérios: rSR' em V1 e S larga em V6", pagina: URL(string: "https://litfl.com/right-bundle-branch-block-rbbb-ecg-library/")!, fonte: "Right Bundle Branch Block (RBBB)"),
                   Figura(asset: "litfl-Sequence-of-conduction-in-RBBB", secao: .comoReconhecer, legenda: "Sequência de ativação dos ventrículos no BRD", pagina: URL(string: "https://litfl.com/right-bundle-branch-block-rbbb-ecg-library/")!, fonte: "Right Bundle Branch Block (RBBB)"),
                   Figura(asset: "litfl-ECG-Right-Bundle-Branch-Block-RBBB-V1-RSR-Complex", secao: .comoReconhecer, legenda: "rSR' (\"M\") em V1", pagina: URL(string: "https://litfl.com/right-bundle-branch-block-rbbb-ecg-library/")!, fonte: "Right Bundle Branch Block (RBBB)"),
                   Figura(asset: "litfl-ECG-Right-Bundle-Branch-Block-RBBB-Lead-I-wide-S", secao: .comoReconhecer, legenda: "Onda S larga e arrastada em I", pagina: URL(string: "https://litfl.com/right-bundle-branch-block-rbbb-ecg-library/")!, fonte: "Right Bundle Branch Block (RBBB)"),
                   Figura(asset: "litfl-ECG-Right-Bundle-Branch-Block-RBBB-T-wave-inversion", secao: .comoReconhecer, legenda: "T invertida de V1 a V3, esperada no BRD", pagina: URL(string: "https://litfl.com/right-bundle-branch-block-rbbb-ecg-library/")!, fonte: "Right Bundle Branch Block (RBBB)"),
                   Figura(asset: "litfl-ECG-Right-Bundle-Branch-Block-RBBB-3", secao: .exemplos, legenda: "Bloqueio completo do ramo direito", pagina: URL(string: "https://litfl.com/right-bundle-branch-block-rbbb-ecg-library/")!, fonte: "Right Bundle Branch Block (RBBB)"),
               ]),
        Rotulo(id: "CLBBB", en: "Complete left bundle branch block", pt: "Bloqueio completo do ramo esquerdo", sigla: "BRE", tipo: .diagnostico, classe: .cd,
               resumo: "QRS de 120 ms ou mais, com R larga e entalhada em I, aVL, V5 e V6 e QS ou rS profundo em V1. ST e T vão no sentido oposto ao QRS.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-Left-Bundle-Branch-Block-LBBB-ECG-Strip-LITFL", secao: .comoReconhecer, legenda: "Critérios: S dominante em V1 e R larga e entalhada em V6", pagina: URL(string: "https://litfl.com/left-bundle-branch-block-lbbb-ecg-library/")!, fonte: "Left Bundle Branch Block (LBBB)"),
                   Figura(asset: "litfl-Sequence-of-conduction-in-LBBB", secao: .comoReconhecer, legenda: "Sequência de ativação dos ventrículos no BRE", pagina: URL(string: "https://litfl.com/left-bundle-branch-block-lbbb-ecg-library/")!, fonte: "Left Bundle Branch Block (LBBB)"),
                   Figura(asset: "litfl-ECG-LBBB-changes-in-precordial-leads", secao: .comoReconhecer, legenda: "rS em V1 e R entalhada nas derivações laterais", pagina: URL(string: "https://litfl.com/left-bundle-branch-block-lbbb-ecg-library/")!, fonte: "Left Bundle Branch Block (LBBB)"),
                   Figura(asset: "litfl-LBBB-QRS-morphology-M-shaped", secao: .comoReconhecer, legenda: "QRS em \"M\" nas derivações laterais", pagina: URL(string: "https://litfl.com/left-bundle-branch-block-lbbb-ecg-library/")!, fonte: "Left Bundle Branch Block (LBBB)"),
                   Figura(asset: "litfl-Left-bundle-branch-block-LBBB-4", secao: .exemplos, legenda: "Bloqueio completo do ramo esquerdo", pagina: URL(string: "https://litfl.com/left-bundle-branch-block-lbbb-ecg-library/")!, fonte: "Left Bundle Branch Block (LBBB)"),
                   Figura(asset: "litfl-ECG-LBBB-AF-3", secao: .exemplos, legenda: "BRE com fibrilação atrial: ST e T no sentido oposto ao QRS", pagina: URL(string: "https://litfl.com/left-bundle-branch-block-lbbb-ecg-library/")!, fonte: "Left Bundle Branch Block (LBBB)"),
               ]),
        Rotulo(id: "ILMI", en: "Inferolateral myocardial infarction", pt: "Infarto inferolateral", sigla: "IAM IL", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto nas paredes inferior e lateral: II, III, aVF e V5–V6 (às vezes I e aVL).",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-ECG-Inferolateral-STEMI-proximal-circumflex-artery-occlusion", secao: .exemplos, legenda: "Infarto inferolateral agudo", pagina: URL(string: "https://litfl.com/lateral-stemi-ecg-library/")!, fonte: "Lateral STEMI ECG changes"),
                   Figura(asset: "litfl-ECG-Recent-inferolateral-STEMI", secao: .exemplos, legenda: "Infarto inferolateral recente", pagina: URL(string: "https://litfl.com/inferior-stemi-ecg-library/")!, fonte: "Inferior STEMI"),
               ]),
        Rotulo(id: "LAO/LAE", en: "Left atrial overload/enlargement", pt: "Sobrecarga atrial esquerda", sigla: "SAE", tipo: .diagnostico, classe: .hyp,
               resumo: "Átrio esquerdo aumentado: onda P larga (120 ms ou mais) e entalhada em II (\"P mitrale\") e porção negativa profunda da P em V1.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-P-wave-morphology-LAE-Wagner-2007", secao: .comoReconhecer, legenda: "Forma da onda P na sobrecarga atrial esquerda", pagina: URL(string: "https://litfl.com/left-atrial-enlargement-ecg-library/")!, fonte: "Left Atrial Enlargement"),
                   Figura(asset: "litfl-ECG-strip-bifid-P-wave-p-mitrale", secao: .comoReconhecer, legenda: "Onda P bífida em II (\"P mitrale\")", pagina: URL(string: "https://litfl.com/left-atrial-enlargement-ecg-library/")!, fonte: "Left Atrial Enlargement"),
                   Figura(asset: "litfl-P-wave-terminal-portion", secao: .comoReconhecer, legenda: "Porção terminal da P com mais de 40 ms em V1", pagina: URL(string: "https://litfl.com/left-atrial-enlargement-ecg-library/")!, fonte: "Left Atrial Enlargement"),
                   Figura(asset: "litfl-P-waves-with-terminal-portion-1mm-deep-in-V1", secao: .comoReconhecer, legenda: "Porção terminal da P com mais de 1 mm de profundidade em V1", pagina: URL(string: "https://litfl.com/left-atrial-enlargement-ecg-library/")!, fonte: "Left Atrial Enlargement"),
               ]),
        Rotulo(id: "AMI", en: "Anterior myocardial infarction", pt: "Infarto anterior", sigla: "IAM ant.", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto da parede anterior, como ondas Q ou perda da onda R, de V2 a V4. No PTB-XL inclui infartos antigos.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-Anterior-Q-waves-recent-MI", secao: .comoReconhecer, legenda: "Ondas Q nas derivações anteriores após um infarto recente", pagina: URL(string: "https://litfl.com/q-wave-ecg-library/")!, fonte: "Q Wave"),
               ]),
        Rotulo(id: "ALMI", en: "Anterolateral myocardial infarction", pt: "Infarto anterolateral", sigla: "IAM AL", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto nas paredes anterior e lateral: V3 a V6, I e aVL.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-ECG-Anterolateral-STEMI-1", secao: .exemplos, legenda: "Infarto anterolateral", pagina: URL(string: "https://litfl.com/lateral-stemi-ecg-library/")!, fonte: "Lateral STEMI ECG changes"),
                   Figura(asset: "litfl-ECG-Anterolateral-STEMI-Hyperacute", secao: .exemplos, legenda: "Infarto anterolateral hiperagudo", pagina: URL(string: "https://litfl.com/lateral-stemi-ecg-library/")!, fonte: "Lateral STEMI ECG changes"),
               ]),
        Rotulo(id: "ISCIN", en: "Ischemic in inferior leads", pt: "Isquemia inferior", sigla: "Isq. inf.", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações isquêmicas de ST e T nas derivações inferiores: II, III e aVF.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-Inferior-T-wave-inversion-due-to-acute-ischaemia", secao: .comoReconhecer, legenda: "T invertida em II, III e aVF por isquemia aguda", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
               ]),
        Rotulo(id: "INJAS", en: "Subendocardial injury in anteroseptal leads", pt: "Lesão subendocárdica anterosseptal", sigla: "Lesão AS", tipo: .diagnostico, classe: .mi,
               resumo: "Infradesnivelamento de ST horizontal ou descendente de V1 a V3 ou V4, sinal de sofrimento da camada interna do músculo.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-ST-segment-depression-upsloping-downsloping-horizontal", secao: .comoReconhecer, legenda: "Tipos de infradesnivelamento de ST: ascendente, descendente e horizontal", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
                   Figura(asset: "litfl-nstemi2", secao: .exemplos, legenda: "Infradesnivelamento de ST num infarto sem supra (NSTEMI)", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
                   Figura(asset: "litfl-LMCA-2", secao: .exemplos, legenda: "Isquemia subendocárdica difusa por oclusão do tronco da coronária esquerda", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
               ]),
        Rotulo(id: "LMI", en: "Lateral myocardial infarction", pt: "Infarto lateral", sigla: "IAM lat.", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto da parede lateral, como ondas Q, em I, aVL, V5 e V6.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-Lateral-Q-waves-with-STEMI", secao: .comoReconhecer, legenda: "Ondas Q nas derivações laterais", pagina: URL(string: "https://litfl.com/q-wave-ecg-library/")!, fonte: "Q Wave"),
                   Figura(asset: "litfl-ECG-Completed-high-lateral-AMI", secao: .exemplos, legenda: "Infarto lateral alto já completado", pagina: URL(string: "https://litfl.com/lateral-stemi-ecg-library/")!, fonte: "Lateral STEMI ECG changes"),
                   Figura(asset: "litfl-ECG-Lateral-STEMI-1st-diagonal", secao: .exemplos, legenda: "Infarto lateral agudo", pagina: URL(string: "https://litfl.com/lateral-stemi-ecg-library/")!, fonte: "Lateral STEMI ECG changes"),
               ]),
        Rotulo(id: "ISCIL", en: "Ischemic in inferolateral leads", pt: "Isquemia inferolateral", sigla: "Isq. IL", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações isquêmicas de ST e T em II, III, aVF e V5–V6.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-Inferior-T-wave-inversion-due-to-acute-ischaemia", secao: .comoReconhecer, legenda: "T invertida em II, III e aVF por isquemia aguda", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-lateral-wall-ischemia-I-avl1-590x187", secao: .comoReconhecer, legenda: "T invertida em I e aVL por isquemia aguda", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-Ischaemia1-2", secao: .exemplos, legenda: "Isquemia miocárdica", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
               ]),
        Rotulo(id: "LPFB", en: "Left posterior fascicular block", pt: "Bloqueio divisional posteroinferior esquerdo", sigla: "BDPI", tipo: .diagnostico, classe: .cd,
               resumo: "Bloqueio do fascículo posterior do ramo esquerdo. Desvia o eixo para a direita (cerca de +90° a +180°), com rS em I e aVL e qR em II, III e aVF, sem outra causa para o desvio.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-Left-Posterior-Fascicular-Block-LPFB-overview-1", secao: .comoReconhecer, legenda: "Critérios do bloqueio divisional posteroinferior", pagina: URL(string: "https://litfl.com/left-posterior-fascicular-block-lpfb-ecg-library/")!, fonte: "Left Posterior Fascicular Block (LPFB)"),
                   Figura(asset: "litfl-Left-Posterior-Fascicular-Block-LPFB-lqR-rS-complexes", secao: .comoReconhecer, legenda: "rS em I e aVL, qR em II, III e aVF", pagina: URL(string: "https://litfl.com/left-posterior-fascicular-block-lpfb-ecg-library/")!, fonte: "Left Posterior Fascicular Block (LPFB)"),
                   Figura(asset: "litfl-Left-Posterior-Fascicular-Block-LPFB-Right-axis-deviation", secao: .comoReconhecer, legenda: "Desvio do eixo para a direita", pagina: URL(string: "https://litfl.com/left-posterior-fascicular-block-lpfb-ecg-library/")!, fonte: "Left Posterior Fascicular Block (LPFB)"),
                   Figura(asset: "litfl-Left-Posterior-Fascicular-Block-LPFB", secao: .exemplos, legenda: "Bloqueio divisional posteroinferior esquerdo", pagina: URL(string: "https://litfl.com/left-posterior-fascicular-block-lpfb-ecg-library/")!, fonte: "Left Posterior Fascicular Block (LPFB)"),
               ]),
        Rotulo(id: "ISCAS", en: "Ischemic in anteroseptal leads", pt: "Isquemia anterosseptal", sigla: "Isq. AS", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações isquêmicas de ST e T de V1 a V3 ou V4.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-Wellens-Pattern-A-Type-1-T-wave", secao: .comoReconhecer, legenda: "Padrão de Wellens tipo A: T profundamente invertida em V2–V3", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
                   Figura(asset: "litfl-Wellens-Pattern-B-Type-2-T-wave", secao: .comoReconhecer, legenda: "Padrão de Wellens tipo B: T bifásica em V2–V3", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
               ]),
        Rotulo(id: "INJAL", en: "Subendocardial injury in anterolateral leads", pt: "Lesão subendocárdica anterolateral", sigla: "Lesão AL", tipo: .diagnostico, classe: .mi,
               resumo: "Infradesnivelamento de ST horizontal ou descendente de V3 a V6, I e aVL.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-ST-segment-depression-upsloping-downsloping-horizontal", secao: .comoReconhecer, legenda: "Tipos de infradesnivelamento de ST: ascendente, descendente e horizontal", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
                   Figura(asset: "litfl-nstemi2", secao: .exemplos, legenda: "Infradesnivelamento de ST num infarto sem supra (NSTEMI)", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
                   Figura(asset: "litfl-LMCA-2", secao: .exemplos, legenda: "Isquemia subendocárdica difusa por oclusão do tronco da coronária esquerda", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
               ]),
        Rotulo(id: "ISCLA", en: "Ischemic in lateral leads", pt: "Isquemia lateral", sigla: "Isq. lat.", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações isquêmicas de ST e T em I, aVL, V5 e V6.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-lateral-wall-ischemia-I-avl1-590x187", secao: .comoReconhecer, legenda: "T invertida em I e aVL por isquemia aguda", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-Lateral-TWI-2", secao: .exemplos, legenda: "T invertida difusa por isquemia, mais evidente nas laterais", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
               ]),
        Rotulo(id: "RVH", en: "Right ventricular hypertrophy", pt: "Hipertrofia ventricular direita", sigla: "HVD", tipo: .diagnostico, classe: .hyp,
               resumo: "Parede do ventrículo direito espessada: eixo desviado para a direita, R dominante em V1 e S profunda em V5–V6, às vezes com alteração de ST-T de V1 a V3.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-Right-ventricular-hypertrophy-with-T-wave-inversion", secao: .comoReconhecer, legenda: "T invertida nas derivações direitas na HVD", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-ECG-Right-ventroicular-hypertrophy-RVH-2", secao: .exemplos, legenda: "Hipertrofia ventricular direita", pagina: URL(string: "https://litfl.com/right-ventricular-hypertrophy-rvh-ecg-library/")!, fonte: "Right Ventricular Hypertrophy (RVH)"),
                   Figura(asset: "litfl-ECGH-RVH-Right-ventricular-hypertropy-RV-Strain", secao: .exemplos, legenda: "HVD com padrão de \"strain\"", pagina: URL(string: "https://litfl.com/right-ventricular-hypertrophy-rvh-ecg-library/")!, fonte: "Right Ventricular Hypertrophy (RVH)"),
               ]),
        Rotulo(id: "ANEUR", en: "ST-T changes compatible with ventricular aneurysm", pt: "Aneurisma ventricular", sigla: "Aneurisma", tipo: .diagnostico, classe: .sttc,
               resumo: "Supradesnivelamento de ST persistente com ondas Q, semanas após um infarto, na região da parede afinada (em geral de V1 a V4).",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ECG-Ventricular-Aneurysm", secao: .exemplos, legenda: "Aneurisma ventricular anterior: supra de ST persistente com ondas Q", pagina: URL(string: "https://litfl.com/left-ventricular-aneursym-ecg-library/")!, fonte: "Left Ventricular Aneurysm"),
                   Figura(asset: "litfl-Inferior-Left-Ventricular-Aneurysm-2", secao: .exemplos, legenda: "Aneurisma ventricular inferior", pagina: URL(string: "https://litfl.com/left-ventricular-aneursym-ecg-library/")!, fonte: "Left Ventricular Aneurysm"),
               ]),
        Rotulo(id: "RAO/RAE", en: "Right atrial overload/enlargement", pt: "Sobrecarga atrial direita", sigla: "SAD", tipo: .diagnostico, classe: .hyp,
               resumo: "Átrio direito aumentado: onda P alta e pontiaguda (mais de 2,5 mm) em II, III e aVF (\"P pulmonale\").",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-P-wave-morphology-RAE-Wagner-2007", secao: .comoReconhecer, legenda: "Forma da onda P na sobrecarga atrial direita", pagina: URL(string: "https://litfl.com/right-atrial-enlargement-ecg-library/")!, fonte: "Right Atrial Enlargement"),
                   Figura(asset: "litfl-P-pulmonale-Right-atrial-hypertrophy-in-V1-V2", secao: .comoReconhecer, legenda: "P alta e pontiaguda em V1–V2", pagina: URL(string: "https://litfl.com/right-atrial-enlargement-ecg-library/")!, fonte: "Right Atrial Enlargement"),
                   Figura(asset: "litfl-ECG-Peaked-P-waves-P-pulmonale-RAH", secao: .exemplos, legenda: "Ondas P apiculadas (\"P pulmonale\")", pagina: URL(string: "https://litfl.com/right-atrial-enlargement-ecg-library/")!, fonte: "Right Atrial Enlargement"),
               ]),
        Rotulo(id: "EL", en: "Electrolytic disturbance or drug (former EDIS)", pt: "Distúrbio eletrolítico ou efeito de medicamento", sigla: "Eletrólito", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações causadas por potássio, cálcio ou magnésio fora do normal, ou por remédios. Exemplo: T apiculada no potássio alto e onda U no potássio baixo.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-ECG-Peaked-T-waves-hyperkalemia", secao: .comoReconhecer, legenda: "T alta, estreita e simétrica na hipercalemia", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-Prominent-U-waves-due-to-severe-hypokalaemia", secao: .comoReconhecer, legenda: "Ondas U proeminentes na hipocalemia grave", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-ECG-Hyperkalaemia-peaked-T-waves-serum-potassium-7-0", secao: .exemplos, legenda: "Hipercalemia com T apiculada (potássio 7,0)", pagina: URL(string: "https://litfl.com/hyperkalaemia-ecg-library/")!, fonte: "Hyperkalaemia ECG changes"),
                   Figura(asset: "litfl-Hypocalcaemia-peolonged-QTc", secao: .exemplos, legenda: "QT longo na hipocalcemia", pagina: URL(string: "https://litfl.com/qt-interval-ecg-library/")!, fonte: "QT Interval"),
               ]),
        Rotulo(id: "WPW", en: "Wolf-Parkinson-White syndrome", pt: "Síndrome de Wolff-Parkinson-White", sigla: "WPW", tipo: .diagnostico, classe: .cd,
               resumo: "Pré-excitação por uma via elétrica extra: PR curto (menos de 120 ms), onda delta no início do QRS e QRS alargado. Visível em várias derivações.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-WPW-in-SR", secao: .comoReconhecer, legenda: "Condução normal (à esquerda) e WPW (à direita)", pagina: URL(string: "https://litfl.com/pre-excitation-syndromes-ecg-library/")!, fonte: "Pre-excitation syndromes"),
                   Figura(asset: "litfl-WPW-Delta-wave-preexcitation", secao: .comoReconhecer, legenda: "Onda delta: o ventrículo começa a ser ativado pela via acessória", pagina: URL(string: "https://litfl.com/pre-excitation-syndromes-ecg-library/")!, fonte: "Pre-excitation syndromes"),
                   Figura(asset: "litfl-Type-A-WPW-ECG-3", secao: .exemplos, legenda: "WPW tipo A", pagina: URL(string: "https://litfl.com/pre-excitation-syndromes-ecg-library/")!, fonte: "Pre-excitation syndromes"),
                   Figura(asset: "litfl-WPW-Type-B-ECG-3", secao: .exemplos, legenda: "WPW tipo B", pagina: URL(string: "https://litfl.com/pre-excitation-syndromes-ecg-library/")!, fonte: "Pre-excitation syndromes"),
               ]),
        Rotulo(id: "ILBBB", en: "Incomplete left bundle branch block", pt: "Bloqueio incompleto do ramo esquerdo", sigla: "BIRE", tipo: .diagnostico, classe: .cd,
               resumo: "Padrão parecido com o bloqueio de ramo esquerdo, com QRS entre 110 e 120 ms e perda da onda q em I, V5 e V6.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ECG-Incomplete-LBBB-1", secao: .exemplos, legenda: "Bloqueio incompleto do ramo esquerdo", pagina: URL(string: "https://litfl.com/left-bundle-branch-block-lbbb-ecg-library/")!, fonte: "Left Bundle Branch Block (LBBB)"),
               ]),
        Rotulo(id: "IPLMI", en: "Inferoposterolateral myocardial infarction", pt: "Infarto inferoposterolateral", sigla: "IAM IPL", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto nas paredes inferior, posterior e lateral: II, III, aVF, V5–V6 e R alta em V1–V2.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ECG-inferoposterolateral", secao: .exemplos, legenda: "Infarto inferoposterolateral", pagina: URL(string: "https://litfl.com/lateral-stemi-ecg-library/")!, fonte: "Lateral STEMI ECG changes"),
                   Figura(asset: "litfl-ECG-Posterior-AMI-2", secao: .exemplos, legenda: "Infarto posterior", pagina: URL(string: "https://litfl.com/posterior-myocardial-infarction-ecg-library/")!, fonte: "Posterior Myocardial Infarction"),
               ]),
        Rotulo(id: "ISCAN", en: "Ischemic in anterior leads", pt: "Isquemia anterior", sigla: "Isq. ant.", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações isquêmicas de ST e T de V2 a V4.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-Wellens-Pattern-A-Type-1-T-wave", secao: .comoReconhecer, legenda: "Padrão de Wellens tipo A: T profundamente invertida em V2–V3", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
                   Figura(asset: "litfl-Dynamic-T-wave-flattening-due-to-anterior-ischaemia", secao: .comoReconhecer, legenda: "Achatamento da onda T por isquemia anterior", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
               ]),
        Rotulo(id: "IPMI", en: "Inferoposterior myocardial infarction", pt: "Infarto inferoposterior", sigla: "IAM IP", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto nas paredes inferior e posterior: ondas Q em II, III e aVF com R alta em V1–V2.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-Q-waves-with-old-inferior-AMI", secao: .comoReconhecer, legenda: "Ondas Q inferiores em II, III e aVF", pagina: URL(string: "https://litfl.com/q-wave-ecg-library/")!, fonte: "Q Wave"),
                   Figura(asset: "litfl-ECG-posterior-infarction-in-V2", secao: .comoReconhecer, legenda: "Aspecto típico do infarto posterior em V2", pagina: URL(string: "https://litfl.com/posterior-myocardial-infarction-ecg-library/")!, fonte: "Posterior Myocardial Infarction"),
                   Figura(asset: "litfl-ECG-Posterior-AMI-2", secao: .exemplos, legenda: "Infarto posterior", pagina: URL(string: "https://litfl.com/posterior-myocardial-infarction-ecg-library/")!, fonte: "Posterior Myocardial Infarction"),
               ]),
        Rotulo(id: "SEHYP", en: "Septal hypertrophy", pt: "Hipertrofia septal", sigla: "Hip. septal", tipo: .diagnostico, classe: .hyp,
               resumo: "Septo interventricular espessado, como na cardiomiopatia hipertrófica: ondas q profundas e estreitas em I, aVL e V5–V6.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-HCM-ECG", secao: .comoReconhecer, legenda: "Cardiomiopatia hipertrófica clássica, com hipertrofia do septo", pagina: URL(string: "https://litfl.com/hypertrophic-cardiomyopathy-hcm-ecg-library/")!, fonte: "Hypertrophic Cardiomyopathy (HCM)"),
                   Figura(asset: "litfl-HCM-asymmetrical-septal-hypertrophy-ECG", secao: .exemplos, legenda: "Hipertrofia septal assimétrica", pagina: URL(string: "https://litfl.com/hypertrophic-cardiomyopathy-hcm-ecg-library/")!, fonte: "Hypertrophic Cardiomyopathy (HCM)"),
                   Figura(asset: "litfl-HCM-pattern-with-asymmetrical-septal-hypertrophy", secao: .exemplos, legenda: "Padrão de hipertrofia septal assimétrica", pagina: URL(string: "https://litfl.com/hypertrophic-cardiomyopathy-hcm-ecg-library/")!, fonte: "Hypertrophic Cardiomyopathy (HCM)"),
               ]),
        Rotulo(id: "INJIN", en: "Subendocardial injury in inferior leads", pt: "Lesão subendocárdica inferior", sigla: "Lesão inf.", tipo: .diagnostico, classe: .mi,
               resumo: "Infradesnivelamento de ST horizontal ou descendente em II, III e aVF.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-ST-segment-depression-upsloping-downsloping-horizontal", secao: .comoReconhecer, legenda: "Tipos de infradesnivelamento de ST: ascendente, descendente e horizontal", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
                   Figura(asset: "litfl-nstemi2", secao: .exemplos, legenda: "Infradesnivelamento de ST num infarto sem supra (NSTEMI)", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
                   Figura(asset: "litfl-LMCA-2", secao: .exemplos, legenda: "Isquemia subendocárdica difusa por oclusão do tronco da coronária esquerda", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
               ]),
        Rotulo(id: "INJLA", en: "Subendocardial injury in lateral leads", pt: "Lesão subendocárdica lateral", sigla: "Lesão lat.", tipo: .diagnostico, classe: .mi,
               resumo: "Infradesnivelamento de ST horizontal ou descendente em I, aVL, V5 e V6.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-ST-segment-depression-upsloping-downsloping-horizontal", secao: .comoReconhecer, legenda: "Tipos de infradesnivelamento de ST: ascendente, descendente e horizontal", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
                   Figura(asset: "litfl-nstemi2", secao: .exemplos, legenda: "Infradesnivelamento de ST num infarto sem supra (NSTEMI)", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
                   Figura(asset: "litfl-LMCA-2", secao: .exemplos, legenda: "Isquemia subendocárdica difusa por oclusão do tronco da coronária esquerda", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
               ]),
        Rotulo(id: "PMI", en: "Posterior myocardial infarction", pt: "Infarto posterior", sigla: "IAM post.", tipo: .diagnostico, classe: .mi,
               resumo: "Infarto da parede posterior, que aparece \"espelhado\" em V1–V3: R alta e larga, infradesnivelamento de ST e T positiva.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ECG-posterior-infarction-in-V2", secao: .comoReconhecer, legenda: "Aspecto típico do infarto posterior em V2: R alta e infra de ST", pagina: URL(string: "https://litfl.com/posterior-myocardial-infarction-ecg-library/")!, fonte: "Posterior Myocardial Infarction"),
                   Figura(asset: "litfl-ECG-Posterior-AMI-flip-image-V2", secao: .comoReconhecer, legenda: "V2 invertido: o \"espelho\" mostra o supra de ST da parede posterior", pagina: URL(string: "https://litfl.com/posterior-myocardial-infarction-ecg-library/")!, fonte: "Posterior Myocardial Infarction"),
                   Figura(asset: "litfl-ECG-Posterior-AMI-2", secao: .exemplos, legenda: "Infarto posterior", pagina: URL(string: "https://litfl.com/posterior-myocardial-infarction-ecg-library/")!, fonte: "Posterior Myocardial Infarction"),
                   Figura(asset: "litfl-ECG-Posterior-AMI-1b-V789", secao: .exemplos, legenda: "O mesmo caso com as derivações posteriores V7–V9", pagina: URL(string: "https://litfl.com/posterior-myocardial-infarction-ecg-library/")!, fonte: "Posterior Myocardial Infarction"),
               ]),
        Rotulo(id: "3AVB", en: "Third degree AV block", pt: "Bloqueio AV de 3º grau (total)", sigla: "BAVT", tipo: .diagnostico, classe: .cd,
               resumo: "Nenhum impulso dos átrios chega aos ventrículos: ondas P e QRS seguem ritmos independentes, com frequência ventricular baixa. Mais fácil de ver na tira de ritmo.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-3rd-degree-heart-block", secao: .comoReconhecer, legenda: "Dissociação AV: ondas P e QRS em ritmos independentes", pagina: URL(string: "https://litfl.com/av-block-3rd-degree-complete-heart-block/")!, fonte: "AV block: 3rd degree (complete heart block)"),
                   Figura(asset: "litfl-ECG-Complete-heart-block-CHB", secao: .exemplos, legenda: "Bloqueio AV total", pagina: URL(string: "https://litfl.com/av-block-3rd-degree-complete-heart-block/")!, fonte: "AV block: 3rd degree (complete heart block)"),
                   Figura(asset: "litfl-ECG-Strip-II-CHB-Complete-heart-block", secao: .exemplos, legenda: "Bloqueio AV total na tira de ritmo (II)", pagina: URL(string: "https://litfl.com/av-block-3rd-degree-complete-heart-block/")!, fonte: "AV block: 3rd degree (complete heart block)"),
               ]),
        Rotulo(id: "INJIL", en: "Subendocardial injury in inferolateral leads", pt: "Lesão subendocárdica inferolateral", sigla: "Lesão IL", tipo: .diagnostico, classe: .mi,
               resumo: "Infradesnivelamento de ST horizontal ou descendente em II, III, aVF e V5–V6.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-ST-segment-depression-upsloping-downsloping-horizontal", secao: .comoReconhecer, legenda: "Tipos de infradesnivelamento de ST: ascendente, descendente e horizontal", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
                   Figura(asset: "litfl-nstemi2", secao: .exemplos, legenda: "Infradesnivelamento de ST num infarto sem supra (NSTEMI)", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
                   Figura(asset: "litfl-LMCA-2", secao: .exemplos, legenda: "Isquemia subendocárdica difusa por oclusão do tronco da coronária esquerda", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, fonte: "Myocardial Ischaemia"),
               ]),
        Rotulo(id: "2AVB", en: "Second degree AV block", pt: "Bloqueio AV de 2º grau", sigla: "BAV 2º", tipo: .diagnostico, classe: .cd,
               resumo: "Algumas ondas P não são seguidas de QRS. No tipo I (Wenckebach) o PR aumenta até um batimento falhar; no tipo II o PR é fixo e a falha é súbita. Mais fácil de ver na tira de ritmo.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ECG-Wenckebach-Phenomenon", secao: .comoReconhecer, legenda: "Tipo I (Wenckebach): o PR aumenta até um QRS falhar", pagina: URL(string: "https://litfl.com/second-degree-atrioventricular-block/")!, fonte: "Second-degree Atrioventricular block"),
                   Figura(asset: "litfl-Mobitz-Type-II", secao: .comoReconhecer, legenda: "Tipo II (Mobitz II): PR fixo e falha súbita de um QRS", pagina: URL(string: "https://litfl.com/second-degree-atrioventricular-block/")!, fonte: "Second-degree Atrioventricular block"),
               ]),
        Rotulo(id: "ABQRS", en: "Abnormal QRS", pt: "QRS anormal", sigla: "QRS anormal", tipo: .forma, classe: nil,
               resumo: "Forma do QRS fora do padrão, sem um diagnóstico específico (por exemplo, entalhes ou progressão anormal da onda R).",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-ECG-Strip-QRS-narrow-and-wide", secao: .comoReconhecer, legenda: "QRS estreito e QRS largo no mesmo traçado", pagina: URL(string: "https://litfl.com/qrs-interval-ecg-library/")!, fonte: "QRS Interval"),
               ]),
        Rotulo(id: "PVC", en: "Ventricular premature complex", pt: "Extrassístole ventricular", sigla: "ESV", tipo: .forma, classe: nil,
               resumo: "Batimento precoce que nasce no ventrículo: QRS largo e diferente dos demais, sem onda P antes, em geral seguido de uma pausa.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ECG-Premature-Ventricular-Complex-PVC-Bigeminy", secao: .exemplos, legenda: "Extrassístoles ventriculares em bigeminismo: QRS largo, sem P antes", pagina: URL(string: "https://litfl.com/premature-ventricular-complex-pvc-ecg-library/")!, fonte: "Premature Ventricular Complex (PVC)"),
               ]),
        Rotulo(id: "STD_", en: "Non-specific ST depression", pt: "Infradesnivelamento de ST inespecífico", sigla: "Infra ST", tipo: .forma, classe: nil,
               resumo: "Segmento ST abaixo da linha de base, sem um padrão que defina a causa.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ST-segment-depression-upsloping-downsloping-horizontal", secao: .comoReconhecer, legenda: "Tipos de infradesnivelamento de ST", pagina: URL(string: "https://litfl.com/st-segment-ecg-library/")!, fonte: "The ST Segment"),
                   Figura(asset: "litfl-ECG-Complex-ST-Morphology-1", secao: .comoReconhecer, legenda: "Formas do segmento ST", pagina: URL(string: "https://litfl.com/st-segment-ecg-library/")!, fonte: "The ST Segment"),
                   Figura(asset: "litfl-ECG-left-main-coronary-artery-occlusion-LMCA", secao: .exemplos, legenda: "Infra de ST difuso com supra em aVR (oclusão do tronco da coronária esquerda)", pagina: URL(string: "https://litfl.com/st-segment-ecg-library/")!, fonte: "The ST Segment"),
               ]),
        Rotulo(id: "VCLVH", en: "Voltage criteria (QRS) for left ventricular hypertrophy", pt: "Critério de voltagem para HVE", sigla: "Volt. HVE", tipo: .forma, classe: nil,
               resumo: "QRS com amplitude acima dos limites de hipertrofia ventricular esquerda (por exemplo, S em V1 + R em V5 ou V6 acima de 35 mm), sem outros sinais de hipertrofia.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-LVH-V1-V5-diagram", secao: .comoReconhecer, legenda: "Critério de Sokolow-Lyon: S em V1 + R em V5 ≥ 35 mm", pagina: URL(string: "https://litfl.com/left-ventricular-hypertrophy-lvh-ecg-library/")!, fonte: "Left Ventricular Hypertrophy (LVH)"),
                   Figura(asset: "litfl-ECG-Left-ventricular-hypertrophy-LVH-2", secao: .exemplos, legenda: "Hipertrofia ventricular esquerda", pagina: URL(string: "https://litfl.com/left-ventricular-hypertrophy-lvh-ecg-library/")!, fonte: "Left Ventricular Hypertrophy (LVH)"),
               ]),
        Rotulo(id: "QWAVE", en: "Q waves present", pt: "Ondas Q presentes", sigla: "Onda Q", tipo: .forma, classe: nil,
               resumo: "Ondas Q largas (40 ms ou mais) ou profundas, que podem indicar infarto antigo. Q pequenas em I, aVL e V5–V6 são normais.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-Normal-Q-wave-in-V6", secao: .comoReconhecer, legenda: "Onda q pequena e normal em V6", pagina: URL(string: "https://litfl.com/q-wave-ecg-library/")!, fonte: "Q Wave"),
                   Figura(asset: "litfl-Q-waves-with-old-inferior-AMI", secao: .comoReconhecer, legenda: "Ondas Q de um infarto inferior antigo", pagina: URL(string: "https://litfl.com/q-wave-ecg-library/")!, fonte: "Q Wave"),
                   Figura(asset: "litfl-Lateral-Q-waves-with-STEMI", secao: .comoReconhecer, legenda: "Ondas Q laterais num infarto agudo", pagina: URL(string: "https://litfl.com/q-wave-ecg-library/")!, fonte: "Q Wave"),
                   Figura(asset: "litfl-Anterior-Q-waves-recent-MI", secao: .comoReconhecer, legenda: "Ondas Q anteriores após um infarto recente", pagina: URL(string: "https://litfl.com/q-wave-ecg-library/")!, fonte: "Q Wave"),
               ]),
        Rotulo(id: "LOWT", en: "Low amplitude T-waves", pt: "Ondas T de baixa amplitude", sigla: "T baixa", tipo: .forma, classe: nil,
               resumo: "Ondas T achatadas, com amplitude menor que o esperado para o QRS da mesma derivação.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-T-wave-flattening-in-hypokalaemia", secao: .exemplos, legenda: "Ondas T achatadas na hipocalemia", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-Dynamic-T-wave-flattening-due-to-anterior-ischaemia", secao: .comoReconhecer, legenda: "Achatamento da onda T por isquemia anterior", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
               ]),
        Rotulo(id: "NT_", en: "Non-specific T-wave changes", pt: "Alterações inespecíficas da onda T", sigla: "T inesp.", tipo: .forma, classe: nil,
               resumo: "Ondas T achatadas, bifásicas ou levemente invertidas, sem um padrão que defina a causa.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-Dynamic-T-wave-flattening-due-to-anterior-ischaemia", secao: .comoReconhecer, legenda: "Achatamento da onda T por isquemia anterior", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-Biphasic-T-waves-due-to-ischaemia", secao: .comoReconhecer, legenda: "Onda T bifásica por isquemia", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-T-wave-flattening-in-hypokalaemia", secao: .exemplos, legenda: "Ondas T achatadas na hipocalemia", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
               ]),
        Rotulo(id: "PAC", en: "Atrial premature complex", pt: "Extrassístole atrial", sigla: "ESA", tipo: .forma, classe: nil,
               resumo: "Batimento precoce que nasce no átrio: onda P antecipada e de forma diferente, seguida de QRS normal.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-Premature-Atrial-Complex-PAC-1", secao: .comoReconhecer, legenda: "Extrassístoles atriais (setas): P de forma diferente, seguida de pausa", pagina: URL(string: "https://litfl.com/premature-atrial-complex-pac/")!, fonte: "Premature Atrial Complex (PAC)"),
                   Figura(asset: "litfl-Premature-Atrial-Complex-PAC-2", secao: .exemplos, legenda: "Extrassístoles atriais", pagina: URL(string: "https://litfl.com/premature-atrial-complex-pac/")!, fonte: "Premature Atrial Complex (PAC)"),
               ]),
        Rotulo(id: "LPR", en: "Prolonged PR interval", pt: "Intervalo PR prolongado", sigla: "PR longo", tipo: .forma, classe: nil,
               resumo: "Intervalo PR maior que 200 ms (5 quadradinhos), do início da onda P ao início do QRS.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ECG-Rhythm-strip-PR-interval-prolonged-1st-degree-AV-block", secao: .comoReconhecer, legenda: "Intervalo PR prolongado (mais de 200 ms)", pagina: URL(string: "https://litfl.com/first-degree-heart-block-ecg-library/")!, fonte: "First Degree Heart Block"),
                   Figura(asset: "litfl-ECG-Rhythm-strip-PR-interval-prolonged-extreme-1st-degree-AV-block", secao: .comoReconhecer, legenda: "Intervalo PR muito prolongado", pagina: URL(string: "https://litfl.com/first-degree-heart-block-ecg-library/")!, fonte: "First Degree Heart Block"),
               ]),
        Rotulo(id: "INVT", en: "Inverted T-waves", pt: "Ondas T invertidas", sigla: "T invertida", tipo: .forma, classe: nil,
               resumo: "Ondas T negativas em derivações onde deveriam ser positivas (I, II e V3–V6, por exemplo).",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-Inferior-T-wave-inversion-due-to-acute-ischaemia", secao: .comoReconhecer, legenda: "T invertida em II, III e aVF por isquemia aguda", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-lateral-wall-ischemia-I-avl1-590x187", secao: .comoReconhecer, legenda: "T invertida em I e aVL por isquemia aguda", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-Anterior-Q-waves-recent-MI", secao: .comoReconhecer, legenda: "T invertida nas derivações anteriores após um infarto recente", pagina: URL(string: "https://litfl.com/q-wave-ecg-library/")!, fonte: "Q Wave"),
                   Figura(asset: "litfl-Left-ventricular-hypertrophy-with-T-wave-inversion", secao: .comoReconhecer, legenda: "T invertida na hipertrofia ventricular esquerda", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-Right-bundle-branch-block-with-T-wave-inversion", secao: .comoReconhecer, legenda: "T invertida de V1 a V3, esperada no bloqueio de ramo direito", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
               ]),
        Rotulo(id: "LVOLT", en: "Low QRS voltages in the frontal and horizontal leads", pt: "Baixa voltagem do QRS", sigla: "Baixa volt.", tipo: .forma, classe: nil,
               resumo: "QRS pequeno: menos de 5 mm em todas as derivações dos membros ou menos de 10 mm em todas as precordiais.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-Pulmonary-disease-pattern-COPD-ECG-2", secao: .exemplos, legenda: "Baixa voltagem na doença pulmonar obstrutiva crônica", pagina: URL(string: "https://litfl.com/low-qrs-voltage-ecg-library/")!, fonte: "Low QRS Voltage"),
                   Figura(asset: "litfl-ECG-massive-pericardial-effusion", secao: .exemplos, legenda: "Baixa voltagem no derrame pericárdico volumoso", pagina: URL(string: "https://litfl.com/low-qrs-voltage-ecg-library/")!, fonte: "Low QRS Voltage"),
               ]),
        Rotulo(id: "HVOLT", en: "High QRS voltage", pt: "Alta voltagem do QRS", sigla: "Alta volt.", tipo: .forma, classe: nil,
               resumo: "QRS com amplitude acima do normal, comum em jovens magros e na hipertrofia ventricular.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-LVH-V1-V5-diagram", secao: .comoReconhecer, legenda: "Critério de Sokolow-Lyon: S em V1 + R em V5 ≥ 35 mm", pagina: URL(string: "https://litfl.com/left-ventricular-hypertrophy-lvh-ecg-library/")!, fonte: "Left Ventricular Hypertrophy (LVH)"),
                   Figura(asset: "litfl-ECG-Left-ventricular-hypertrophy-LVH-2", secao: .exemplos, legenda: "QRS de alta voltagem na hipertrofia ventricular esquerda", pagina: URL(string: "https://litfl.com/left-ventricular-hypertrophy-lvh-ecg-library/")!, fonte: "Left Ventricular Hypertrophy (LVH)"),
               ]),
        Rotulo(id: "TAB_", en: "T-wave abnormality", pt: "Anormalidade da onda T", sigla: "T anormal", tipo: .forma, classe: nil,
               resumo: "Onda T com forma ou amplitude fora do normal, sem uma causa definida pelo laudo.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-ECG-Peaked-T-waves-hyperkalemia", secao: .comoReconhecer, legenda: "T alta, estreita e simétrica na hipercalemia", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-Dynamic-T-wave-flattening-due-to-anterior-ischaemia", secao: .comoReconhecer, legenda: "Achatamento da onda T por isquemia anterior", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
                   Figura(asset: "litfl-Biphasic-T-waves-due-to-ischaemia", secao: .comoReconhecer, legenda: "Onda T bifásica por isquemia", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, fonte: "T wave"),
               ]),
        Rotulo(id: "STE_", en: "Non-specific ST elevation", pt: "Supradesnivelamento de ST inespecífico", sigla: "Supra ST", tipo: .forma, classe: nil,
               resumo: "Segmento ST acima da linha de base, sem o padrão típico de infarto agudo. Pode ser repolarização precoce, pericardite ou outras causas.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ECG-Complex-ST-segment-elevation", secao: .comoReconhecer, legenda: "Formas de supradesnivelamento de ST", pagina: URL(string: "https://litfl.com/st-segment-ecg-library/")!, fonte: "The ST Segment"),
                   Figura(asset: "litfl-ECG-Complex-ST-segment-elevation-in-pericarditis-BER-LBBB", secao: .comoReconhecer, legenda: "Supra de ST na pericardite, na repolarização precoce e no BRE", pagina: URL(string: "https://litfl.com/st-segment-ecg-library/")!, fonte: "The ST Segment"),
                   Figura(asset: "litfl-ECG-BER-vs-pericarditis-2", secao: .exemplos, legenda: "Repolarização precoce comparada à pericardite", pagina: URL(string: "https://litfl.com/st-segment-ecg-library/")!, fonte: "The ST Segment"),
                   Figura(asset: "litfl-ECG-Pericarditis-ST-changes", secao: .exemplos, legenda: "Pericardite", pagina: URL(string: "https://litfl.com/st-segment-ecg-library/")!, fonte: "The ST Segment"),
               ]),
        Rotulo(id: "PRC(S)", en: "Premature complex(es)", pt: "Complexo(s) prematuro(s)", sigla: "Prematuro", tipo: .forma, classe: nil,
               resumo: "Um ou mais batimentos antecipados, sem definir se nascem no átrio ou no ventrículo.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-Premature-Atrial-Complex-PAC-1", secao: .comoReconhecer, legenda: "Extrassístoles atriais (setas): P de forma diferente, seguida de pausa", pagina: URL(string: "https://litfl.com/premature-atrial-complex-pac/")!, fonte: "Premature Atrial Complex (PAC)"),
                   Figura(asset: "litfl-ECG-Premature-Ventricular-Complex-PVC-Bigeminy", secao: .exemplos, legenda: "Extrassístoles ventriculares em bigeminismo", pagina: URL(string: "https://litfl.com/premature-ventricular-complex-pvc-ecg-library/")!, fonte: "Premature Ventricular Complex (PVC)"),
               ]),
        Rotulo(id: "SR", en: "Sinus rhythm", pt: "Ritmo sinusal", sigla: "Sinusal", tipo: .ritmo, classe: nil,
               resumo: "Ritmo normal comandado pelo nó sinusal: toda onda P positiva em II, cada uma seguida de um QRS, com frequência entre 50 e 100 bpm.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ECG-Normal-sinus-rhythm-strip", secao: .exemplos, legenda: "Ritmo sinusal normal: cada QRS estreito precedido de uma onda P normal", pagina: URL(string: "https://litfl.com/normal-sinus-rhythm-ecg-library/")!, fonte: "Normal Sinus Rhythm"),
               ]),
        Rotulo(id: "AFIB", en: "Atrial fibrillation", pt: "Fibrilação atrial", sigla: "FA", tipo: .ritmo, classe: nil,
               resumo: "Atividade elétrica caótica dos átrios: não há ondas P, a linha de base tremula e os QRS vêm em intervalos totalmente irregulares. Mais fácil de ver na tira de ritmo (II) e em V1.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-Rhythm-Strip-LITFL-Atrial-Fibrillation", secao: .comoReconhecer, legenda: "Sem ondas P, linha de base tremida e QRS em intervalos irregulares", pagina: URL(string: "https://litfl.com/atrial-fibrillation-ecg-library/")!, fonte: "Atrial Fibrillation"),
                   Figura(asset: "litfl-ECG-Atrial-Fibrillation-3", secao: .exemplos, legenda: "Fibrilação atrial", pagina: URL(string: "https://litfl.com/atrial-fibrillation-ecg-library/")!, fonte: "Atrial Fibrillation"),
               ]),
        Rotulo(id: "STACH", en: "Sinus tachycardia", pt: "Taquicardia sinusal", sigla: "Taqui sin.", tipo: .ritmo, classe: nil,
               resumo: "Ritmo sinusal com frequência acima de 100 bpm.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-ECG-Camel-hump-hidden-p-waves", secao: .comoReconhecer, legenda: "Na taquicardia, a onda P pode se esconder na T anterior (\"corcova de camelo\")", pagina: URL(string: "https://litfl.com/sinus-tachycardia-ecg-library/")!, fonte: "Sinus tachycardia"),
               ]),
        Rotulo(id: "SARRH", en: "Sinus arrhythmia", pt: "Arritmia sinusal", sigla: "Arritmia sin.", tipo: .ritmo, classe: nil,
               resumo: "Ritmo sinusal com variação da frequência acompanhando a respiração. Em geral é normal, sobretudo em jovens.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ECG-Sinus-arrhythmia-12-lead", secao: .exemplos, legenda: "Arritmia sinusal", pagina: URL(string: "https://litfl.com/sinus-arrhythmia-ecg-library/")!, fonte: "Sinus Arrhythmia"),
               ]),
        Rotulo(id: "SBRAD", en: "Sinus bradycardia", pt: "Bradicardia sinusal", sigla: "Bradi sin.", tipo: .ritmo, classe: nil,
               resumo: "Ritmo sinusal com frequência abaixo de 50 a 60 bpm. Pode ser normal em atletas e durante o sono.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ECG-Sin-us-bradycardia", secao: .exemplos, legenda: "Bradicardia sinusal", pagina: URL(string: "https://litfl.com/sinus-bradycardia-ecg-library/")!, fonte: "Sinus Bradycardia"),
               ]),
        Rotulo(id: "PACE", en: "Normal functioning artificial pacemaker", pt: "Marca-passo artificial", sigla: "Marca-passo", tipo: .ritmo, classe: nil,
               resumo: "Ritmo comandado por um marca-passo funcionando normalmente: espículas verticais finas antes da P e/ou do QRS.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-A-V-pacing-spikes", secao: .comoReconhecer, legenda: "Espículas de estimulação atrial e ventricular", pagina: URL(string: "https://litfl.com/pacemaker-rhythms-normal-patterns/")!, fonte: "Pacemaker Rhythms – Normal Patterns"),
                   Figura(asset: "litfl-Appropriate-discordance-paced-rhythm1-2", secao: .comoReconhecer, legenda: "Ritmo de marca-passo ventricular: ST e T no sentido oposto ao QRS", pagina: URL(string: "https://litfl.com/pacemaker-rhythms-normal-patterns/")!, fonte: "Pacemaker Rhythms – Normal Patterns"),
                   Figura(asset: "litfl-AV-sequential-pacing-2-2", secao: .exemplos, legenda: "Estimulação atrioventricular sequencial", pagina: URL(string: "https://litfl.com/pacemaker-rhythms-normal-patterns/")!, fonte: "Pacemaker Rhythms – Normal Patterns"),
               ]),
        Rotulo(id: "SVARR", en: "Supraventricular arrhythmia", pt: "Arritmia supraventricular", sigla: "Arritmia SV", tipo: .ritmo, classe: nil,
               resumo: "Ritmo anormal originado acima dos ventrículos (átrios ou nó AV), sem classificação mais específica.",
               exemplosAproximados: true,
               figuras: [
                   Figura(asset: "litfl-Supraventricular-tachycardia-SVT-Rhythm-Strip", secao: .exemplos, legenda: "Taquicardia supraventricular na tira de ritmo", pagina: URL(string: "https://litfl.com/supraventricular-tachycardia-svt-ecg-library/")!, fonte: "Supraventricular Tachycardia (SVT)"),
                   Figura(asset: "litfl-ECG-Strip-Atrial-flutter", secao: .exemplos, legenda: "Flutter atrial na tira de ritmo", pagina: URL(string: "https://litfl.com/qrs-interval-ecg-library/")!, fonte: "QRS Interval"),
                   Figura(asset: "litfl-Premature-Atrial-Complex-PAC-1", secao: .exemplos, legenda: "Extrassístoles atriais", pagina: URL(string: "https://litfl.com/premature-atrial-complex-pac/")!, fonte: "Premature Atrial Complex (PAC)"),
               ]),
        Rotulo(id: "BIGU", en: "Bigeminal pattern (unknown origin, SV or Ventricular)", pt: "Bigeminismo", sigla: "Bigeminismo", tipo: .ritmo, classe: nil,
               resumo: "Um batimento normal alternado com um prematuro, em sequência, sem definir a origem do prematuro.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ECG-Premature-Ventricular-Complex-PVC-Bigeminy", secao: .exemplos, legenda: "Bigeminismo: cada batimento normal seguido de uma extrassístole ventricular", pagina: URL(string: "https://litfl.com/premature-ventricular-complex-pvc-ecg-library/")!, fonte: "Premature Ventricular Complex (PVC)"),
               ]),
        Rotulo(id: "AFLT", en: "Atrial flutter", pt: "Flutter atrial", sigla: "Flutter", tipo: .ritmo, classe: nil,
               resumo: "Circuito elétrico rápido no átrio que gera ondas F em \"dente de serra\" (cerca de 300 por minuto), mais visíveis em II, III, aVF e V1.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-ECG-Strip-Atrial-flutter", secao: .comoReconhecer, legenda: "Ondas F em \"dente de serra\", com QRS estreitos e regulares", pagina: URL(string: "https://litfl.com/qrs-interval-ecg-library/")!, fonte: "QRS Interval"),
               ]),
        Rotulo(id: "SVTAC", en: "Supraventricular tachycardia", pt: "Taquicardia supraventricular", sigla: "TSV", tipo: .ritmo, classe: nil,
               resumo: "Ritmo rápido (em geral acima de 150 bpm), regular, com QRS estreito, originado acima dos ventrículos.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-Supraventricular-tachycardia-SVT-Rhythm-Strip", secao: .comoReconhecer, legenda: "Ritmo rápido e regular, com QRS estreito e sem P visível", pagina: URL(string: "https://litfl.com/supraventricular-tachycardia-svt-ecg-library/")!, fonte: "Supraventricular Tachycardia (SVT)"),
                   Figura(asset: "litfl-Slow-Fast-Typical-AVNRT-Pseudo-R--waves-in-V1-2", secao: .comoReconhecer, legenda: "Pseudo-R' em V1, comum na taquicardia por reentrada nodal", pagina: URL(string: "https://litfl.com/supraventricular-tachycardia-svt-ecg-library/")!, fonte: "Supraventricular Tachycardia (SVT)"),
                   Figura(asset: "litfl-Slow-Fast-2-2", secao: .exemplos, legenda: "Taquicardia por reentrada nodal", pagina: URL(string: "https://litfl.com/supraventricular-tachycardia-svt-ecg-library/")!, fonte: "Supraventricular Tachycardia (SVT)"),
               ]),
        Rotulo(id: "PSVT", en: "Paroxysmal supraventricular tachycardia", pt: "Taquicardia supraventricular paroxística", sigla: "TPSV", tipo: .ritmo, classe: nil,
               resumo: "Taquicardia supraventricular que começa e termina de repente, às vezes registrada no próprio traçado.",
               exemplosAproximados: false,
               figuras: [
                   Figura(asset: "litfl-Supraventricular-tachycardia-SVT-Rhythm-Strip", secao: .comoReconhecer, legenda: "Ritmo rápido e regular, com QRS estreito e sem P visível", pagina: URL(string: "https://litfl.com/supraventricular-tachycardia-svt-ecg-library/")!, fonte: "Supraventricular Tachycardia (SVT)"),
                   Figura(asset: "litfl-AVNRT-resolves-with-adenosine-3", secao: .exemplos, legenda: "Taquicardia supraventricular que reverte com adenosina", pagina: URL(string: "https://litfl.com/supraventricular-tachycardia-svt-ecg-library/")!, fonte: "Supraventricular Tachycardia (SVT)"),
               ]),
        Rotulo(id: "TRIGU", en: "Trigeminal pattern (unknown origin, SV or Ventricular)", pt: "Trigeminismo", sigla: "Trigeminismo", tipo: .ritmo, classe: nil,
               resumo: "A cada dois batimentos normais, um prematuro, em sequência, sem definir a origem do prematuro.",
               exemplosAproximados: true,
               figuras: []),
    ]
}
