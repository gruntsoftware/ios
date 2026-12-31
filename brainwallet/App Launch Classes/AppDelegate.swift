import FirebaseMessaging
import Firebase
import FirebaseCore
import FirebaseAnalytics
import FirebasePerformance
import LocalAuthentication
import SwiftUI
import UIKit

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate, MessagingDelegate {
	var applicationController: ApplicationController = {
		#if DEBUG && targetEnvironment(simulator)
			E2ETestMode.prepareForLaunch()
		#endif
		return ApplicationController()
	}()
	var remoteConfigurationHelper: RemoteConfigHelper?

    /// The window lives in SceneDelegate. libGDX still sets `UIApplicationDelegate.window` to its game window
    /// (crashed with "unrecognized selector setWindow:"), so hand that to ApplicationController to attach to the scene.
    var window: UIWindow? {
        get { applicationController.window }
        set { applicationController.adoptGameWindow(newValue) }
    }

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {

        if ProcessInfo.processInfo.environment["IS_RUNNING_UNIT_TESTS"] == "1" {
            return true
        }

        clearNotificationBadge()

        var regionCode2Char: String = "RU"
        let countryRussia = MoonpayCountryData(alphaCode2Char: "RU",
                                       alphaCode3Char: "RUS",
                                       isBuyAllowed: false,
                                       isSellAllowed: false,
                                       countryName: "Russia",
                                       isAllowedInCountry: false)

        if let regionCode = Locale.current.region?.identifier {
            regionCode2Char = regionCode
        }

        NetworkHelper.init().fetchCurrenciesCountries(completion:  { countryData  in

            let currentMoonPayCountry = countryData
                .filter { $0.alphaCode2Char == regionCode2Char }
                .first ?? countryRussia
            UserDefaults.userCanBuyInCurrentLocale = currentMoonPayCountry.isBuyAllowed
        })

        // Ops
        _ = Partner.partnerKeyPath(name: .walletStart)

        // Firebase
        if FirebaseApp.app() == nil {
            self.setFirebaseConfiguration()
        }

        // Firebase Remote Config
        self.remoteConfigurationHelper = RemoteConfigHelper.sharedInstance

        // Window, theme and wipe handling live in SceneDelegate
        return true
	}

    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
        config.delegateClass = SceneDelegate.self
        return config
    }

    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        // Receved FCM Token
        let dataDict: [String: String] = ["token" : fcmToken ?? ""]
        NotificationCenter.default.post(name: Notification.Name("FCMToken"), object: nil, userInfo: dataDict)
        // Messaging topic clear all subscriptions
        Messaging.messaging().unsubscribe(fromTopic: "/topics/*") { error in
            if error != nil {
                debugPrint("Error unsubscribing from topics: \(String(describing: error))")
            }
        }
        // Messaging topic subscription
        if let localeIdentifier = Locale.current.identifier as String?,
        (fcmToken != nil) {
           let localePrefix: String = localeIdentifier.components(separatedBy: "_").first ?? "en"
           let initialTopic: String = "initial_\(localePrefix)"
           let promoTopic: String = "promo_\(localePrefix)"
           let newsTopic: String = "news_\(localePrefix)"
           let warnTopic: String = "warn_\(localePrefix)"

           let topicsArray: [String] = [initialTopic, promoTopic, newsTopic, warnTopic]
           debugPrint("::: fcmToken: \(String(describing: fcmToken))")
           topicsArray.forEach { topic in
               Messaging.messaging().subscribe(toTopic: topic) { error in
                   if error != nil {
                       debugPrint("Error subscribing from topics: \(String(describing: error))")
                   }
               }
           }
        }
    }

	/// Called at launch and from SceneDelegate.sceneDidBecomeActive
	func clearNotificationBadge() {
		UserDefaults.pendingNotificationBadgeCount = 0
		UNUserNotificationCenter.current().setBadgeCount(0) { error in
            if let error = error {
                debugPrint("Failed to set badge count: \(error.localizedDescription)")
            }
        }
	}

	func application(_: UIApplication,
                     shouldAllowExtensionPointIdentifier _: UIApplication.ExtensionPointIdentifier) -> Bool {
		return false // disable extensions such as custom keyboards for security purposes
	}

    func application(_: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
          Messaging.messaging().apnsToken = deviceToken
    }

	func application(_: UIApplication, didReceiveRemoteNotification remoteNotificationDictionary: [AnyHashable: Any],
	                 fetchCompletionHandler _: @escaping (UIBackgroundFetchResult) -> Void) {
        debugPrint(":::: did receive rn \(remoteNotificationDictionary.debugDescription)")
    }

	/// Sets the correct Google Services  plist file
    func setFirebaseConfiguration() {
        guard FirebaseApp.app() == nil else { return }

        #if DEBUG && targetEnvironment(simulator)
            let useStubConfiguration = E2ETestMode.isActive
        #else
            let useStubConfiguration = false
        #endif

        if !useStubConfiguration,
           let filePath = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
           let options = FirebaseOptions(contentsOfFile: filePath) {
            // Production path — real plist present
            // Debug, simulator and TestFlight sessions run in Analytics debug mode, matching
            // Android's scripts/firebase-debug-devices.sh. Their events carry debug_mode=1,
            // so they show in Firebase DebugView and the GA4 "Developer traffic" data filter
            // drops them from reports. Must be set before FirebaseApp.configure().
            if E.isInternalTestBuild {
                var arguments = ProcessInfo.processInfo.arguments
                arguments.removeAll { $0 == "-FIRDebugDisabled" || $0 == "-FIRAnalyticsDebugDisabled" }
                if !arguments.contains("-FIRAnalyticsDebugEnabled") {
                    arguments.append("-FIRAnalyticsDebugEnabled")
                }
                ProcessInfo.processInfo.setValue(arguments, forKey: "arguments")
            }

            FirebaseApp.configure(options: options)

            // Collection stays on for every build so test devices still reach DebugView.
            // Set explicitly every launch: Firebase persists this flag across launches, and
            // builds from before this change turned it off on internal test devices.
            Analytics.setAnalyticsCollectionEnabled(true)
            debugPrint("::: Analytics debug mode (developer traffic): \(E.isInternalTestBuild)")
        } else {
            let options = FirebaseOptions(
                googleAppID: "1:000000000000:ios:0000000000000000000000",
                gcmSenderID: "000000000000"
            )
            options.projectID = "test-project"
            options.storageBucket = "test-project.firebasestorage.app"
            options.apiKey = "AIzaSy000000000000000000000000000000000"
            options.bundleID = Bundle.main.bundleIdentifier ?? "co.brainwallet.test"
            FirebaseApp.configure(options: options)

            // Stub config — disable everything that uses GoogleDataTransport upload,
            // or GDT fails to create its path and crashes on the fake project.
            Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(false)
            Analytics.setAnalyticsCollectionEnabled(false)
            // Performance monitoring off (it also feeds GDT):
            Performance.sharedInstance().isDataCollectionEnabled = false
            Performance.sharedInstance().isInstrumentationEnabled = false
        }
    }
}

extension AppDelegate: UNUserNotificationCenterDelegate {

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                               willPresent notification: UNNotification,
                               withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {

        let userInfo = notification.request.content.userInfo
        debugPrint("Foreground notification received: \(userInfo)")
        completionHandler([.banner, .sound, .list])
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                               didReceive response: UNNotificationResponse,
                               withCompletionHandler completionHandler: @escaping () -> Void) {

        let userInfo = response.notification.request.content.userInfo
        NotificationCenter.default
            .post(name: Notification.Name("didReceiveRemoteNotification"),
                  object: nil, userInfo: userInfo)
        debugPrint("User tapped notification: \(userInfo)")
        completionHandler()
    }

    func launchFCMessaging(completion: @escaping (Bool) -> Void) {
        #if DEBUG && targetEnvironment(simulator)
            if E2ETestMode.isActive { return completion(false) }
        #endif
        Messaging.messaging().delegate = self
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            if granted {
                DispatchQueue.main.async {
                    UIApplication.shared.registerForRemoteNotifications()
                    completion(true)
                }
            }
            completion(false)
            if error != nil {
                debugPrint("Error messaging registration from topics: \(String(describing: error))")
            }
        }
    }
}
