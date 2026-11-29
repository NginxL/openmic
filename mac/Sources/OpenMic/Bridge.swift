import Foundation
import Network

/// WebSocket server bound to 127.0.0.1 that the Chrome extension connects to.
/// The first chrome-extension:// origin that connects is pinned. Every other origin is rejected,
/// so another extension cannot read transcripts or inject text to paste.
/// Reset the pin in Settings › About after reinstalling the extension.
final class Bridge {
    static let port: UInt16 = 47321
    var onMessage: (([String: Any]) -> Void)?
    var onConnectionChange: ((Bool) -> Void)?

    private var listener: NWListener?
    private var conn: NWConnection?

    func start() {
        let ws = NWProtocolWebSocket.Options()
        ws.autoReplyPing = true
        ws.setClientRequestHandler(.main) { _, headers in
            let origin = headers.first { $0.name.lowercased() == "origin" }?.value ?? ""
            let ok = Bridge.trust(origin)
            if !ok { NSLog("[openmic] rejected origin \(origin)") }
            return NWProtocolWebSocket.Response(status: ok ? .accept : .reject, subprotocol: nil)
        }
        let params = NWParameters.tcp
        params.requiredInterfaceType = .loopback
        params.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: Bridge.port)!)
        params.allowLocalEndpointReuse = true
        params.defaultProtocolStack.applicationProtocols.insert(ws, at: 0)
        do {
            listener = try NWListener(using: params)
        } catch {
            NSLog("[openmic] listener failed: \(error)")
            return
        }
        listener?.newConnectionHandler = { [weak self] c in self?.accept(c) }
        listener?.start(queue: .main)
    }

    static let pinKey = "trustedExtensionOrigin"

    /// Trust on first use: pins the first extension origin, then accepts only that one.
    static func trust(_ origin: String) -> Bool {
        guard origin.hasPrefix("chrome-extension://") else { return false }
        let d = UserDefaults.standard
        if let pinned = d.string(forKey: pinKey) { return pinned == origin }
        d.set(origin, forKey: pinKey)
        return true
    }

    private func accept(_ c: NWConnection) {
        conn?.cancel()
        conn = c
        c.stateUpdateHandler = { [weak self] state in
            guard let self, c === self.conn else { return }
            switch state {
            case .ready: self.onConnectionChange?(true)
            case .failed, .cancelled: self.conn = nil; self.onConnectionChange?(false)
            default: break
            }
        }
        c.start(queue: .main)
        receive(c)
    }

    private func receive(_ c: NWConnection) {
        c.receiveMessage { [weak self] data, _, _, error in
            guard let self else { return }
            if let data, let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                self.onMessage?(obj)
            }
            if error == nil { self.receive(c) } else { c.cancel() }
        }
    }

    func send(_ obj: [String: Any]) {
        guard let conn, let data = try? JSONSerialization.data(withJSONObject: obj) else { return }
        let meta = NWProtocolWebSocket.Metadata(opcode: .text)
        let ctx = NWConnection.ContentContext(identifier: "msg", metadata: [meta])
        conn.send(content: data, contentContext: ctx, isComplete: true, completion: .contentProcessed { _ in })
    }
}
