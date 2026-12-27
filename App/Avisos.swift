import Foundation
import UserNotifications

/// Los avisos quedan en manos de iOS: llegan aunque ORION esté cerrado y sin internet.
final class Avisos: NSObject, UNUserNotificationCenterDelegate {
    static let compartido = Avisos()
    private static var tanda = 0
    private static var cola: Task<Void, Never>?

    @MainActor
    static func programa(_ items: [[String: Any]]) {
        tanda += 1
        let mia = tanda
        // De una en una: dos a la vez podrían crear el mismo recordatorio dos veces.
        let antes = cola
        cola = Task {
            await antes?.value
            guard mia == tanda else { return }
            let ya = await Recordatorios.compartido.cuadra(items)
            guard mia == tanda else { return }
            notifica(items.filter { !ya.contains($0["id"] as? String ?? "") }, mia)
        }
    }

    @MainActor
    private static func notifica(_ items: [[String: Any]], _ mia: Int) {
        let c = UNUserNotificationCenter.current()
        c.delegate = compartido
        let ahora = Date()
        // iOS admite 64 avisos pendientes por app: van los más próximos.
        var l: [(String, Date, String)] = []
        for i in items {
            guard let id = i["id"] as? String, let t = i["text"] as? String, let ms = (i["due"] as? NSNumber)?.doubleValue else { continue }
            if (i["done"] as? Bool) == true || (i["fired"] as? Bool) == true { continue }
            var f = Date(timeIntervalSince1970: ms / 1000)
            let rep = i["rep"] as? String
            var veces = 0
            while veces < (rep == nil ? 1 : 7), l.count < 400 {
                if f > ahora { l.append((id + "-\(veces)", f, t)) }
                veces += 1
                guard let rep, let s = siguiente(f, rep) else { break }
                f = s
            }
        }
        let elegidos = Array(l.sorted { $0.1 < $1.1 }.prefix(50)) + informes(items)
        Task {
            if !elegidos.isEmpty { _ = try? await c.requestAuthorization(options: [.alert, .sound]) }
            guard mia == tanda else { return }
            c.removeAllPendingNotificationRequests()
            for (id, f, t) in elegidos {
                let n = UNMutableNotificationContent()
                n.title = "Orión"
                n.body = t
                n.sound = .default
                n.interruptionLevel = .active
                let g = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: f)
                try? await c.add(UNNotificationRequest(identifier: id, content: n, trigger: UNCalendarNotificationTrigger(dateMatching: g, repeats: false)))
            }
        }
    }

    /// El informe diario, para los próximos siete días, con lo que ya se sabe de cada uno.
    @MainActor
    private static func informes(_ items: [[String: Any]]) -> [(String, Date, String)] {
        let hora = Datos.compartido.horaInforme.split(separator: ":").compactMap { Int($0) }
        guard hora.count == 2 else { return [] }
        let c = Calendar.current
        return (0..<7).compactMap { n in
            guard let dia = c.date(byAdding: .day, value: n, to: c.startOfDay(for: Date())),
                  let f = c.date(bySettingHour: hora[0], minute: hora[1], second: 0, of: dia), f > Date() else { return nil }
            let l = items.filter { i in
                guard (i["done"] as? Bool) != true, (i["tm"] as? Bool) != true, let ms = (i["due"] as? NSNumber)?.doubleValue else { return false }
                return c.isDate(Date(timeIntervalSince1970: ms / 1000), inSameDayAs: dia)
            }.compactMap { $0["text"] as? String }
            let t = l.isEmpty ? "Su informe está listo. Toque para oírlo." : "Hoy: " + l.prefix(4).joined(separator: ", ") + ". Toque para oír el informe."
            return ("informe-\(n)", f, t)
        }
    }

    private static func siguiente(_ f: Date, _ rep: String) -> Date? {
        let c = Calendar.current
        switch rep {
        case "diario": return c.date(byAdding: .day, value: 1, to: f)
        case "semanal": return c.date(byAdding: .day, value: 7, to: f)
        case "mensual": return c.date(byAdding: .month, value: 1, to: f)
        case "laborables":
            var s = f
            repeat { s = c.date(byAdding: .day, value: 1, to: s) ?? s.addingTimeInterval(86400) } while c.isDateInWeekend(s)
            return s
        default: return nil
        }
    }

    /// Al tocar el informe, ORION lo dice.
    func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
        if r.notification.request.identifier.hasPrefix("informe") { await Orion.compartido.pideInforme() }
    }

    /// Con ORION a la vista, el aviso lo dice él mismo.
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [] }
}
