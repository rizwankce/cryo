import Testing

@testable import CryoBay

@Suite struct SimulatorRuntimesTests {
	@Test func readsTheScriptOutput() {
		#expect(SimulatorRuntimes.removed("duplicates 2\nready\n") == 2)
		#expect(SimulatorRuntimes.removed("duplicates 0\nready\n") == 0)
		#expect(SimulatorRuntimes.removed("duplicates 2\n") == nil)
		#expect(SimulatorRuntimes.removed("") == nil)
	}

	@Test func keepsTheRuntimeDownloads() {
		#expect(SimulatorRuntimes.script.contains("delete --unusable --keep-asset"))
	}
}
