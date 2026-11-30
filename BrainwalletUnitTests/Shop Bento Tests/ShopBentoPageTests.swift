@testable import brainwallet
import XCTest

final class ShopBentoPageTests: XCTestCase {

    func testPagesAreInAndroidOrder() {
        XCTAssertEqual(ShopBentoPage.allCases, [.moonPay, .exportTransactions, .trustedNode, .cardRefill])
    }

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

    func testNextVisitsTheExportPageWithTransactions() {
        let pages = ShopBentoPage.visiblePages(userHasTransactions: true)
        XCTAssertEqual(ShopBentoPage.moonPay.next(in: pages), .exportTransactions)
        XCTAssertEqual(ShopBentoPage.exportTransactions.next(in: pages), .trustedNode)
        XCTAssertEqual(ShopBentoPage.cardRefill.next(in: pages), .moonPay)
    }

    func testExportPageMovesOnWhenItIsHiddenWhileShowing() {
        let pages = ShopBentoPage.visiblePages(userHasTransactions: false)
        XCTAssertEqual(ShopBentoPage.exportTransactions.next(in: pages), .trustedNode)
    }

    func testMoonPayHoldsForItsAnimationPlusTheLayoutHold() {
        XCTAssertEqual(MoonPayShopView.animationSeconds, 1.9, accuracy: 0.0001)
        XCTAssertEqual(ShopBentoPage.moonPay.pauseSeconds,
                       MoonPayShopView.animationSeconds + ShopBentoPage.moonPayLayoutHoldSeconds,
                       accuracy: 0.0001)
    }

    func testOtherPagesUseTheStandardPause() {
        for page in [ShopBentoPage.exportTransactions, .trustedNode, .cardRefill] {
            XCTAssertEqual(page.pauseSeconds, ShopBentoPage.pagePauseSeconds, "\(page)")
        }
    }
}
