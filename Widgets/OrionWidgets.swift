import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

private let cian = Color(red: 0.37, green: 0.86, blue: 0.95)
private let fondo = Color(red: 0.004, green: 0.016, blue: 0.031)

@main
struct OrionWidgets: WidgetBundle {
    var body: some Widget {
        AccesoWidget()
        PresenciaWidget()
        ControlEscuchar()
        ControlRed()
        ControlInforme()
    }
}

/// La esfera de puntos, quieta: el sistema dibuja una imagen, no una animación.
struct Esfera: View {
    var puntos = 260
    var color = cian

    var body: some View {
        Canvas { g, t in
            let r = min(t.width, t.height) / 2 * 0.86
            let c = CGPoint(x: t.width / 2, y: t.height / 2)
            for i in 0..<puntos {
                let y = 1 - 2 * (Double(i) + 0.5) / Double(puntos)
                let a = Double(i) * 2.399963
                let s = (1 - y * y).squareRoot()
                let x = cos(a) * s
                let z = sin(a) * s
                guard z > -0.25 else { continue }
                let d = max(0.6, r * 0.034 * (0.7 + 0.5 * z))
                let p = CGRect(x: c.x + x * r - d / 2, y: c.y + y * r - d / 2, width: d, height: d)
                g.fill(Path(ellipseIn: p), with: .color(color.opacity(0.3 + 0.7 * max(0, z))))
            }
            let anillo = CGRect(x: c.x - r * 1.12, y: c.y - r * 1.12, width: r * 2.24, height: r * 2.24)
            g.stroke(Path(ellipseIn: anillo), with: .color(color.opacity(0.35)), lineWidth: 1)
        }
        .accessibilityHidden(true)
    }
}

// MARK: Pantalla de inicio y pantalla de bloqueo

struct Momento: TimelineEntry { let date: Date }

struct Proveedor: TimelineProvider {
    func placeholder(in context: Context) -> Momento { Momento(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (Momento) -> Void) { completion(Momento(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Momento>) -> Void) {
        completion(Timeline(entries: [Momento(date: .now)], policy: .never))
    }
}

struct AccesoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "es.orion.acceso", provider: Proveedor()) { _ in AccesoVista() }
            .configurationDisplayName("ORION")
            .description("Acceso directo a la escucha, la red neuronal y el informe.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    }
}

struct AccesoVista: View {
    @Environment(\.widgetFamily) private var familia

    var body: some View {
        switch familia {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Esfera(puntos: 90, color: .white).padding(4)
            }
            .widgetURL(URL(string: "orion://orden?x=escucha"))
            .accessibilityLabel("Hablar con ORION")
            .containerBackground(.clear, for: .widget)
        case .systemMedium:
            HStack(spacing: 16) {
                Button(intent: EscucharIntent()) { Esfera() }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Hablar con ORION")
                VStack(alignment: .leading, spacing: 0) {
                    fila("Escuchar", EscucharIntent())
                    fila("Red neuronal", RedIntent())
                    fila("Informe del día", InformeIntent())
                }
                .frame(maxWidth: .infinity)
            }
            .containerBackground(fondo, for: .widget)
        default:
            Esfera()
                .widgetURL(URL(string: "orion://orden?x=escucha"))
                .accessibilityLabel("Hablar con ORION")
                .containerBackground(fondo, for: .widget)
        }
    }

    private func fila(_ t: String, _ i: some AppIntent) -> some View {
        Button(intent: i) {
            Text(t)
                .font(.system(size: 16))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: Isla dinámica y actividad en directo

struct Cuenta: View {
    let e: OrionAtributos.ContentState

    var body: some View {
        if let f = e.fin, f > .now {
            Text(timerInterval: min(e.inicio ?? .now, f)...f, countsDown: true)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        } else {
            Text(e.estado)
        }
    }
}

struct PresenciaWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: OrionAtributos.self) { c in
            HStack(spacing: 14) {
                Esfera(puntos: 150).frame(width: 54, height: 54)
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.state.titulo.isEmpty ? "ORION" : c.state.titulo).font(.system(size: 17)).lineLimit(1)
                    if c.state.fin != nil { Text(c.state.estado).font(.system(size: 14)).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 8)
                Cuenta(e: c.state).font(.system(size: c.state.fin == nil ? 16 : 28, weight: .light)).foregroundStyle(cian).frame(maxWidth: 120, alignment: .trailing)
            }
            .foregroundStyle(.white)
            .padding(16)
            .activityBackgroundTint(fondo.opacity(0.75))
            .activitySystemActionForegroundColor(cian)
            .widgetURL(URL(string: "orion://orden?x=terminal"))
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Esfera(puntos: 150).frame(width: 52, height: 52) }
                DynamicIslandExpandedRegion(.trailing) {
                    Cuenta(e: c.state).font(.system(size: c.state.fin == nil ? 16 : 26, weight: .light)).foregroundStyle(cian).frame(maxWidth: 110, minHeight: 52, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(c.state.titulo.isEmpty ? "ORION" : c.state.titulo).font(.system(size: 16)).lineLimit(1).frame(minHeight: 52)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 12) {
                        Button(intent: EscucharIntent()) { Text("Hablar").frame(maxWidth: .infinity, minHeight: 32) }
                        Button(intent: PararIntent()) { Text("Detener").frame(maxWidth: .infinity, minHeight: 32) }
                    }
                    .tint(cian)
                }
            } compactLeading: {
                Esfera(puntos: 70).frame(width: 22, height: 22)
            } compactTrailing: {
                Cuenta(e: c.state).font(.system(size: 14)).foregroundStyle(cian).lineLimit(1).frame(maxWidth: 56)
            } minimal: {
                Esfera(puntos: 70)
            }
            .keylineTint(cian)
            .widgetURL(URL(string: "orion://orden?x=terminal"))
        }
    }
}

// MARK: Centro de control, pantalla de bloqueo y botón de acción

struct ControlEscuchar: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "es.orion.control.escuchar") {
            ControlWidgetButton(action: EscucharIntent()) { Label("Hablar con ORION", systemImage: "circle.hexagongrid") }
        }
        .displayName("Hablar con ORION")
        .description("Abre ORION a la escucha.")
    }
}

struct ControlRed: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "es.orion.control.red") {
            ControlWidgetButton(action: RedIntent()) { Label("Red neuronal", systemImage: "point.3.connected.trianglepath.dotted") }
        }
        .displayName("Red neuronal")
        .description("Abre la red neuronal de ORION.")
    }
}

struct ControlInforme: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "es.orion.control.informe") {
            ControlWidgetButton(action: InformeIntent()) { Label("Informe del día", systemImage: "text.alignleft") }
        }
        .displayName("Informe del día")
        .description("Abre ORION y da el informe del día.")
    }
}
