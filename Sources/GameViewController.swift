import UIKit
import WebKit

final class GameViewController: UIViewController {

    // The normal build has no flag at all. The private build (compiled with
    // OTHER_SWIFT_FLAGS="-D PRIVATE_BUILD") carries the owner flag in the URL.
    #if PRIVATE_BUILD
    private static let gameURL = URL(string: "https://cars-loop.pages.dev/?private=1")!
    #else
    private static let gameURL = URL(string: "https://cars-loop.pages.dev/")!
    #endif

    private var webView: WKWebView!
    private let spinner = UIActivityIndicatorView(style: .large)
    private let statusLabel = UILabel()
    private let retryButton = UIButton(type: .system)
    private var hasLoadedOnce = false
    private var watchdog: Timer?

    override func loadView() {
        let root = UIView()
        // Deliberately not black: while the game loads (or if it fails) the screen shows this
        // colour with text, so a blank screen can never be mistaken for a working launch.
        root.backgroundColor = UIColor(red: 0.14, green: 0.19, blue: 0.27, alpha: 1.0)
        view = root
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        buildWebView()
        buildOverlays()
        startLoading()
    }

    // MARK: - Full screen landscape game

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }

    // MARK: - Setup

    private func buildWebView() {
        let configuration = WKWebViewConfiguration()
        // Persistent store keeps cookies and localStorage, so game progress survives relaunches.
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        if #available(iOS 14.0, *) {
            let preferences = WKWebpagePreferences()
            preferences.allowsContentJavaScript = true
            configuration.defaultWebpagePreferences = preferences
        }

        let web = WKWebView(frame: view.bounds, configuration: configuration)
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        web.navigationDelegate = self
        web.uiDelegate = self
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.backgroundColor = .black
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.scrollView.bounces = false
        web.allowsBackForwardNavigationGestures = false
        if #available(iOS 16.4, *) {
            web.isInspectable = false
        }
        view.addSubview(web)
        webView = web
    }

    private func buildOverlays() {
        spinner.color = .white
        spinner.hidesWhenStopped = true
        spinner.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(spinner)

        statusLabel.text = "جاري تحميل اللعبة…"
        statusLabel.textColor = .white
        statusLabel.font = .systemFont(ofSize: 20, weight: .semibold)
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(statusLabel)

        retryButton.setTitle("حاول تاني", for: .normal)
        retryButton.titleLabel?.font = .systemFont(ofSize: 20, weight: .bold)
        retryButton.setTitleColor(.black, for: .normal)
        retryButton.backgroundColor = .white
        retryButton.layer.cornerRadius = 12
        retryButton.contentEdgeInsets = UIEdgeInsets(top: 12, left: 28, bottom: 12, right: 28)
        retryButton.isHidden = true
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)
        retryButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(retryButton)

        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -30),
            statusLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            statusLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: 30),
            statusLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            statusLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24),
            retryButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            retryButton.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 22)
        ])
    }

    // MARK: - Loading

    private func startLoading() {
        retryButton.isHidden = true
        statusLabel.isHidden = false
        statusLabel.text = "جاري تحميل اللعبة…"
        spinner.startAnimating()

        watchdog?.invalidate()
        watchdog = Timer.scheduledTimer(withTimeInterval: 25, repeats: false) { [weak self] _ in
            guard let self = self, !self.hasLoadedOnce else { return }
            self.showFailure("مفيش رد من السيرفر. اتأكد من الإنترنت وجرب تاني.")
        }

        var request = URLRequest(url: Self.gameURL)
        // Always revalidate the document so a new deploy of the game shows up on the next launch
        // instead of a cached copy.
        request.cachePolicy = .reloadRevalidatingCacheData
        request.timeoutInterval = 30
        webView.load(request)
    }

    @objc private func retryTapped() {
        startLoading()
    }

    private func showFailure(_ text: String) {
        watchdog?.invalidate()
        spinner.stopAnimating()
        statusLabel.text = text
        statusLabel.isHidden = false
        retryButton.isHidden = false
    }

    private func hideOverlays() {
        watchdog?.invalidate()
        spinner.stopAnimating()
        statusLabel.isHidden = true
        retryButton.isHidden = true
    }

    deinit {
        watchdog?.invalidate()
    }
}

// MARK: - WKNavigationDelegate

extension GameViewController: WKNavigationDelegate {

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        hasLoadedOnce = true
        hideOverlays()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handle(error)
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        handle(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }

    private func handle(_ error: Error) {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return
        }
        showFailure("مش قادر يفتح اللعبة.\n\(nsError.localizedDescription) (\(nsError.code))")
    }
}

// MARK: - WKUIDelegate

extension GameViewController: WKUIDelegate {

    // Keep in-app links inside the same full screen web view instead of opening Safari.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
        }
        return nil
    }
}
