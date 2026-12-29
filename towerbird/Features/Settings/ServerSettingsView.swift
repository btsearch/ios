import SwiftUI

struct ServerSettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.switchServer) private var switchServer
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = SettingsIcon.baseSize
    @State private var address = ""
    @State private var newClientID = ""
    @State private var clientID = ""
    @State private var isConnecting = false
    @State private var errorMessage: String?
    @State private var pending: Server?
    @State private var known: [Server] = []
    @FocusState private var focus: Field?

    private enum Field { case address, clientID, currentClientID }

    private var typedClientID: String { clientID.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var isClientIDChanged: Bool { typedClientID != (app.server.clientID ?? "") }

    var body: some View {
        let current = app.server

        Form {
            serverSection(current)
            if !current.isOfficial {
                clientIDSection(current)
            }
            addServerSection
        }
        .navigationTitle("Server")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            clientID = current.clientID ?? ""
            known = Server.known
        }
        .onChange(of: address) { errorMessage = nil }
        .pageConfirmation(Text("Switch to \(pending?.host ?? "")?"), presenting: $pending) { server in
            Button("Switch Server") { switchServer(server) }
        } message: { server in
            if server.isOfficial || server.canSignIn {
                Text("The app reloads with that server's stations, lists and account.")
            } else {
                Text("The app reloads with that server's stations. Without a client ID you can browse, but not sign in.")
            }
        }
    }

    private func serverSection(_ current: Server) -> some View {
        Section {
            serverRow(.official, detail: Text("Official server"), isCurrent: current.isOfficial)
            if !current.isOfficial {
                serverRow(current, detail: Text("Custom server"), isCurrent: true)
            }
            ForEach(known.filter { $0.host != current.host }, id: \.host) { server in
                serverRow(server, detail: server.canSignIn ? Text("Used before") : Text("Used before, browsing only"), isCurrent: false)
                    .swipeActions {
                        Button("Forget", role: .destructive) { forget(server) }
                    }
            }
        } header: {
            Text("Server")
        } footer: {
            Text("Each server has its own stations, accounts and lists. You stay signed in to each one separately.")
        }
    }

    private func clientIDSection(_ current: Server) -> some View {
        Section {
            LabeledContent("Sign-in") {
                current.canSignIn ? Text("Set up") : Text("Not set up")
            }
            TextField("OAuth client ID", text: $clientID)
                .font(.body.monospaced())
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focus, equals: .currentClientID)
                .submitLabel(.done)
                .onSubmit(saveClientID)
            if isClientIDChanged {
                Button("Save Client ID", action: saveClientID)
            }
        } header: {
            Text("Sign-in on \(current.host)")
        } footer: {
            clientIDHelp(host: current.host)
        }
    }

    private var addServerSection: some View {
        Section {
            TextField("Address", text: $address, prompt: Text(verbatim: "bts.example.org"))
                .keyboardType(.URL)
                .textContentType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focus, equals: .address)
                .submitLabel(.next)
                .onSubmit { focus = .clientID }
            TextField("OAuth client ID (optional)", text: $newClientID)
                .font(.body.monospaced())
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focus, equals: .clientID)
                .submitLabel(.go)
                .onSubmit { Task { await connect() } }
            Button {
                Task { await connect() }
            } label: {
                HStack {
                    Text("Connect")
                    Spacer()
                    if isConnecting { ProgressView() }
                }
            }
            .disabled(address.trimmingCharacters(in: .whitespaces).isEmpty || isConnecting)
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .foregroundStyle(Color.red)
            }
        } header: {
            Text("Another server")
        } footer: {
            Text("Enter the address of a server running BTSearch. The app checks it before switching. Browsing works without signing in.")
        }
    }

    private func serverRow(_ server: Server, detail: Text, isCurrent: Bool) -> some View {
        Button {
            if !isCurrent { pending = server }
        } label: {
            HStack(spacing: 12) {
                if server.isOfficial {
                    AppMark(size: iconSize)
                } else {
                    SettingsIcon(systemImage: "server.rack", color: Color.orange)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: server.host)
                        .foregroundStyle(Color.primary)
                    detail
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                Spacer()
                if isCurrent {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                }
            }
        }
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    private func clientIDHelp(host: String) -> Text {
        Text("To sign in, register a native app in your account settings on \(host) with the redirect URI \(Text(verbatim: OAuthConfig.redirectURI).monospaced()), then paste its client ID here.")
    }

    private func connect() async {
        focus = nil
        errorMessage = nil
        switch Server.parse(address) {
        case let .failure(error):
            errorMessage = error.message
        case var .success(server):
            guard server.host != app.server.host else {
                errorMessage = String(localized: "You're already using this server.")
                return
            }
            if server.isOfficial {
                pending = .official
                return
            }
            let id = newClientID.trimmingCharacters(in: .whitespacesAndNewlines)
            server.clientID = id.isEmpty ? Server.remembered(server.host)?.clientID : id
            isConnecting = true
            defer { isConnecting = false }
            do {
                pending = try await ServerProbe.check(server)
            } catch is CancellationError {
                return
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func forget(_ server: Server) {
        Server.forget(server)
        withAnimation { known = Server.known }
    }

    private func saveClientID() {
        guard isClientIDChanged else { return }
        var server = app.server
        server.clientID = typedClientID.isEmpty ? nil : typedClientID
        switchServer(server)
    }
}
