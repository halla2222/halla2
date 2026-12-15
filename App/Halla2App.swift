import SwiftUI
import WebKit
import EventKit
import EventKitUI
import Security
import StoreKit

@main
struct Halla2App: App {
    var body: some Scene {
        WindowGroup {
            BookingScreen()
                .background(Color(red: 0.973, green: 0.961, blue: 0.929))
                .preferredColorScheme(.light)
        }
    }
}

struct BookingScreen: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> BookingController { BookingController() }
    func updateUIViewController(_ controller: BookingController, context: Context) {}
}

private enum SessionVault {
    static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: (Bundle.main.bundleIdentifier ?? "Halla2") + ".account",
         kSecAttrAccount as String: "supabase-session"]
    }
    static func read() throws -> String {
        var q = query
        q[kSecReturnData as String] = true
        var item: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &item)
        if status == errSecItemNotFound { return "" }
        guard status == errSecSuccess, let data = item as? Data,
              let value = String(data: data, encoding: .utf8) else { throw VaultError.unavailable }
        return value
    }
    static func save(_ value: String) throws {
        if value.isEmpty {
            let status = SecItemDelete(query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw VaultError.unavailable }
            return
        }
        let fields: [String: Any] = [kSecValueData as String: Data(value.utf8),
                                    kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let status = SecItemUpdate(query as CFDictionary, fields as CFDictionary)
        if status == errSecItemNotFound {
            let entry = query.merging(fields) { _, new in new }
            guard SecItemAdd(entry as CFDictionary, nil) == errSecSuccess else { throw VaultError.unavailable }
        } else if status != errSecSuccess { throw VaultError.unavailable }
    }
    enum VaultError: Error { case unavailable }
}

/// Barber plan: one auto-renewing monthly subscription with a $0.99 first-month introductory offer,
/// both configured in App Store Connect. StoreKit verifies every transaction's signature on device.
enum BarberPlan {
    static let productID = "com.halla2.app.barber.monthly"

    static func product() async -> Product? {
        try? await Product.products(for: [productID]).first
    }
    static func isActive() async -> Bool {
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == productID, t.revocationDate == nil { return true }
        }
        return false
    }
    static func status() async -> [String: Any] {
        var out: [String: Any] = ["active": await isActive()]
        if let p = await product() {
            out["price"] = p.displayPrice
            if let sub = p.subscription, let intro = sub.introductoryOffer {
                out["intro"] = intro.displayPrice
                out["eligible"] = await sub.isEligibleForIntroOffer
            }
        }
        return out
    }
    static func buy() async throws -> [String: Any] {
        guard let p = await product() else { throw PlanError.unavailable }
        switch try await p.purchase() {
        case .success(let verification):
            guard case .verified(let t) = verification else { throw PlanError.unverified }
            await t.finish()
        case .pending, .userCancelled: break
        @unknown default: break
        }
        return await status()
    }
    static func restore() async throws -> [String: Any] {
        try await AppStore.sync()
        return await status()
    }
    /// Finishes renewals and purchases approved outside the app (for example Ask to Buy).
    static func listen() -> Task<Void, Never> {
        Task.detached {
            for await result in Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
            }
        }
    }
    enum PlanError: LocalizedError {
        case unavailable, unverified
        var errorDescription: String? {
            switch self {
            case .unavailable: return "The barber plan is not available right now."
            case .unverified: return "The App Store could not verify this purchase."
            }
        }
    }
}

final class BookingController: UIViewController, WKScriptMessageHandlerWithReply, WKNavigationDelegate, EKEventEditViewDelegate {
    private var webView: WKWebView!
    private let events = EKEventStore()
    private let planUpdates = BarberPlan.listen()
    private var entry: URL? { Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Web") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.973, green: 0.961, blue: 0.929, alpha: 1)
        let config = WKWebViewConfiguration()
        config.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "halla")
        webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([webView.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
                                     webView.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
                                     webView.topAnchor.constraint(equalTo: safe.topAnchor),
                                     webView.bottomAnchor.constraint(equalTo: safe.bottomAnchor)])
        if let entry { webView.loadFileURL(entry, allowingReadAccessTo: entry.deletingLastPathComponent()) }
    }
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let url = action.request.url?.standardizedFileURL
        decisionHandler(url == entry?.standardizedFileURL ? .allow : .cancel)
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if let entry { webView.loadFileURL(entry, allowingReadAccessTo: entry.deletingLastPathComponent()) }
    }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        guard message.frameInfo.isMainFrame,
              let source = message.frameInfo.request.url, source.standardizedFileURL == entry?.standardizedFileURL,
              let data = message.body as? [String: Any], let op = data["op"] as? String else {
            replyHandler(nil, "Unrecognized request."); return
        }
        if op.hasPrefix("plan") {
            Task { @MainActor in
                do {
                    switch op {
                    case "planStatus": replyHandler(await BarberPlan.status(), nil)
                    case "planBuy": replyHandler(try await BarberPlan.buy(), nil)
                    case "planRestore": replyHandler(try await BarberPlan.restore(), nil)
                    default: replyHandler(nil, "Unknown request.")
                    }
                } catch { replyHandler(nil, error.localizedDescription) }
            }
            return
        }
        do {
            switch op {
            case "sessionGet": replyHandler(try SessionVault.read(), nil)
            case "sessionSet":
                guard let value = data["value"] as? String else { replyHandler(nil, "Missing session."); return }
                try SessionVault.save(value)
                replyHandler(true, nil)
            case "calendar":
                let parser = ISO8601DateFormatter()
                parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                guard let raw = data["start"] as? String, let start = parser.date(from: raw) ?? ISO8601DateFormatter().date(from: raw),
                      let title = data["title"] as? String, let minutes = data["minutes"] as? Int,
                      (1...60).contains(minutes), presentedViewController == nil else {
                    replyHandler(nil, "Calendar is unavailable."); return
                }
                let event = EKEvent(eventStore: events)
                event.title = title
                event.startDate = start
                event.endDate = start.addingTimeInterval(Double(minutes) * 60)
                event.location = data["location"] as? String
                let edit = EKEventEditViewController()
                edit.eventStore = events
                edit.event = event
                edit.editViewDelegate = self
                present(edit, animated: true) { replyHandler(true, nil) }
            default: replyHandler(nil, "Unknown request.")
            }
        } catch { replyHandler(nil, "Unable to access secure sign-in storage.") }
    }
    func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) {
        controller.dismiss(animated: true)
    }
}
