import Foundation
import Network

/// WebSocket server on 127.0.0.1 that the Chrome extension connects to.
/// Only connections from a chrome-extension:// origin are accepted.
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
            let ok = origin.hasPrefix("chrome-extension://")
            if !ok { NSLog("[dictate] rejected origin \(origin)") }
            return NWProtocolWebSocket.Response(status: ok ? .accept : .reject, subprotocol: nil)
        }
        let params = NWParameters.tcp
        params.requiredInterfaceType = .loopback
        params.allowLocalEndpointReuse = true
        params.defaultProtocolStack.applicationProtocols.insert(ws, at: 0)
        do {
            listener = try NWListener(using: params, on: NWEndpoint.Port(rawValue: Bridge.port)!)
        } catch {
            NSLog("[dictate] listener failed: \(error)")
            return
        }
        listener?.newConnectionHandler = { [weak self] c in self?.accept(c) }
        listener?.start(queue: .main)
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
