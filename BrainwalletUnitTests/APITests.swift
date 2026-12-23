@testable import brainwallet
import XCTest

class APITests: XCTestCase {
	func testLitecoinNodesReturnsUsablePeers() throws {
		let done = expectation(description: "nodes api")
		var peers: [ApiPeer]?
		URLSessionLitecoinNodesFetcher().fetchNodes(timeout: ApiPeersRepository.fetchTimeout) { data in
			peers = data.flatMap(ApiPeer.peers(fromNodesResponse:))
			done.fulfill()
		}
		wait(for: [done], timeout: ApiPeersRepository.fetchTimeout + 2)
		let result = try XCTUnwrap(peers)
		XCTAssertFalse(result.isEmpty)
		XCTAssertTrue(result.allSatisfy { $0.brPeer != nil })
	}

	func testLitecoinCompactFilterNodesReturnsCompactFilterPeers() throws {
		let done = expectation(description: "compact filter nodes api")
		var peers: [ApiPeer]?
		URLSessionLitecoinNodesFetcher(path: URLSessionLitecoinNodesFetcher.compactFilterNodesPath)
			.fetchNodes(timeout: ApiPeersRepository.fetchTimeout) { data in
				peers = data.flatMap(ApiPeer.peers(fromNodesResponse:))
				done.fulfill()
			}
		wait(for: [done], timeout: ApiPeersRepository.fetchTimeout + 2)
		let result = try XCTUnwrap(peers)
		XCTAssertFalse(result.isEmpty)
		XCTAssertTrue(result.allSatisfy { $0.brPeer != nil })
		// core only accepts compact filter api peers that advertise NODE_NETWORK and NODE_COMPACT_FILTERS
		let required: UInt64 = 0x01 | 0x40 // SERVICES_NODE_NETWORK | BW_SERVICES_NODE_COMPACT_FILTERS
		XCTAssertTrue(result.contains { $0.services & required == required })
	}
}

