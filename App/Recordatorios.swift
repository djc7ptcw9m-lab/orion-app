import EventKit
import Foundation

/// Los avisos con hora, también en la lista «ORION» de Recordatorios de Apple: iCloud los lleva a todos los dispositivos
/// y suenan aunque ORION esté cerrado. Solo si la persona lo activa. Los crea el equipo donde nació cada aviso.
@MainActor
final class Recordatorios {
    static let compartido = Recordatorios()
    private let tienda = EKEventStore()
    private let ajustes = UserDefaults.standard

    var activo: Bool { ajustes.bool(forKey: "recordatorios") && EKEventStore.authorizationStatus(for: .reminder) == .fullAccess }

    func pon(_ si: Bool) async throws {
        if si, (try? await tienda.requestFullAccessToReminders()) != true {
            throw Fallo("avisos|Falta permiso. Actívalo en Ajustes, Privacidad y seguridad, Recordatorios.")
        }
        if !si, let l = lista(crear: false) {
            for r in await todos(l) where r.url?.scheme == "orion" && !r.isCompleted { try? tienda.remove(r, commit: false) }
            try? tienda.commit()
        }
        ajustes.set(si, forKey: "recordatorios")
        Avisos.programa(Datos.compartido.lista("items"))
    }

    private func lista(crear: Bool) -> EKCalendar? {
        if let l = tienda.calendars(for: .reminder).first(where: { $0.title == "ORION" && $0.allowsContentModifications }) { return l }
        guard crear, let origen = tienda.defaultCalendarForNewReminders()?.source else { return nil }
        let l = EKCalendar(for: .reminder, eventStore: tienda)
        l.title = "ORION"
        l.source = origen
        return (try? tienda.saveCalendar(l, commit: true)) == nil ? nil : l
    }

    private func todos(_ l: EKCalendar) async -> [EKReminder] {
        await withCheckedContinuation { k in
            tienda.fetchReminders(matching: tienda.predicateForReminders(in: [l])) { k.resume(returning: $0 ?? []) }
        }
    }

    /// Deja la lista de Apple igual que los avisos de ORION. Devuelve los que ya avisan por esa vía.
    func cuadra(_ items: [[String: Any]]) async -> Set<String> {
        guard activo, let l = lista(crear: true) else { return [] }
        let datos = Datos.compartido
        let yo = datos.equipo
        var hay: [String: EKReminder] = [:]
        for r in await todos(l) {
            guard let u = r.url, u.scheme == "orion", u.host == "aviso", u.pathComponents.count == 3 else { continue }
            hay[u.pathComponents[2]] = r
        }
        var cubiertos = Set<String>()
        var vivos = Set<String>()
        var hechos: [String] = []
        for i in items {
            guard let id = i["id"] as? String, let texto = i["text"] as? String, let ms = (i["due"] as? NSNumber)?.doubleValue else { continue }
            vivos.insert(id)
            let hecho = (i["done"] as? Bool) == true
            let rep = i["rep"] as? String
            if let r = hay[id] {
                if hecho {
                    if !r.isCompleted {
                        r.isCompleted = true
                        try? tienda.save(r, commit: false)
                    }
                    continue
                }
                if r.isCompleted, rep == nil {
                    // Se ha marcado en la app de Apple o en el reloj.
                    hechos.append(id)
                    continue
                }
                cubiertos.insert(id)
                let f = Date(timeIntervalSince1970: ms / 1000)
                let puesta = r.dueDateComponents.flatMap { Calendar.current.date(from: $0) }
                if r.title != texto || (rep == nil && abs((puesta ?? .distantPast).timeIntervalSince(f)) >= 60) {
                    r.title = texto
                    if rep == nil { fecha(r, f) }
                    try? tienda.save(r, commit: false)
                }
                continue
            }
            let temporal = (i["tm"] as? Bool) == true
            let f = Date(timeIntervalSince1970: ms / 1000)
            guard !hecho, !temporal, (i["fired"] as? Bool) != true, f > Date(), i["e"] as? String == yo, !datos.esTrabajo(texto) else { continue }
            let r = EKReminder(eventStore: tienda)
            r.calendar = l
            r.title = texto
            r.url = URL(string: "orion://aviso/\(yo)/\(id)")
            fecha(r, f)
            if let rep, let g = regla(rep) { r.addRecurrenceRule(g) }
            if (try? tienda.save(r, commit: false)) != nil { cubiertos.insert(id) }
        }
        // Solo se quita lo que este equipo creó o lo que consta como borrado: lo demás puede no haber llegado aún.
        for (id, r) in hay where !vivos.contains(id) && !r.isCompleted {
            if r.url?.pathComponents[1] == yo || datos.borrado("lists/items/" + id) { try? tienda.remove(r, commit: false) }
        }
        do { try tienda.commit() } catch { return [] }
        if !hechos.isEmpty { datos.completa(hechos) }
        return cubiertos
    }

    private func fecha(_ r: EKReminder, _ f: Date) {
        r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: f)
        r.alarms?.forEach { r.removeAlarm($0) }
        r.addAlarm(EKAlarm(absoluteDate: f))
    }

    private func regla(_ rep: String) -> EKRecurrenceRule? {
        switch rep {
        case "diario": return EKRecurrenceRule(recurrenceWith: .daily, interval: 1, end: nil)
        case "semanal": return EKRecurrenceRule(recurrenceWith: .weekly, interval: 1, end: nil)
        case "mensual": return EKRecurrenceRule(recurrenceWith: .monthly, interval: 1, end: nil)
        case "laborables":
            let d: [EKWeekday] = [.monday, .tuesday, .wednesday, .thursday, .friday]
            return EKRecurrenceRule(recurrenceWith: .weekly, interval: 1, daysOfTheWeek: d.map { EKRecurrenceDayOfWeek($0) }, daysOfTheMonth: nil, monthsOfTheYear: nil, weeksOfTheYear: nil, daysOfTheYear: nil, setPositions: nil, end: nil)
        default: return nil
        }
    }
}
