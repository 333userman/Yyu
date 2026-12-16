import SwiftUI
import UniformTypeIdentifiers

private let api = URL(string: "https://gmail-busniess-1.onrender.com")!

struct AppItem: Decodable, Identifiable {
    let id: String
    let name: String
    let category: String
    let developer: String
    let description: String
    let url: String
    let icon: String
    let color: String
}
struct AppsResponse: Decodable { let items: [AppItem] }
struct HealthResponse: Decodable { let ok: Bool; let service: String?; let version: String? }

enum Tab: String, CaseIterable {
    case home = "Главная", catalog = "Каталог", scanner = "Сканер", device = "Устройство"
    var symbol: String {
        switch self {
        case .home: return "square.grid.2x2.fill"
        case .catalog: return "square.stack.3d.up.fill"
        case .scanner: return "shield.lefthalf.filled"
        case .device: return "iphone"
        }
    }
}

struct ContentView: View {
    @State private var tab: Tab = .home
    @State private var apps: [AppItem] = []
    @State private var search = ""
    @State private var serverState = "Проверяем сервер…"
    @State private var selectedFile: URL?
    @State private var scanText = "Выбери IPA-файл для проверки."
    @State private var scanning = false
    @State private var showPicker = false
    @State private var errorText: String?

    private let bg = Color(red: 0.025, green: 0.04, blue: 0.055)
    private let green = Color(red: 0.20, green: 0.95, blue: 0.58)
    private let cyan = Color(red: 0.20, green: 0.78, blue: 1.0)

    var body: some View {
        ZStack {
            bg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                Group {
                    switch tab {
                    case .home: home
                    case .catalog: catalog
                    case .scanner: scanner
                    case .device: device
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                bottomBar
            }
        }
        .preferredColorScheme(.dark)
        .task { await loadApps(); await checkServer() }
        .fileImporter(isPresented: $showPicker, allowedContentTypes: [UTType(filenameExtension: "ipa") ?? .archive], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls): selectedFile = urls.first; scanText = urls.first?.lastPathComponent ?? "Файл выбран"
            case .failure(let error): errorText = error.localizedDescription
            }
        }
        .alert("AppVault", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
            Button("OK", role: .cancel) { errorText = nil }
        } message: { Text(errorText ?? "") }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("APPVAULT").font(.system(size: 23, weight: .black, design: .rounded)).tracking(2)
                Text("iOS APP CENTER").font(.system(size: 9, weight: .bold, design: .monospaced)).tracking(2).foregroundStyle(cyan)
            }
            Spacer()
            Circle().fill(serverState.contains("Онлайн") ? green : .orange).frame(width: 8, height: 8)
            Text(serverState).font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.65))
        }.padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 15)
    }

    private var home: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 26).fill(LinearGradient(colors: [Color(red: 0.03, green: 0.22, blue: 0.16), Color(red: 0.02, green: 0.12, blue: 0.20)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Circle().fill(green.opacity(0.18)).frame(width: 180).blur(radius: 35).offset(x: 210, y: -35)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("ТВОЯ БИБЛИОТЕКА").font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(2).foregroundStyle(green)
                        Text("Приложения\nпод контролем.").font(.system(size: 31, weight: .bold, design: .rounded))
                        Text("Каталог, загрузка IPA и проверка файлов в одном месте.").font(.system(size: 14)).foregroundStyle(.white.opacity(0.7))
                        Button { tab = .catalog } label: { Label("Открыть каталог", systemImage: "arrow.right").font(.system(size: 13, weight: .bold)).padding(.horizontal, 16).padding(.vertical, 11).background(green, in: Capsule()).foregroundStyle(.black) }
                    }.padding(22)
                }.frame(height: 245)
                HStack(spacing: 12) {
                    statCard("КАТАЛОГ", "\(apps.count)", "square.grid.2x2", green)
                    statCard("СКАНЕР", "IPA", "shield.lefthalf.filled", cyan)
                }
                sectionTitle("БЫСТРЫЕ ДЕЙСТВИЯ")
                actionRow("Проверить IPA", "Загрузи файл для серверного анализа", "shield.lefthalf.filled") { tab = .scanner }
                actionRow("Найти приложение", "Поиск по каталогу AppVault", "magnifyingglass") { tab = .catalog }
                Text("Проверка не гарантирует безопасность файла. Установка сторонних IPA ограничена правилами iOS.").font(.system(size: 11)).foregroundStyle(.white.opacity(0.45)).padding(.top, 5)
            }.padding(18)
        }
    }

    private var catalog: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(green)
                TextField("Поиск приложений", text: $search).tint(green)
            }.padding(13).background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14)).padding(.horizontal, 18)
            if apps.isEmpty {
                ProgressView("Загружаем каталог…").tint(green).frame(maxHeight: .infinity)
            } else {
                List(filteredApps) { app in
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 13).fill(green.opacity(0.14)).frame(width: 46, height: 46)
                            .overlay(Text(app.icon).font(.system(size: 17, weight: .bold)).foregroundStyle(green))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(app.name).font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                            Text("\(app.category) · \(app.developer)").font(.system(size: 11)).foregroundStyle(.white.opacity(0.5)).lineLimit(1)
                        }
                        Spacer()
                        Button { openStore(app.url) } label: { Image(systemName: "arrow.up.right").foregroundStyle(cyan).padding(8) }
                    }.listRowBackground(bg)
                }.scrollContentBackground(.hidden).listStyle(.plain)
            }
        }.padding(.top, 8)
    }

    private var scanner: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                sectionTitle("СТАТИЧЕСКИЙ АНАЛИЗ IPA")
                Text("Выбери IPA-файл. AppVault отправит его на сервер Render для проверки структуры и доступных движков.").font(.system(size: 13)).foregroundStyle(.white.opacity(0.65))
                Button { showPicker = true } label: {
                    VStack(spacing: 10) {
                        Image(systemName: "doc.badge.plus").font(.system(size: 34)).foregroundStyle(green)
                        Text(selectedFile?.lastPathComponent ?? "Выбрать IPA-файл").font(.system(size: 14, weight: .bold))
                        Text("Файл до 200 МБ").font(.system(size: 11)).foregroundStyle(.white.opacity(0.45))
                    }.frame(maxWidth: .infinity).padding(.vertical, 28).background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 20)).overlay(RoundedRectangle(cornerRadius: 20).stroke(green.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [6])))
                }.buttonStyle(.plain)
                Button(action: scan) {
                    HStack { if scanning { ProgressView().tint(.black) }; Text(scanning ? "Проверяем…" : "Начать проверку").fontWeight(.bold) }
                        .frame(maxWidth: .infinity).padding(15).background(green, in: RoundedRectangle(cornerRadius: 14)).foregroundStyle(.black)
                }.disabled(selectedFile == nil || scanning)
                VStack(alignment: .leading, spacing: 8) {
                    Text("РЕЗУЛЬТАТ").font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(2).foregroundStyle(cyan)
                    Text(scanText).font(.system(size: 13)).foregroundStyle(.white.opacity(0.8)).textSelection(.enabled)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(16).background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
                Text("Важно: отсутствие обнаружений не доказывает безопасность. Сканер не устанавливает приложение и не запускает его динамически.").font(.system(size: 11)).foregroundStyle(.orange.opacity(0.85))
            }.padding(18)
        }
    }

    private var device: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("МОЁ УСТРОЙСТВО")
            infoRow("Модель", UIDevice.current.model)
            infoRow("Система", "iOS \(UIDevice.current.systemVersion)")
            infoRow("Имя устройства", UIDevice.current.name)
            infoRow("Приложение", "AppVault iOS")
            Text("iOS не разрешает стороннему приложению управлять установкой любых IPA или читать список всех установленных приложений.").font(.system(size: 12)).foregroundStyle(.white.opacity(0.55)).padding(.top, 10)
            Spacer()
        }.padding(20)
    }

    private var bottomBar: some View {
        HStack {
            ForEach(Tab.allCases, id: \.self) { item in
                Button { tab = item } label: {
                    VStack(spacing: 5) {
                        Image(systemName: item.symbol).font(.system(size: 17, weight: .semibold))
                        Text(item.rawValue).font(.system(size: 9, weight: .semibold))
                    }.foregroundStyle(tab == item ? green : .white.opacity(0.42)).frame(maxWidth: .infinity).padding(.vertical, 10)
                }
            }
        }.background(Color.black.opacity(0.35)).overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.08)).frame(height: 1) }
    }

    private var filteredApps: [AppItem] {
        search.isEmpty ? apps : apps.filter { $0.name.localizedCaseInsensitiveContains(search) || $0.category.localizedCaseInsensitiveContains(search) }
    }

    private func statCard(_ title: String, _ value: String, _ icon: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon).foregroundStyle(tint)
            Text(value).font(.system(size: 24, weight: .bold, design: .rounded))
            Text(title).font(.system(size: 9, weight: .bold, design: .monospaced)).tracking(1).foregroundStyle(.white.opacity(0.5))
        }.frame(maxWidth: .infinity, alignment: .leading).padding(16).background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
    }
    private func sectionTitle(_ title: String) -> some View { Text(title).font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(2).foregroundStyle(green) }
    private func actionRow(_ title: String, _ subtitle: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).foregroundStyle(green).frame(width: 42, height: 42).background(green.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 4) { Text(title).foregroundStyle(.white).fontWeight(.bold); Text(subtitle).foregroundStyle(.white.opacity(0.5)).font(.system(size: 11)) }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.white.opacity(0.35))
            }.padding(13).background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16))
        }.buttonStyle(.plain)
    }
    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack { Text(title).foregroundStyle(.white.opacity(0.55)); Spacer(); Text(value).foregroundStyle(.white).fontWeight(.medium) }.padding(14).background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 13))
    }
    private func openStore(_ string: String) {
        guard let url = URL(string: string) else { return }
        UIApplication.shared.open(url)
    }
    @MainActor private func loadApps() async {
        do {
            let (data, _) = try await URLSession.shared.data(from: api.appendingPathComponent("api/apps"))
            apps = try JSONDecoder().decode(AppsResponse.self, from: data).items
        } catch { errorText = "Не удалось загрузить каталог: \(error.localizedDescription)" }
    }
    @MainActor private func checkServer() async {
        do {
            let (data, _) = try await URLSession.shared.data(from: api.appendingPathComponent("api/health"))
            let health = try JSONDecoder().decode(HealthResponse.self, from: data)
            serverState = health.ok ? "Сервер онлайн" : "Сервер недоступен"
        } catch { serverState = "Нет связи с сервером" }
    }
    private func scan() {
        guard let file = selectedFile else { return }
        scanning = true
        scanText = "Отправляем файл на сервер…"
        Task {
            defer { Task { @MainActor in scanning = false } }
            do {
                let allowed = file.startAccessingSecurityScopedResource()
                defer { if allowed { file.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: file)
                var request = URLRequest(url: api.appendingPathComponent("api/scan"))
                request.httpMethod = "POST"
                let boundary = "Boundary-\(UUID().uuidString)"
                request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
                var body = Data()
                body.append("--\(boundary)\r\n".data(using: .utf8)!)
                body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(file.lastPathComponent)\"\r\n".data(using: .utf8)!)
                body.append("Content-Type: application/octet-stream\r\n\r\n".data(using: .utf8)!)
                body.append(data)
                body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)
                request.httpBody = body
                let (responseData, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    throw NSError(domain: "AppVault", code: 1, userInfo: [NSLocalizedDescriptionKey: String(data: responseData, encoding: .utf8) ?? "Ошибка сервера"])
                }
                let pretty = (try? JSONSerialization.jsonObject(with: responseData)).flatMap { obj -> String? in
                    guard let d = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]) else { return nil }
                    return String(data: d, encoding: .utf8)
                } ?? "Проверка завершена."
                await MainActor.run { scanText = pretty }
            } catch {
                await MainActor.run { scanText = "Ошибка: \(error.localizedDescription)" }
            }
        }
    }
}
