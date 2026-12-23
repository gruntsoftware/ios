@testable import brainwallet
import XCTest

final class ShopBentoPageTests: XCTestCase {

    func testNextMovesForwardAndWrapsToTheFirstPage() {
        XCTAssertEqual(ShopBentoPage.moonPay.next, .exportTransactions)
        XCTAssertEqual(ShopBentoPage.exportTransactions.next, .trustedNode)
        XCTAssertEqual(ShopBentoPage.trustedNode.next, .cardRefill)
        XCTAssertEqual(ShopBentoPage.cardRefill.next, .moonPay)
    }

    func testAllPagesShowWhenTheUserHasTransactions() {
        XCTAssertEqual(ShopBentoPage.visiblePages(userHasTransactions: true), ShopBentoPage.allCases)
    }

    func testExportPageIsHiddenWithoutTransactions() {
        XCTAssertEqual(ShopBentoPage.visiblePages(userHasTransactions: false),
                       [.moonPay, .trustedNode, .cardRefill])
    }

    func testNextSkipsTheHiddenExportPage() {
        let pages = ShopBentoPage.visiblePages(userHasTransactions: false)
        XCTAssertEqual(ShopBentoPage.moonPay.next(in: pages), .trustedNode)
        XCTAssertEqual(ShopBentoPage.trustedNode.next(in: pages), .cardRefill)
        XCTAssertEqual(ShopBentoPage.cardRefill.next(in: pages), .moonPay)
    }

    func testExportPageMovesOnWhenItIsHiddenWhileShowing() {
        let pages = ShopBentoPage.visiblePages(userHasTransactions: false)
        XCTAssertEqual(ShopBentoPage.exportTransactions.next(in: pages), .trustedNode)
    }
}
