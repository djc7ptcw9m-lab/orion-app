import SwiftUI

/// Registro de conversaciones y red de conceptos que se repiten en ellas.
struct RegistroVista: View {
    @ObservedObject var almacen: Almacen
    @Environment(\.dismiss) private var cerrar
    @State private var busca = ""
    @State private var enRed = true

    private var lista: [Turno] {
        let todos = Array(almacen.turnos.reversed())
        let b = busca.trimmingCharacters(in: .whitespaces)
        guard !b.isEmpty else { return todos }
        return todos.filter { ($0.pregunta + " " + $0.respuesta).range(of: b, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Vista", selection: $enRed) {
                    Text("Red neuronal").tag(true)
                    Text("Registro").tag(false)
                }
                .pickerStyle(.segmented)
                .padding()
                if almacen.turnos.isEmpty {
                    ContentUnavailableView("Aún no hay nada", systemImage: "circle.hexagongrid", description: Text("Cada pregunta y su respuesta quedarán guardadas aquí."))
                } else if enRed {
                    RedVista(red: Red(almacen.turnos)) { c in
                        busca = c
                        enRed = false
                    }
                } else {
                    registro
                }
            }
            .navigationTitle("Memoria")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Listo") { cerrar() } } }
        }
        .preferredColorScheme(.dark)
    }

    private var registro: some View {
        List {
            ForEach(lista) { t in
                VStack(alignment: .leading, spacing: 6) {
                    Text(t.pregunta).font(.headline)
                    Text(t.respuesta).textSelection(.enabled)
                    Text(t.fecha.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
            .onDelete { s in
                let ids = Set(s.map { lista[$0].id })
                almacen.turnos.removeAll { ids.contains($0.id) }
            }
        }
        .searchable(text: $busca, prompt: "Buscar")
    }
}

struct Red {
    struct Nodo: Identifiable {
        let id: String
        let peso: Int
        let x: Double
        let y: Double
    }

    let nodos: [Nodo]
    let enlaces: [(Int, Int)]

    init(_ turnos: [Turno]) {
        let grupos = turnos.suffix(300).map { Palabras.de($0.pregunta) }
        var cuenta: [String: Int] = [:]
        for g in grupos { for p in g { cuenta[p, default: 0] += 1 } }
        let mejores = cuenta.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.prefix(32)
        var indice: [String: Int] = [:]
        var n: [Nodo] = []
        for (i, e) in mejores.enumerated() {
            // Espiral áurea: lo más hablado queda en el centro y nada se solapa.
            let radio = (Double(i) + 0.35).squareRoot() / 32.0.squareRoot() * 0.46
            let giro = Double(i) * 2.39996
            n.append(Nodo(id: e.key, peso: e.value, x: 0.5 + radio * cos(giro), y: 0.5 + radio * sin(giro)))
            indice[e.key] = i
        }
        var vistos = Set<Int>()
        var l: [(Int, Int)] = []
        for g in grupos {
            let s = g.compactMap { indice[$0] }.sorted()
            for a in 0..<s.count {
                for b in (a + 1)..<max(a + 1, s.count) where vistos.insert(s[a] * 100 + s[b]).inserted {
                    l.append((s[a], s[b]))
                }
            }
        }
        nodos = n
        enlaces = l
    }
}

struct RedVista: View {
    let red: Red
    let alTocar: (String) -> Void
    private let azul = Color(red: 0.42, green: 0.77, blue: 1)

    var body: some View {
        GeometryReader { g in
            ZStack {
                Canvas { c, t in
                    for (a, b) in red.enlaces {
                        var p = Path()
                        p.move(to: punto(red.nodos[a], t))
                        p.addLine(to: punto(red.nodos[b], t))
                        c.stroke(p, with: .color(azul.opacity(0.28)), lineWidth: 1)
                    }
                }
                ForEach(red.nodos) { n in
                    Button { alTocar(n.id) } label: {
                        VStack(spacing: 3) {
                            Circle().fill(.white)
                                .frame(width: tam(n), height: tam(n))
                                .shadow(color: azul, radius: 10)
                            Text(n.id).font(.caption2).foregroundStyle(.white.opacity(0.85))
                        }
                        .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .position(punto(n, g.size))
                }
            }
        }
        .padding(28)
        .background(Color.black)
    }

    private func tam(_ n: Red.Nodo) -> CGFloat { CGFloat(min(20, 6 + n.peso * 2)) }
    private func punto(_ n: Red.Nodo, _ t: CGSize) -> CGPoint { CGPoint(x: n.x * t.width, y: n.y * t.height) }
}
