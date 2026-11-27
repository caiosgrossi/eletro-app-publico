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

struct Exemplo: Hashable {
    let asset: String
    let pagina: URL
    let aproximado: Bool  // mostra um padrão relacionado, não exatamente o do código
}

struct Rotulo: Identifiable, Hashable {
    let id: String  // código SCP
    let en: String  // descrição original do PTB-XL
    let pt: String
    let sigla: String
    let tipo: TipoRotulo
    let classe: ClasseDiagnostica?
    let resumo: String
    let exemplo: Exemplo?

    func nome(emPortugues: Bool) -> String { emPortugues ? pt : en }
    func nomeCurto(emPortugues: Bool) -> String { emPortugues ? sigla : id }
}

enum Catalogo {
    static let porCodigo = Dictionary(uniqueKeysWithValues: todos.map { ($0.id, $0) })

    static let todos: [Rotulo] = [
        Rotulo(id: "NDT", en: "Non-diagnostic T abnormalities", pt: "Alterações de T não diagnósticas", sigla: "T n/diag.", tipo: .diagnostico, classe: .sttc,
               resumo: "Mudanças discretas na forma da onda T que não apontam para uma causa específica. Podem aparecer em qualquer derivação e costumam precisar de comparação com exames anteriores.",
               exemplo: Exemplo(asset: "exemplo_NDT", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, aproximado: true)),
        Rotulo(id: "NST_", en: "Non-specific ST changes", pt: "Alterações inespecíficas de ST", sigla: "ST inesp.", tipo: .diagnostico, classe: .sttc,
               resumo: "Desvios pequenos do segmento ST, sem o padrão típico de isquemia ou lesão. Têm muitas causas possíveis, inclusive medicamentos e alterações de repolarização sem doença.",
               exemplo: Exemplo(asset: "exemplo_NST_", pagina: URL(string: "https://litfl.com/st-segment-ecg-library/")!, aproximado: true)),
        Rotulo(id: "DIG", en: "Digitalis-effect", pt: "Efeito digitálico", sigla: "Digital", tipo: .diagnostico, classe: .sttc,
               resumo: "Infradesnivelamento de ST em \"colher\" (côncavo), com T achatada e QT curto, em quem usa digoxina. Indica uso do remédio, não intoxicação. Mais visível nas derivações com onda R alta.",
               exemplo: Exemplo(asset: "exemplo_DIG", pagina: URL(string: "https://litfl.com/digoxin-effect-ecg-library/")!, aproximado: false)),
        Rotulo(id: "LNGQT", en: "Long QT-interval", pt: "QT longo", sigla: "QT longo", tipo: .diagnostico, classe: .sttc,
               resumo: "Intervalo QT corrigido pela frequência acima do normal (cerca de 450 ms em homens e 460 ms em mulheres). Medido do início do QRS ao fim da onda T, em geral em II ou V5.",
               exemplo: Exemplo(asset: "exemplo_LNGQT", pagina: URL(string: "https://litfl.com/qt-interval-ecg-library/")!, aproximado: false)),
        Rotulo(id: "NORM", en: "Normal ECG", pt: "ECG normal", sigla: "Normal", tipo: .diagnostico, classe: .norm,
               resumo: "Laudo sem alterações: ritmo sinusal, intervalos, eixo, voltagens e repolarização dentro do esperado.",
               exemplo: Exemplo(asset: "exemplo_NORM", pagina: URL(string: "https://litfl.com/normal-sinus-rhythm-ecg-library/")!, aproximado: true)),
        Rotulo(id: "IMI", en: "Inferior myocardial infarction", pt: "Infarto inferior", sigla: "IAM inf.", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto da parede inferior do ventrículo esquerdo, como ondas Q patológicas, em II, III e aVF. No PTB-XL inclui infartos antigos.",
               exemplo: Exemplo(asset: "exemplo_IMI", pagina: URL(string: "https://litfl.com/q-wave-ecg-library/")!, aproximado: false)),
        Rotulo(id: "ASMI", en: "Anteroseptal myocardial infarction", pt: "Infarto anterosseptal", sigla: "IAM AS", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto no septo e na parede anterior, como ondas Q ou perda da onda R, de V1 a V3 ou V4. No PTB-XL inclui infartos antigos.",
               exemplo: Exemplo(asset: "exemplo_ASMI", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, aproximado: true)),
        Rotulo(id: "LVH", en: "Left ventricular hypertrophy", pt: "Hipertrofia ventricular esquerda", sigla: "HVE", tipo: .diagnostico, classe: .hyp,
               resumo: "Parede do ventrículo esquerdo espessada, que aumenta a voltagem do QRS (S alta em V1–V2, R alta em V5–V6 e aVL), às vezes com alteração de ST-T nas mesmas derivações (\"strain\").",
               exemplo: Exemplo(asset: "exemplo_LVH", pagina: URL(string: "https://litfl.com/left-ventricular-hypertrophy-lvh-ecg-library/")!, aproximado: false)),
        Rotulo(id: "LAFB", en: "Left anterior fascicular block", pt: "Bloqueio divisional anterossuperior esquerdo", sigla: "BDAS", tipo: .diagnostico, classe: .cd,
               resumo: "Bloqueio do fascículo anterior do ramo esquerdo. Desvia o eixo para a esquerda (cerca de −45° ou mais), com qR em I e aVL e rS em II, III e aVF. O QRS continua estreito.",
               exemplo: Exemplo(asset: "exemplo_LAFB", pagina: URL(string: "https://litfl.com/left-anterior-fascicular-block-lafb-ecg-library/")!, aproximado: false)),
        Rotulo(id: "ISC_", en: "Non-specific ischemic", pt: "Isquemia inespecífica", sigla: "Isquemia", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações de ST e T sugestivas de falta de oxigênio no músculo cardíaco, sem uma parede definida: infradesnivelamento de ST ou ondas T invertidas.",
               exemplo: Exemplo(asset: "exemplo_ISC_", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, aproximado: false)),
        Rotulo(id: "IRBBB", en: "Incomplete right bundle branch block", pt: "Bloqueio incompleto do ramo direito", sigla: "BIRD", tipo: .diagnostico, classe: .cd,
               resumo: "Padrão rSr' em V1 como no bloqueio de ramo direito, mas com QRS entre 110 e 120 ms. É comum em pessoas saudáveis, sobretudo jovens.",
               exemplo: Exemplo(asset: "exemplo_IRBBB", pagina: URL(string: "https://litfl.com/right-bundle-branch-block-rbbb-ecg-library/")!, aproximado: true)),
        Rotulo(id: "1AVB", en: "First degree AV block", pt: "Bloqueio AV de 1º grau", sigla: "BAV 1º", tipo: .diagnostico, classe: .cd,
               resumo: "Intervalo PR maior que 200 ms (5 quadradinhos), com toda onda P seguida de QRS. Mais fácil de medir na tira de ritmo (II).",
               exemplo: Exemplo(asset: "exemplo_1AVB", pagina: URL(string: "https://litfl.com/first-degree-heart-block-ecg-library/")!, aproximado: false)),
        Rotulo(id: "IVCD", en: "Non-specific intraventricular conduction disturbance (block)", pt: "Distúrbio de condução intraventricular inespecífico", sigla: "DCIV", tipo: .diagnostico, classe: .cd,
               resumo: "QRS alargado (110 ms ou mais) sem o formato típico de bloqueio de ramo direito ou esquerdo.",
               exemplo: Exemplo(asset: "exemplo_IVCD", pagina: URL(string: "https://litfl.com/qrs-interval-ecg-library/")!, aproximado: true)),
        Rotulo(id: "ISCAL", en: "Ischemic in anterolateral leads", pt: "Isquemia anterolateral", sigla: "Isq. AL", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações isquêmicas de ST e T nas derivações anteriores e laterais: V3 a V6, I e aVL.",
               exemplo: Exemplo(asset: "exemplo_ISCAL", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, aproximado: true)),
        Rotulo(id: "CRBBB", en: "Complete right bundle branch block", pt: "Bloqueio completo do ramo direito", sigla: "BRD", tipo: .diagnostico, classe: .cd,
               resumo: "QRS de 120 ms ou mais, com rSR' (\"orelha de coelho\") em V1–V2 e S larga e arrastada em I e V6. A onda T costuma estar invertida de V1 a V3.",
               exemplo: Exemplo(asset: "exemplo_CRBBB", pagina: URL(string: "https://litfl.com/right-bundle-branch-block-rbbb-ecg-library/")!, aproximado: false)),
        Rotulo(id: "CLBBB", en: "Complete left bundle branch block", pt: "Bloqueio completo do ramo esquerdo", sigla: "BRE", tipo: .diagnostico, classe: .cd,
               resumo: "QRS de 120 ms ou mais, com R larga e entalhada em I, aVL, V5 e V6 e QS ou rS profundo em V1. ST e T vão no sentido oposto ao QRS.",
               exemplo: Exemplo(asset: "exemplo_CLBBB", pagina: URL(string: "https://litfl.com/left-bundle-branch-block-lbbb-ecg-library/")!, aproximado: false)),
        Rotulo(id: "ILMI", en: "Inferolateral myocardial infarction", pt: "Infarto inferolateral", sigla: "IAM IL", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto nas paredes inferior e lateral: II, III, aVF e V5–V6 (às vezes I e aVL).",
               exemplo: Exemplo(asset: "exemplo_ILMI", pagina: URL(string: "https://litfl.com/lateral-stemi-ecg-library/")!, aproximado: true)),
        Rotulo(id: "LAO/LAE", en: "Left atrial overload/enlargement", pt: "Sobrecarga atrial esquerda", sigla: "SAE", tipo: .diagnostico, classe: .hyp,
               resumo: "Átrio esquerdo aumentado: onda P larga (120 ms ou mais) e entalhada em II (\"P mitrale\") e porção negativa profunda da P em V1.",
               exemplo: Exemplo(asset: "exemplo_LAO_LAE", pagina: URL(string: "https://litfl.com/left-atrial-enlargement-ecg-library/")!, aproximado: false)),
        Rotulo(id: "AMI", en: "Anterior myocardial infarction", pt: "Infarto anterior", sigla: "IAM ant.", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto da parede anterior, como ondas Q ou perda da onda R, de V2 a V4. No PTB-XL inclui infartos antigos.",
               exemplo: Exemplo(asset: "exemplo_AMI", pagina: URL(string: "https://litfl.com/q-wave-ecg-library/")!, aproximado: false)),
        Rotulo(id: "ALMI", en: "Anterolateral myocardial infarction", pt: "Infarto anterolateral", sigla: "IAM AL", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto nas paredes anterior e lateral: V3 a V6, I e aVL.",
               exemplo: Exemplo(asset: "exemplo_ALMI", pagina: URL(string: "https://litfl.com/lateral-stemi-ecg-library/")!, aproximado: true)),
        Rotulo(id: "ISCIN", en: "Ischemic in inferior leads", pt: "Isquemia inferior", sigla: "Isq. inf.", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações isquêmicas de ST e T nas derivações inferiores: II, III e aVF.",
               exemplo: Exemplo(asset: "exemplo_ISCIN", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, aproximado: false)),
        Rotulo(id: "INJAS", en: "Subendocardial injury in anteroseptal leads", pt: "Lesão subendocárdica anterosseptal", sigla: "Lesão AS", tipo: .diagnostico, classe: .mi,
               resumo: "Infradesnivelamento de ST horizontal ou descendente de V1 a V3 ou V4, sinal de sofrimento da camada interna do músculo.",
               exemplo: Exemplo(asset: "exemplo_INJAS", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, aproximado: true)),
        Rotulo(id: "LMI", en: "Lateral myocardial infarction", pt: "Infarto lateral", sigla: "IAM lat.", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto da parede lateral, como ondas Q, em I, aVL, V5 e V6.",
               exemplo: Exemplo(asset: "exemplo_LMI", pagina: URL(string: "https://litfl.com/lateral-stemi-ecg-library/")!, aproximado: false)),
        Rotulo(id: "ISCIL", en: "Ischemic in inferolateral leads", pt: "Isquemia inferolateral", sigla: "Isq. IL", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações isquêmicas de ST e T em II, III, aVF e V5–V6.",
               exemplo: Exemplo(asset: "exemplo_ISCIL", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, aproximado: true)),
        Rotulo(id: "LPFB", en: "Left posterior fascicular block", pt: "Bloqueio divisional posteroinferior esquerdo", sigla: "BDPI", tipo: .diagnostico, classe: .cd,
               resumo: "Bloqueio do fascículo posterior do ramo esquerdo. Desvia o eixo para a direita (cerca de +90° a +180°), com rS em I e aVL e qR em II, III e aVF, sem outra causa para o desvio.",
               exemplo: Exemplo(asset: "exemplo_LPFB", pagina: URL(string: "https://litfl.com/left-posterior-fascicular-block-lpfb-ecg-library/")!, aproximado: false)),
        Rotulo(id: "ISCAS", en: "Ischemic in anteroseptal leads", pt: "Isquemia anterosseptal", sigla: "Isq. AS", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações isquêmicas de ST e T de V1 a V3 ou V4.",
               exemplo: Exemplo(asset: "exemplo_ISCAS", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, aproximado: true)),
        Rotulo(id: "INJAL", en: "Subendocardial injury in anterolateral leads", pt: "Lesão subendocárdica anterolateral", sigla: "Lesão AL", tipo: .diagnostico, classe: .mi,
               resumo: "Infradesnivelamento de ST horizontal ou descendente de V3 a V6, I e aVL.",
               exemplo: Exemplo(asset: "exemplo_INJAL", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, aproximado: true)),
        Rotulo(id: "ISCLA", en: "Ischemic in lateral leads", pt: "Isquemia lateral", sigla: "Isq. lat.", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações isquêmicas de ST e T em I, aVL, V5 e V6.",
               exemplo: Exemplo(asset: "exemplo_ISCLA", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, aproximado: false)),
        Rotulo(id: "RVH", en: "Right ventricular hypertrophy", pt: "Hipertrofia ventricular direita", sigla: "HVD", tipo: .diagnostico, classe: .hyp,
               resumo: "Parede do ventrículo direito espessada: eixo desviado para a direita, R dominante em V1 e S profunda em V5–V6, às vezes com alteração de ST-T de V1 a V3.",
               exemplo: Exemplo(asset: "exemplo_RVH", pagina: URL(string: "https://litfl.com/right-ventricular-hypertrophy-rvh-ecg-library/")!, aproximado: false)),
        Rotulo(id: "ANEUR", en: "ST-T changes compatible with ventricular aneurysm", pt: "Aneurisma ventricular", sigla: "Aneurisma", tipo: .diagnostico, classe: .sttc,
               resumo: "Supradesnivelamento de ST persistente com ondas Q, semanas após um infarto, na região da parede afinada (em geral de V1 a V4).",
               exemplo: Exemplo(asset: "exemplo_ANEUR", pagina: URL(string: "https://litfl.com/left-ventricular-aneursym-ecg-library/")!, aproximado: false)),
        Rotulo(id: "RAO/RAE", en: "Right atrial overload/enlargement", pt: "Sobrecarga atrial direita", sigla: "SAD", tipo: .diagnostico, classe: .hyp,
               resumo: "Átrio direito aumentado: onda P alta e pontiaguda (mais de 2,5 mm) em II, III e aVF (\"P pulmonale\").",
               exemplo: Exemplo(asset: "exemplo_RAO_RAE", pagina: URL(string: "https://litfl.com/right-atrial-enlargement-ecg-library/")!, aproximado: false)),
        Rotulo(id: "EL", en: "Electrolytic disturbance or drug (former EDIS)", pt: "Distúrbio eletrolítico ou efeito de medicamento", sigla: "Eletrólito", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações causadas por potássio, cálcio ou magnésio fora do normal, ou por remédios. Exemplo: T apiculada no potássio alto e onda U no potássio baixo.",
               exemplo: Exemplo(asset: "exemplo_EL", pagina: URL(string: "https://litfl.com/hyperkalaemia-ecg-library/")!, aproximado: true)),
        Rotulo(id: "WPW", en: "Wolf-Parkinson-White syndrome", pt: "Síndrome de Wolff-Parkinson-White", sigla: "WPW", tipo: .diagnostico, classe: .cd,
               resumo: "Pré-excitação por uma via elétrica extra: PR curto (menos de 120 ms), onda delta no início do QRS e QRS alargado. Visível em várias derivações.",
               exemplo: Exemplo(asset: "exemplo_WPW", pagina: URL(string: "https://litfl.com/pre-excitation-syndromes-ecg-library/")!, aproximado: false)),
        Rotulo(id: "ILBBB", en: "Incomplete left bundle branch block", pt: "Bloqueio incompleto do ramo esquerdo", sigla: "BIRE", tipo: .diagnostico, classe: .cd,
               resumo: "Padrão parecido com o bloqueio de ramo esquerdo, com QRS entre 110 e 120 ms e perda da onda q em I, V5 e V6.",
               exemplo: Exemplo(asset: "exemplo_ILBBB", pagina: URL(string: "https://litfl.com/left-bundle-branch-block-lbbb-ecg-library/")!, aproximado: false)),
        Rotulo(id: "IPLMI", en: "Inferoposterolateral myocardial infarction", pt: "Infarto inferoposterolateral", sigla: "IAM IPL", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto nas paredes inferior, posterior e lateral: II, III, aVF, V5–V6 e R alta em V1–V2.",
               exemplo: Exemplo(asset: "exemplo_IPLMI", pagina: URL(string: "https://litfl.com/lateral-stemi-ecg-library/")!, aproximado: false)),
        Rotulo(id: "ISCAN", en: "Ischemic in anterior leads", pt: "Isquemia anterior", sigla: "Isq. ant.", tipo: .diagnostico, classe: .sttc,
               resumo: "Alterações isquêmicas de ST e T de V2 a V4.",
               exemplo: Exemplo(asset: "exemplo_ISCAN", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, aproximado: true)),
        Rotulo(id: "IPMI", en: "Inferoposterior myocardial infarction", pt: "Infarto inferoposterior", sigla: "IAM IP", tipo: .diagnostico, classe: .mi,
               resumo: "Sinais de infarto nas paredes inferior e posterior: ondas Q em II, III e aVF com R alta em V1–V2.",
               exemplo: Exemplo(asset: "exemplo_IPMI", pagina: URL(string: "https://litfl.com/posterior-myocardial-infarction-ecg-library/")!, aproximado: true)),
        Rotulo(id: "SEHYP", en: "Septal hypertrophy", pt: "Hipertrofia septal", sigla: "Hip. septal", tipo: .diagnostico, classe: .hyp,
               resumo: "Septo interventricular espessado, como na cardiomiopatia hipertrófica: ondas q profundas e estreitas em I, aVL e V5–V6.",
               exemplo: Exemplo(asset: "exemplo_SEHYP", pagina: URL(string: "https://litfl.com/hypertrophic-cardiomyopathy-hcm-ecg-library/")!, aproximado: false)),
        Rotulo(id: "INJIN", en: "Subendocardial injury in inferior leads", pt: "Lesão subendocárdica inferior", sigla: "Lesão inf.", tipo: .diagnostico, classe: .mi,
               resumo: "Infradesnivelamento de ST horizontal ou descendente em II, III e aVF.",
               exemplo: Exemplo(asset: "exemplo_INJIN", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, aproximado: true)),
        Rotulo(id: "INJLA", en: "Subendocardial injury in lateral leads", pt: "Lesão subendocárdica lateral", sigla: "Lesão lat.", tipo: .diagnostico, classe: .mi,
               resumo: "Infradesnivelamento de ST horizontal ou descendente em I, aVL, V5 e V6.",
               exemplo: Exemplo(asset: "exemplo_INJLA", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, aproximado: true)),
        Rotulo(id: "PMI", en: "Posterior myocardial infarction", pt: "Infarto posterior", sigla: "IAM post.", tipo: .diagnostico, classe: .mi,
               resumo: "Infarto da parede posterior, que aparece \"espelhado\" em V1–V3: R alta e larga, infradesnivelamento de ST e T positiva.",
               exemplo: Exemplo(asset: "exemplo_PMI", pagina: URL(string: "https://litfl.com/posterior-myocardial-infarction-ecg-library/")!, aproximado: false)),
        Rotulo(id: "3AVB", en: "Third degree AV block", pt: "Bloqueio AV de 3º grau (total)", sigla: "BAVT", tipo: .diagnostico, classe: .cd,
               resumo: "Nenhum impulso dos átrios chega aos ventrículos: ondas P e QRS seguem ritmos independentes, com frequência ventricular baixa. Mais fácil de ver na tira de ritmo.",
               exemplo: Exemplo(asset: "exemplo_3AVB", pagina: URL(string: "https://litfl.com/av-block-3rd-degree-complete-heart-block/")!, aproximado: false)),
        Rotulo(id: "INJIL", en: "Subendocardial injury in inferolateral leads", pt: "Lesão subendocárdica inferolateral", sigla: "Lesão IL", tipo: .diagnostico, classe: .mi,
               resumo: "Infradesnivelamento de ST horizontal ou descendente em II, III, aVF e V5–V6.",
               exemplo: Exemplo(asset: "exemplo_INJIL", pagina: URL(string: "https://litfl.com/myocardial-ischaemia-ecg-library/")!, aproximado: true)),
        Rotulo(id: "2AVB", en: "Second degree AV block", pt: "Bloqueio AV de 2º grau", sigla: "BAV 2º", tipo: .diagnostico, classe: .cd,
               resumo: "Algumas ondas P não são seguidas de QRS. No tipo I (Wenckebach) o PR aumenta até um batimento falhar; no tipo II o PR é fixo e a falha é súbita. Mais fácil de ver na tira de ritmo.",
               exemplo: Exemplo(asset: "exemplo_2AVB", pagina: URL(string: "https://litfl.com/second-degree-atrioventricular-block/")!, aproximado: false)),
        Rotulo(id: "ABQRS", en: "Abnormal QRS", pt: "QRS anormal", sigla: "QRS anormal", tipo: .forma, classe: nil,
               resumo: "Forma do QRS fora do padrão, sem um diagnóstico específico (por exemplo, entalhes ou progressão anormal da onda R).",
               exemplo: Exemplo(asset: "exemplo_ABQRS", pagina: URL(string: "https://litfl.com/qrs-interval-ecg-library/")!, aproximado: true)),
        Rotulo(id: "PVC", en: "Ventricular premature complex", pt: "Extrassístole ventricular", sigla: "ESV", tipo: .forma, classe: nil,
               resumo: "Batimento precoce que nasce no ventrículo: QRS largo e diferente dos demais, sem onda P antes, em geral seguido de uma pausa.",
               exemplo: Exemplo(asset: "exemplo_PVC", pagina: URL(string: "https://litfl.com/premature-ventricular-complex-pvc-ecg-library/")!, aproximado: false)),
        Rotulo(id: "STD_", en: "Non-specific ST depression", pt: "Infradesnivelamento de ST inespecífico", sigla: "Infra ST", tipo: .forma, classe: nil,
               resumo: "Segmento ST abaixo da linha de base, sem um padrão que defina a causa.",
               exemplo: Exemplo(asset: "exemplo_STD_", pagina: URL(string: "https://litfl.com/st-segment-ecg-library/")!, aproximado: false)),
        Rotulo(id: "VCLVH", en: "Voltage criteria (QRS) for left ventricular hypertrophy", pt: "Critério de voltagem para HVE", sigla: "Volt. HVE", tipo: .forma, classe: nil,
               resumo: "QRS com amplitude acima dos limites de hipertrofia ventricular esquerda (por exemplo, S em V1 + R em V5 ou V6 acima de 35 mm), sem outros sinais de hipertrofia.",
               exemplo: Exemplo(asset: "exemplo_VCLVH", pagina: URL(string: "https://litfl.com/left-ventricular-hypertrophy-lvh-ecg-library/")!, aproximado: false)),
        Rotulo(id: "QWAVE", en: "Q waves present", pt: "Ondas Q presentes", sigla: "Onda Q", tipo: .forma, classe: nil,
               resumo: "Ondas Q largas (40 ms ou mais) ou profundas, que podem indicar infarto antigo. Q pequenas em I, aVL e V5–V6 são normais.",
               exemplo: Exemplo(asset: "exemplo_QWAVE", pagina: URL(string: "https://litfl.com/q-wave-ecg-library/")!, aproximado: false)),
        Rotulo(id: "LOWT", en: "Low amplitude T-waves", pt: "Ondas T de baixa amplitude", sigla: "T baixa", tipo: .forma, classe: nil,
               resumo: "Ondas T achatadas, com amplitude menor que o esperado para o QRS da mesma derivação.",
               exemplo: Exemplo(asset: "exemplo_LOWT", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, aproximado: true)),
        Rotulo(id: "NT_", en: "Non-specific T-wave changes", pt: "Alterações inespecíficas da onda T", sigla: "T inesp.", tipo: .forma, classe: nil,
               resumo: "Ondas T achatadas, bifásicas ou levemente invertidas, sem um padrão que defina a causa.",
               exemplo: Exemplo(asset: "exemplo_NT_", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, aproximado: true)),
        Rotulo(id: "PAC", en: "Atrial premature complex", pt: "Extrassístole atrial", sigla: "ESA", tipo: .forma, classe: nil,
               resumo: "Batimento precoce que nasce no átrio: onda P antecipada e de forma diferente, seguida de QRS normal.",
               exemplo: Exemplo(asset: "exemplo_PAC", pagina: URL(string: "https://litfl.com/premature-atrial-complex-pac/")!, aproximado: false)),
        Rotulo(id: "LPR", en: "Prolonged PR interval", pt: "Intervalo PR prolongado", sigla: "PR longo", tipo: .forma, classe: nil,
               resumo: "Intervalo PR maior que 200 ms (5 quadradinhos), do início da onda P ao início do QRS.",
               exemplo: Exemplo(asset: "exemplo_LPR", pagina: URL(string: "https://litfl.com/first-degree-heart-block-ecg-library/")!, aproximado: false)),
        Rotulo(id: "INVT", en: "Inverted T-waves", pt: "Ondas T invertidas", sigla: "T invertida", tipo: .forma, classe: nil,
               resumo: "Ondas T negativas em derivações onde deveriam ser positivas (I, II e V3–V6, por exemplo).",
               exemplo: Exemplo(asset: "exemplo_INVT", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, aproximado: false)),
        Rotulo(id: "LVOLT", en: "Low QRS voltages in the frontal and horizontal leads", pt: "Baixa voltagem do QRS", sigla: "Baixa volt.", tipo: .forma, classe: nil,
               resumo: "QRS pequeno: menos de 5 mm em todas as derivações dos membros ou menos de 10 mm em todas as precordiais.",
               exemplo: Exemplo(asset: "exemplo_LVOLT", pagina: URL(string: "https://litfl.com/low-qrs-voltage-ecg-library/")!, aproximado: true)),
        Rotulo(id: "HVOLT", en: "High QRS voltage", pt: "Alta voltagem do QRS", sigla: "Alta volt.", tipo: .forma, classe: nil,
               resumo: "QRS com amplitude acima do normal, comum em jovens magros e na hipertrofia ventricular.",
               exemplo: Exemplo(asset: "exemplo_HVOLT", pagina: URL(string: "https://litfl.com/left-ventricular-hypertrophy-lvh-ecg-library/")!, aproximado: true)),
        Rotulo(id: "TAB_", en: "T-wave abnormality", pt: "Anormalidade da onda T", sigla: "T anormal", tipo: .forma, classe: nil,
               resumo: "Onda T com forma ou amplitude fora do normal, sem uma causa definida pelo laudo.",
               exemplo: Exemplo(asset: "exemplo_TAB_", pagina: URL(string: "https://litfl.com/t-wave-ecg-library/")!, aproximado: true)),
        Rotulo(id: "STE_", en: "Non-specific ST elevation", pt: "Supradesnivelamento de ST inespecífico", sigla: "Supra ST", tipo: .forma, classe: nil,
               resumo: "Segmento ST acima da linha de base, sem o padrão típico de infarto agudo. Pode ser repolarização precoce, pericardite ou outras causas.",
               exemplo: Exemplo(asset: "exemplo_STE_", pagina: URL(string: "https://litfl.com/st-segment-ecg-library/")!, aproximado: false)),
        Rotulo(id: "PRC(S)", en: "Premature complex(es)", pt: "Complexo(s) prematuro(s)", sigla: "Prematuro", tipo: .forma, classe: nil,
               resumo: "Um ou mais batimentos antecipados, sem definir se nascem no átrio ou no ventrículo.",
               exemplo: Exemplo(asset: "exemplo_PRCS", pagina: URL(string: "https://litfl.com/premature-atrial-complex-pac/")!, aproximado: true)),
        Rotulo(id: "SR", en: "Sinus rhythm", pt: "Ritmo sinusal", sigla: "Sinusal", tipo: .ritmo, classe: nil,
               resumo: "Ritmo normal comandado pelo nó sinusal: toda onda P positiva em II, cada uma seguida de um QRS, com frequência entre 50 e 100 bpm.",
               exemplo: Exemplo(asset: "exemplo_SR", pagina: URL(string: "https://litfl.com/normal-sinus-rhythm-ecg-library/")!, aproximado: false)),
        Rotulo(id: "AFIB", en: "Atrial fibrillation", pt: "Fibrilação atrial", sigla: "FA", tipo: .ritmo, classe: nil,
               resumo: "Atividade elétrica caótica dos átrios: não há ondas P, a linha de base tremula e os QRS vêm em intervalos totalmente irregulares. Mais fácil de ver na tira de ritmo (II) e em V1.",
               exemplo: Exemplo(asset: "exemplo_AFIB", pagina: URL(string: "https://litfl.com/atrial-fibrillation-ecg-library/")!, aproximado: false)),
        Rotulo(id: "STACH", en: "Sinus tachycardia", pt: "Taquicardia sinusal", sigla: "Taqui sin.", tipo: .ritmo, classe: nil,
               resumo: "Ritmo sinusal com frequência acima de 100 bpm.",
               exemplo: Exemplo(asset: "exemplo_STACH", pagina: URL(string: "https://litfl.com/sinus-tachycardia-ecg-library/")!, aproximado: true)),
        Rotulo(id: "SARRH", en: "Sinus arrhythmia", pt: "Arritmia sinusal", sigla: "Arritmia sin.", tipo: .ritmo, classe: nil,
               resumo: "Ritmo sinusal com variação da frequência acompanhando a respiração. Em geral é normal, sobretudo em jovens.",
               exemplo: Exemplo(asset: "exemplo_SARRH", pagina: URL(string: "https://litfl.com/sinus-arrhythmia-ecg-library/")!, aproximado: false)),
        Rotulo(id: "SBRAD", en: "Sinus bradycardia", pt: "Bradicardia sinusal", sigla: "Bradi sin.", tipo: .ritmo, classe: nil,
               resumo: "Ritmo sinusal com frequência abaixo de 50 a 60 bpm. Pode ser normal em atletas e durante o sono.",
               exemplo: Exemplo(asset: "exemplo_SBRAD", pagina: URL(string: "https://litfl.com/sinus-bradycardia-ecg-library/")!, aproximado: false)),
        Rotulo(id: "PACE", en: "Normal functioning artificial pacemaker", pt: "Marca-passo artificial", sigla: "Marca-passo", tipo: .ritmo, classe: nil,
               resumo: "Ritmo comandado por um marca-passo funcionando normalmente: espículas verticais finas antes da P e/ou do QRS.",
               exemplo: Exemplo(asset: "exemplo_PACE", pagina: URL(string: "https://litfl.com/pacemaker-rhythms-normal-patterns/")!, aproximado: false)),
        Rotulo(id: "SVARR", en: "Supraventricular arrhythmia", pt: "Arritmia supraventricular", sigla: "Arritmia SV", tipo: .ritmo, classe: nil,
               resumo: "Ritmo anormal originado acima dos ventrículos (átrios ou nó AV), sem classificação mais específica.",
               exemplo: Exemplo(asset: "exemplo_SVARR", pagina: URL(string: "https://litfl.com/supraventricular-tachycardia-svt-ecg-library/")!, aproximado: true)),
        Rotulo(id: "BIGU", en: "Bigeminal pattern (unknown origin, SV or Ventricular)", pt: "Bigeminismo", sigla: "Bigeminismo", tipo: .ritmo, classe: nil,
               resumo: "Um batimento normal alternado com um prematuro, em sequência, sem definir a origem do prematuro.",
               exemplo: Exemplo(asset: "exemplo_BIGU", pagina: URL(string: "https://litfl.com/premature-ventricular-complex-pvc-ecg-library/")!, aproximado: false)),
        Rotulo(id: "AFLT", en: "Atrial flutter", pt: "Flutter atrial", sigla: "Flutter", tipo: .ritmo, classe: nil,
               resumo: "Circuito elétrico rápido no átrio que gera ondas F em \"dente de serra\" (cerca de 300 por minuto), mais visíveis em II, III, aVF e V1.",
               exemplo: Exemplo(asset: "exemplo_AFLT", pagina: URL(string: "https://litfl.com/qrs-interval-ecg-library/")!, aproximado: false)),
        Rotulo(id: "SVTAC", en: "Supraventricular tachycardia", pt: "Taquicardia supraventricular", sigla: "TSV", tipo: .ritmo, classe: nil,
               resumo: "Ritmo rápido (em geral acima de 150 bpm), regular, com QRS estreito, originado acima dos ventrículos.",
               exemplo: Exemplo(asset: "exemplo_SVTAC", pagina: URL(string: "https://litfl.com/supraventricular-tachycardia-svt-ecg-library/")!, aproximado: false)),
        Rotulo(id: "PSVT", en: "Paroxysmal supraventricular tachycardia", pt: "Taquicardia supraventricular paroxística", sigla: "TPSV", tipo: .ritmo, classe: nil,
               resumo: "Taquicardia supraventricular que começa e termina de repente, às vezes registrada no próprio traçado.",
               exemplo: Exemplo(asset: "exemplo_PSVT", pagina: URL(string: "https://litfl.com/supraventricular-tachycardia-svt-ecg-library/")!, aproximado: false)),
        Rotulo(id: "TRIGU", en: "Trigeminal pattern (unknown origin, SV or Ventricular)", pt: "Trigeminismo", sigla: "Trigeminismo", tipo: .ritmo, classe: nil,
               resumo: "A cada dois batimentos normais, um prematuro, em sequência, sem definir a origem do prematuro.",
               exemplo: nil),
    ]
}
