/// A reverse forward for one lease: the guest's loopback `port` reaches `host:targetPort` on the
/// machine that holds the lease's SSH connection (an ssh `RemoteForward`, `ssh -R`).
public struct Forward: Sendable, Equatable {
	public var port: Int
	public var host: String
	public var targetPort: Int

	public init(port: Int, host: String = "localhost", targetPort: Int) {
		self.port = port
		self.host = host
		self.targetPort = targetPort
	}

	/// The stored form: `PORT` when it is the same port on localhost, else `REMOTE_PORT:HOST:PORT`.
	public var spec: String { host == "localhost" && port == targetPort ? "\(port)" : "\(port):\(host):\(targetPort)" }

	/// The line written into the lease's ssh_config block.
	public var remoteForward: String { "RemoteForward \(port) \(host):\(targetPort)" }

	/// `forwards` without repeats of the same remote port (ssh can bind each port only once).
	public static func unique(_ forwards: [Forward]) -> [Forward] {
		var ports = Set<Int>()
		return forwards.filter { ports.insert($0.port).inserted }
	}

	/// Parses `PORT` or `REMOTE_PORT:HOST:PORT`; throws `ForwardError` with a message naming the spec.
	public static func parse(_ spec: String) throws -> Forward {
		guard !spec.isEmpty else {
			throw ForwardError(description: "forward is empty; use PORT or REMOTE_PORT:HOST:PORT")
		}
		let parts = spec.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
		switch parts.count {
		case 1:
			let port = try self.port(parts[0], in: spec)
			return Forward(port: port, targetPort: port)
		case 3:
			let port = try self.port(parts[0], in: spec)
			let target = try self.port(parts[2], in: spec)
			let host = parts[1]
			guard !host.isEmpty, !host.contains(where: \.isWhitespace), !host.contains(":") else {
				throw ForwardError(
					description: "forward '\(spec)': host '\(host)' must not be empty, contain spaces, or contain ':' (IPv6 is not supported)")
			}
			return Forward(port: port, host: host, targetPort: target)
		case 2:
			throw ForwardError(description: "forward '\(spec)' needs REMOTE_PORT:HOST:PORT (three parts)")
		default:
			throw ForwardError(description: "forward '\(spec)' has too many parts; use PORT or REMOTE_PORT:HOST:PORT")
		}
	}

	private static func port(_ text: String, in spec: String) throws -> Int {
		guard !text.isEmpty, text.utf8.allSatisfy({ $0 >= 0x30 && $0 <= 0x39 }), let n = Int(text), (1...65535).contains(n) else {
			throw ForwardError(description: "forward '\(spec)': port '\(text)' is not a number from 1 to 65535")
		}
		return n
	}
}

public struct ForwardError: Error, CustomStringConvertible, Sendable {
	public let description: String
	public init(description: String) { self.description = description }
}
