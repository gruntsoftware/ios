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
