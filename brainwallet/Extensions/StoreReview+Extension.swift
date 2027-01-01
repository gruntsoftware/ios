import FirebaseAnalytics
import StoreKit

// Inspired by https://stackoverflow.com/questions/63953891/requestreview-was-deprecated-in-ios-14-0
// For iOS 16+ and higher. place in anyview
// @Environment(\.requestReview) private var requestReview
// requestReview()

/// Where in the app a review request came from. Raw values are sent to analytics.
enum ReviewRequestSource: String {
	case balanceShown = "balance_shown"
	case balanceSwapped = "balance_swapped"
	case sendCompleted = "send_completed"
	case gameFinished = "game_finished"
	case thirdLaunch = "third_launch"
	case walkthroughTutorial = "walkthrough_tutorial"
	case sendTutorial = "send_tutorial"
	case receiveTutorial = "receive_tutorial"
}

enum ReviewAnalytics {
	static func logRequest(from source: ReviewRequestSource) {
		Analytics.logEvent("did_request_rating", parameters: ["source": source.rawValue])
	}

	static func logRateTap() {
		Analytics.logEvent("user_did_tap_rate_app", parameters: nil)
	}
}

// Seam so callers (e.g. ApplicationController) can inject a spy in unit tests
// instead of invoking the real StoreKit prompt.
protocol AppStoreReviewRequesting {
	static func requestReviewInCurrentScene(source: ReviewRequestSource)
}

extension SKStoreReviewController {
	static func requestReviewInCurrentScene(source: ReviewRequestSource) {
		if let scene = UIApplication.shared
			.connectedScenes
			.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene {
			DispatchQueue.main.async {
				requestReview(in: scene)
				ReviewAnalytics.logRequest(from: source)
			}
		}
	}
}

extension SKStoreReviewController: AppStoreReviewRequesting {}
