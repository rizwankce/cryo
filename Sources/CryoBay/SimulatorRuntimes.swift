import Foundation

/// Drops the duplicate Simulator runtime records a new capsule gets on its first boot.
///
/// Xcode 27 mounts each runtime as a cryptex personalized for the Mac. A capsule is a new machine, so
/// the image's runtimes are registered a second time and the first records turn "Unusable". Ten
/// minutes later CoreSimulatorService deletes those, which force-unmounts the shared runtime under
/// any booted Simulator and leaves it unmounted. Frozen in, that hit every lease about 9 minutes in.
enum SimulatorRuntimes {
	/// Prints `duplicates N` (what it removed), then `ready`. Only restarts the disk service when it
	/// removed something: deleting a duplicate unmounts the runtime, and the restart mounts it again.
	static let script = """
		list() { xcrun simctl runtime list 2>/dev/null | grep -E ' - [0-9A-F-]{36} \\('; }
		mounted() { xcrun simctl list runtimes 2>/dev/null | grep -c 'com.apple.CoreSimulator.SimRuntime'; }
		for i in {1..60}; do list | grep -qvE '\\((Ready|Unusable)' || break; sleep 1; done
		want=$(list | grep -c '(Ready')
		n=$(list | grep -c '(Unusable')
		echo "duplicates $n"
		if [ "$n" -gt 0 ]; then
			xcrun simctl runtime delete --unusable --keep-asset || exit 1
			for i in {1..60}; do list | grep -q '(Unusable' || break; sleep 1; done
			sleep 5
			sudo -n killall simdiskimaged
			for i in {1..60}; do [ "$(mounted)" -ge "$want" ] && break; sleep 1; done
		fi
		! list | grep -q '(Unusable' && [ "$(mounted)" -ge "$want" ] && echo ready
		"""

	/// How many duplicates the script removed; nil when it didn't end with every runtime mounted.
	static func removed(_ output: String) -> Int? {
		let lines = output.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
		guard lines.last == "ready", let l = lines.first(where: { $0.hasPrefix("duplicates ") }) else { return nil }
		return Int(l.dropFirst("duplicates ".count))
	}

	@MainActor
	static func removeDuplicates(_ guest: Guest, out: BayCommand.Writer) async throws {
		let r = await guest.ssh("/bin/zsh -s", stdin: Data(script.utf8), timeout: 300)
		guard r.status == 0, let n = removed(r.out) else {
			throw BayError("Simulator runtimes not ready (status \(r.status)): \(r.out.suffix(400))")
		}
		if n > 0 { out("removed \(n) duplicate Simulator runtime record(s)\n") }
	}
}
