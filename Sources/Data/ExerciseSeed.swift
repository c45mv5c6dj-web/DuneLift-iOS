import Foundation
import SwiftData

/// Офлайн-база. Строка: slug|название|оборудование|основная|вторичные|учёт
enum ExerciseSeed {
    private static let raw = """
    bench-press|Жим штанги лёжа|barbell|chest|triceps,delts|weighted
    incline-bench|Жим штанги на наклонной скамье|barbell|chest|delts,triceps|weighted
    decline-bench|Жим штанги вниз головой|barbell|chest|triceps|weighted
    close-grip-bench|Жим лёжа узким хватом|barbell|triceps|chest,delts|weighted
    db-bench|Жим гантелей лёжа|dumbbell|chest|triceps,delts|weighted
    db-incline-bench|Жим гантелей на наклонной скамье|dumbbell|chest|delts,triceps|weighted
    db-fly|Разводка гантелей лёжа|dumbbell|chest|delts|weighted
    db-incline-fly|Разводка гантелей на наклонной|dumbbell|chest|delts|weighted
    db-pullover|Пуловер с гантелью|dumbbell|chest|lats|weighted
    machine-chest-press|Жим от груди в тренажёре|machine|chest|triceps,delts|weighted
    hammer-incline|Жим в хаммере под углом|machine|chest|delts,triceps|weighted
    pec-deck|Сведение рук в «бабочке»|machine|chest||weighted
    cable-crossover|Кроссовер на верхних блоках|cable|chest|delts|weighted
    cable-low-fly|Кроссовер на нижних блоках|cable|chest|delts|weighted
    push-up|Отжимания|bodyweight|chest|triceps,delts,abs|bodyweight
    dips|Отжимания на брусьях|bodyweight|chest|triceps,delts|bodyweight
    smith-bench|Жим лёжа в Смите|machine|chest|triceps,delts|weighted
    deadlift|Становая тяга|barbell|lowerBack|glutes,hamstrings,upperBack,forearms|weighted
    sumo-deadlift|Становая тяга сумо|barbell|glutes|quads,hamstrings,lowerBack|weighted
    rack-pull|Тяга с плинтов|barbell|lowerBack|upperBack,glutes,forearms|weighted
    barbell-row|Тяга штанги в наклоне|barbell|lats|upperBack,biceps,lowerBack|weighted
    pendlay-row|Тяга Пендли|barbell|upperBack|lats,biceps|weighted
    t-bar-row|Тяга Т-грифа|barbell|upperBack|lats,biceps|weighted
    db-row|Тяга гантели одной рукой|dumbbell|lats|upperBack,biceps|weighted
    chest-supported-row|Тяга гантелей с упором грудью|dumbbell|upperBack|lats,biceps|weighted
    pull-up|Подтягивания широким хватом|bodyweight|lats|biceps,upperBack|bodyweight
    chin-up|Подтягивания обратным хватом|bodyweight|lats|biceps|bodyweight
    neutral-pull-up|Подтягивания нейтральным хватом|bodyweight|lats|biceps,forearms|bodyweight
    assisted-pull-up|Подтягивания в гравитроне|machine|lats|biceps|weighted
    lat-pulldown|Тяга верхнего блока к груди|cable|lats|biceps,upperBack|weighted
    close-pulldown|Тяга верхнего блока узким хватом|cable|lats|biceps|weighted
    seated-row|Тяга горизонтального блока|cable|upperBack|lats,biceps|weighted
    machine-row|Рычажная тяга в хаммере|machine|upperBack|lats,biceps|weighted
    straight-arm-pulldown|Пуловер на верхнем блоке|cable|lats|triceps|weighted
    face-pull|Тяга каната к лицу|cable|upperBack|delts|weighted
    barbell-shrug|Шраги со штангой|barbell|upperBack|forearms|weighted
    db-shrug|Шраги с гантелями|dumbbell|upperBack|forearms|weighted
    hyperextension|Гиперэкстензия|bodyweight|lowerBack|glutes,hamstrings|bodyweight
    good-morning|Наклоны со штангой|barbell|lowerBack|hamstrings,glutes|weighted
    overhead-press|Жим штанги стоя|barbell|delts|triceps,abs|weighted
    seated-barbell-press|Жим штанги сидя|barbell|delts|triceps|weighted
    push-press|Швунг жимовой|barbell|delts|triceps,quads|weighted
    db-shoulder-press|Жим гантелей сидя|dumbbell|delts|triceps|weighted
    arnold-press|Жим Арнольда|dumbbell|delts|triceps|weighted
    machine-shoulder-press|Жим вверх в тренажёре|machine|delts|triceps|weighted
    lateral-raise|Махи гантелями в стороны|dumbbell|delts||weighted
    cable-lateral-raise|Махи в сторону на блоке|cable|delts||weighted
    front-raise|Подъём гантелей перед собой|dumbbell|delts|chest|weighted
    rear-delt-fly|Махи гантелями в наклоне|dumbbell|delts|upperBack|weighted
    reverse-pec-deck|Обратная «бабочка»|machine|delts|upperBack|weighted
    upright-row|Тяга штанги к подбородку|barbell|delts|upperBack|weighted
    barbell-curl|Подъём штанги на бицепс|barbell|biceps|forearms|weighted
    ez-curl|Подъём EZ-штанги на бицепс|barbell|biceps|forearms|weighted
    preacher-curl|Сгибание на скамье Скотта|barbell|biceps|forearms|weighted
    db-curl|Подъём гантелей на бицепс|dumbbell|biceps|forearms|weighted
    incline-db-curl|Сгибание гантелей на наклонной|dumbbell|biceps||weighted
    hammer-curl|Молотковые сгибания|dumbbell|biceps|forearms|weighted
    concentration-curl|Концентрированные сгибания|dumbbell|biceps||weighted
    cable-curl|Сгибание рук на нижнем блоке|cable|biceps|forearms|weighted
    machine-curl|Сгибание рук в тренажёре|machine|biceps||weighted
    skull-crusher|Французский жим лёжа|barbell|triceps||weighted
    overhead-triceps|Французский жим гантели сидя|dumbbell|triceps||weighted
    triceps-pushdown|Разгибание рук на блоке|cable|triceps||weighted
    rope-pushdown|Разгибание рук с канатом|cable|triceps||weighted
    cable-overhead-triceps|Разгибание из-за головы на блоке|cable|triceps||weighted
    triceps-kickback|Разгибание руки в наклоне|dumbbell|triceps||weighted
    bench-dips|Обратные отжимания от скамьи|bodyweight|triceps|chest,delts|bodyweight
    diamond-push-up|Отжимания узким упором|bodyweight|triceps|chest|bodyweight
    wrist-curl|Сгибание запястий со штангой|barbell|forearms||weighted
    reverse-curl|Сгибание рук обратным хватом|barbell|forearms|biceps|weighted
    farmer-walk|Прогулка фермера|dumbbell|forearms|upperBack,abs|weighted
    dead-hang|Вис на перекладине|bodyweight|forearms|lats|timed
    back-squat|Приседания со штангой|barbell|quads|glutes,hamstrings,lowerBack|weighted
    front-squat|Фронтальные приседания|barbell|quads|glutes,abs|weighted
    box-squat|Приседания на ящик|barbell|quads|glutes,hamstrings|weighted
    smith-squat|Приседания в Смите|machine|quads|glutes|weighted
    goblet-squat|Кубковые приседания|dumbbell|quads|glutes,abs|weighted
    hack-squat|Гакк-приседания|machine|quads|glutes|weighted
    leg-press|Жим ногами|machine|quads|glutes,hamstrings|weighted
    leg-extension|Разгибание ног сидя|machine|quads||weighted
    bulgarian-split|Болгарские выпады|dumbbell|quads|glutes,hamstrings|weighted
    db-lunge|Выпады с гантелями|dumbbell|quads|glutes,hamstrings|weighted
    walking-lunge|Выпады в ходьбе со штангой|barbell|quads|glutes,hamstrings|weighted
    step-up|Зашагивания на платформу|dumbbell|glutes|quads|weighted
    pistol-squat|Приседания на одной ноге|bodyweight|quads|glutes|bodyweight
    romanian-deadlift|Румынская тяга|barbell|hamstrings|glutes,lowerBack|weighted
    db-romanian-deadlift|Румынская тяга с гантелями|dumbbell|hamstrings|glutes,lowerBack|weighted
    lying-leg-curl|Сгибание ног лёжа|machine|hamstrings|calves|weighted
    seated-leg-curl|Сгибание ног сидя|machine|hamstrings||weighted
    nordic-curl|Скандинавские сгибания|bodyweight|hamstrings|glutes|bodyweight
    hip-thrust|Ягодичный мост со штангой|barbell|glutes|hamstrings|weighted
    glute-bridge|Ягодичный мост без веса|bodyweight|glutes|hamstrings|bodyweight
    cable-kickback|Отведение ноги назад на блоке|cable|glutes|hamstrings|weighted
    hip-abduction|Разведение ног в тренажёре|machine|glutes||weighted
    hip-adduction|Сведение ног в тренажёре|machine|quads|glutes|weighted
    standing-calf|Подъём на носки стоя|machine|calves||weighted
    seated-calf|Подъём на носки сидя|machine|calves||weighted
    leg-press-calf|Подъём на носки в жиме ногами|machine|calves||weighted
    crunch|Скручивания|bodyweight|abs||bodyweight
    cable-crunch|Скручивания на верхнем блоке|cable|abs||weighted
    hanging-leg-raise|Подъём ног в висе|bodyweight|abs|forearms|bodyweight
    lying-leg-raise|Подъём ног лёжа|bodyweight|abs||bodyweight
    ab-wheel|Ролик для пресса|other|abs|lats|bodyweight
    russian-twist|Русские скручивания|bodyweight|abs||bodyweight
    plank|Планка|bodyweight|abs|lowerBack|timed
    side-plank|Боковая планка|bodyweight|abs||timed
    pallof-press|Жим Паллофа|cable|abs||weighted
    kettlebell-swing|Махи гирей|other|glutes|hamstrings,lowerBack,delts|weighted
    power-clean|Взятие штанги на грудь|barbell|upperBack|quads,glutes,delts|weighted
    thruster|Трастеры|barbell|quads|delts,glutes,triceps|weighted
    """

    struct Row { let slug, name: String; let equipment: Equipment; let primary: Muscle; let secondary: [Muscle]; let tracking: Tracking }

    static let rows: [Row] = raw.split(separator: "\n").compactMap { line in
        let p = line.trimmingCharacters(in: .whitespaces).split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard p.count == 6, let eq = Equipment(rawValue: p[2]), let primary = Muscle(rawValue: p[3]), let tr = Tracking(rawValue: p[5]) else { return nil }
        return Row(slug: p[0], name: p[1], equipment: eq, primary: primary,
                   secondary: p[4].split(separator: ",").compactMap { Muscle(rawValue: String($0)) }, tracking: tr)
    }

    /// Стабильный идентификатор из slug: один и тот же после переустановки и в бэкапах.
    static func id(_ slug: String) -> UUID {
        func fnv(_ s: String, _ seed: UInt64) -> UInt64 {
            s.utf8.reduce(seed) { ($0 ^ UInt64($1)) &* 0x100000001b3 }
        }
        let a = fnv(slug, 0xcbf29ce484222325), b = fnv(slug + "#dune", 0x84222325cbf29ce4)
        var bytes = [UInt8]()
        for v in [a, b] { for i in 0..<8 { bytes.append(UInt8(truncatingIfNeeded: v >> (UInt64(i) * 8))) } }
        bytes[6] = (bytes[6] & 0x0F) | 0x50
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }

    static func install(_ context: ModelContext) {
        let existing = Set(((try? context.fetch(FetchDescriptor<Exercise>())) ?? []).map(\.uid))
        for r in rows where !existing.contains(id(r.slug)) {
            context.insert(Exercise(uid: id(r.slug), slug: r.slug, name: r.name, equipment: r.equipment,
                                    primary: r.primary, secondary: r.secondary, tracking: r.tracking))
        }
    }
}

enum ProgramSeed {
    private struct Day { let name: String; let items: [(String, Int, Int, Int)] }
    private struct Plan { let slug, name, detail: String; let days: [Day] }

    private static let plans: [Plan] = [
        Plan(slug: "ppl", name: "Push / Pull / Legs", detail: "Жимы, тяги и ноги в отдельные дни. Подходит для 3–6 тренировок в неделю.", days: [
            Day(name: "Push: грудь, плечи, трицепс", items: [
                ("bench-press", 4, 6, 180), ("db-incline-bench", 3, 10, 120), ("overhead-press", 3, 8, 150),
                ("lateral-raise", 4, 15, 60), ("rope-pushdown", 3, 12, 75), ("cable-overhead-triceps", 3, 12, 75)]),
            Day(name: "Pull: спина, бицепс", items: [
                ("pull-up", 4, 8, 150), ("barbell-row", 4, 8, 150), ("seated-row", 3, 10, 120),
                ("face-pull", 3, 15, 60), ("barbell-curl", 3, 10, 90), ("hammer-curl", 3, 12, 75)]),
            Day(name: "Legs: ноги и пресс", items: [
                ("back-squat", 4, 6, 180), ("romanian-deadlift", 3, 8, 150), ("leg-press", 3, 12, 120),
                ("lying-leg-curl", 3, 12, 90), ("standing-calf", 4, 15, 60), ("hanging-leg-raise", 3, 12, 60)])
        ]),
        Plan(slug: "upper-lower", name: "Верх / Низ", detail: "Четыре дня: два на верх и два на низ, сила чередуется с объёмом.", days: [
            Day(name: "Верх A: сила", items: [
                ("bench-press", 4, 5, 180), ("barbell-row", 4, 6, 150), ("overhead-press", 3, 8, 150),
                ("lat-pulldown", 3, 10, 120), ("ez-curl", 3, 10, 75), ("skull-crusher", 3, 10, 75)]),
            Day(name: "Низ A: присед", items: [
                ("back-squat", 4, 5, 180), ("romanian-deadlift", 3, 8, 150), ("leg-extension", 3, 12, 90),
                ("seated-leg-curl", 3, 12, 90), ("standing-calf", 4, 12, 60)]),
            Day(name: "Верх B: объём", items: [
                ("db-incline-bench", 4, 10, 120), ("pull-up", 4, 8, 150), ("db-shoulder-press", 3, 10, 120),
                ("chest-supported-row", 3, 12, 90), ("lateral-raise", 4, 15, 60), ("rope-pushdown", 3, 12, 60)]),
            Day(name: "Низ B: тяга", items: [
                ("deadlift", 3, 5, 210), ("bulgarian-split", 3, 10, 120), ("leg-press", 3, 12, 120),
                ("hip-thrust", 3, 10, 120), ("plank", 3, 60, 60)])
        ]),
        Plan(slug: "full-body", name: "Full Body", detail: "Всё тело за тренировку, три раза в неделю. Хороший старт и поддержание формы.", days: [
            Day(name: "Full Body A", items: [
                ("back-squat", 3, 6, 180), ("bench-press", 3, 6, 180), ("barbell-row", 3, 8, 150),
                ("lateral-raise", 3, 15, 60), ("plank", 3, 45, 60)]),
            Day(name: "Full Body B", items: [
                ("deadlift", 3, 5, 210), ("overhead-press", 3, 8, 150), ("lat-pulldown", 3, 10, 120),
                ("db-lunge", 3, 10, 90), ("db-curl", 3, 12, 60)]),
            Day(name: "Full Body C", items: [
                ("leg-press", 3, 10, 150), ("db-incline-bench", 3, 10, 120), ("seated-row", 3, 10, 120),
                ("romanian-deadlift", 3, 8, 150), ("rope-pushdown", 3, 12, 60)])
        ])
    ]

    static func install(_ context: ModelContext) {
        let existing = Set(((try? context.fetch(FetchDescriptor<Program>())) ?? []).map(\.uid))
        for (n, plan) in plans.enumerated() where !existing.contains(ExerciseSeed.id("program-" + plan.slug)) {
            let p = Program(uid: ExerciseSeed.id("program-" + plan.slug), name: plan.name, detail: plan.detail, order: n, isActive: n == 0, isBuiltIn: true)
            context.insert(p)
            for (d, day) in plan.days.enumerated() {
                let pd = ProgramDay(uid: ExerciseSeed.id("day-\(plan.slug)-\(d)"), name: day.name, order: d)
                context.insert(pd)
                pd.program = p
                for (i, item) in day.items.enumerated() {
                    let t = TemplateItem(order: i, exerciseID: ExerciseSeed.id(item.0), sets: item.1, reps: item.2, restSeconds: item.3)
                    context.insert(t)
                    t.day = pd
                }
            }
        }
    }
}

enum Bootstrap {
    private static let key = "dunelift.seed.version"
    private static let version = 1

    static func run(_ context: ModelContext, force: Bool = false) {
        // Пустая база важнее флага: настройки и хранилище могут разойтись.
        let isEmpty = ((try? context.fetchCount(FetchDescriptor<Exercise>())) ?? 0) == 0
        guard force || isEmpty || UserDefaults.standard.integer(forKey: key) < version else { return }
        ExerciseSeed.install(context)
        ProgramSeed.install(context)
        do {
            try context.save()
            UserDefaults.standard.set(version, forKey: key)
        } catch {
            context.rollback()
        }
    }
}
