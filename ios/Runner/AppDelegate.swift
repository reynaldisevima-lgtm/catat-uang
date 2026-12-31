import AuthenticationServices
import AVFoundation
import Flutter
import Speech
import UIKit
import UserNotifications
import Vision

enum CatatUangNotifInbox {
  private static let queueKey = "catatuang_pending_notifs_json"
  private static let maxQueue = 50
  static var onNewCaptured: (() -> Void)?

  static func captureIncomingUrl(_ url: URL) -> Bool {
    guard url.scheme?.lowercased() == "catatuang",
          url.host?.lowercased() == "notif",
          let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
    else {
      return false
    }
    let items = comps.queryItems ?? []
    let text = (items.first(where: { $0.name == "text" })?.value ?? "")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let title = (items.first(where: { $0.name == "title" || $0.name == "source" })?.value ?? "Apple Shortcuts")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return false }

    var list = readArray()
    list.append([
      "packageName": "ios.shortcuts",
      "title": String(title.prefix(160)),
      "text": String(text.prefix(600)),
      "timestampMs": Int64(Date().timeIntervalSince1970 * 1000)
    ])
    if list.count > maxQueue {
      list = Array(list.suffix(maxQueue))
    }
    if let data = try? JSONSerialization.data(withJSONObject: list),
       let str = String(data: data, encoding: .utf8) {
      UserDefaults.standard.set(str, forKey: queueKey)
    }
    DispatchQueue.main.async {
      onNewCaptured?()
    }
    return true
  }

  private static func readArray() -> [[String: Any]] {
    guard let raw = UserDefaults.standard.string(forKey: queueKey),
          let data = raw.data(using: .utf8),
          let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
    else {
      return []
    }
    return arr
  }

  static func readQueueJson() -> String {
    return UserDefaults.standard.string(forKey: queueKey) ?? "[]"
  }

  static func clearQueue() {
    UserDefaults.standard.set("[]", forKey: queueKey)
  }
}

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var nativeHelper: CatatUangNativeBridge?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let url = launchOptions?[.url] as? URL {
      _ = CatatUangNotifInbox.captureIncomingUrl(url)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if CatatUangNotifInbox.captureIncomingUrl(url) {
      return true
    }
    return super.application(app, open: url, options: options)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: "catatuang/native",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    let helper = CatatUangNativeBridge(channel: channel)
    self.nativeHelper = helper
    channel.setMethodCallHandler { [weak helper] call, result in
      helper?.handle(call: call, result: result)
    }
  }
}

final class CatatUangNativeBridge: NSObject,
  UIImagePickerControllerDelegate,
  UINavigationControllerDelegate,
  ASWebAuthenticationPresentationContextProviding
{
  private weak var channel: FlutterMethodChannel?
  private var pendingReceiptResult: FlutterResult?
  private var webAuthSession: ASWebAuthenticationSession?

  private var speechRecognizer: SFSpeechRecognizer?
  private var audioEngine: AVAudioEngine?
  private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
  private var recognitionTask: SFSpeechRecognitionTask?
  private var pendingVoiceResult: FlutterResult?
  private var latestVoiceTranscript: String = ""
  private var voiceSilenceTimer: Timer?
  private var voiceMaxTimer: Timer?

  init(channel: FlutterMethodChannel) {
    self.channel = channel
    super.init()
    CatatUangNotifInbox.onNewCaptured = { [weak self] in
      self?.channel?.invokeMethod("onBankNotifReceived", arguments: nil)
    }
  }

  func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "scanReceipt":
      let args = call.arguments as? [String: Any]
      let source = (args?["source"] as? String) ?? "camera"
      presentImagePicker(source: source, result: result)
    case "startWebAuth":
      let args = call.arguments as? [String: Any]
      guard
        let urlString = args?["url"] as? String,
        let url = URL(string: urlString),
        let scheme = args?["callbackScheme"] as? String
      else {
        result(FlutterError(code: "INVALID_ARGS", message: "URL auth tidak valid", details: nil))
        return
      }
      startWebAuth(url: url, callbackScheme: scheme, result: result)
    case "isNotifListenerEnabled":
      result(false)
    case "openNotifListenerSettings":
      result(false)
    case "getCapturedBankNotifs":
      result(CatatUangNotifInbox.readQueueJson())
    case "clearCapturedBankNotifs":
      CatatUangNotifInbox.clearQueue()
      result(true)
    case "setAllowedBankPackages":
      result(true)
    case "requestReminderPermission":
      UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
        DispatchQueue.main.async {
          result(granted)
        }
      }
    case "scheduleDailyReminder":
      let args = call.arguments as? [String: Any]
      let enabled = (args?["enabled"] as? Bool) ?? false
      let hour = (args?["hour"] as? Int) ?? 20
      let minute = (args?["minute"] as? Int) ?? 0
      let title = (args?["title"] as? String) ?? "CatatUang"
      let body = (args?["body"] as? String) ?? "Sudah catat transaksi hari ini?"
      scheduleDailyReminder(enabled: enabled, hour: hour, minute: minute, title: title, body: body)
      result(true)
    case "scheduleOneShotReminders":
      let args = call.arguments as? [String: Any]
      let items = (args?["items"] as? [[String: Any]]) ?? []
      scheduleOneShotReminders(items: items)
      result(true)
    case "cancelAllReminders":
      cancelAllReminders()
      result(true)
    case "startVoiceInput":
      let args = call.arguments as? [String: Any]
      let locale = (args?["locale"] as? String) ?? "id-ID"
      startVoiceInput(localeId: locale, result: result)
    case "stopVoiceInput":
      finishVoiceInput(error: nil)
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func startVoiceInput(localeId: String, result: @escaping FlutterResult) {
    DispatchQueue.main.async {
      if self.pendingVoiceResult != nil {
        self.finishVoiceInput(error: nil)
      }
      self.pendingVoiceResult = result
      self.latestVoiceTranscript = ""

      SFSpeechRecognizer.requestAuthorization { [weak self] authStatus in
        DispatchQueue.main.async {
          guard let self = self else { return }
          guard authStatus == .authorized else {
            self.finishVoiceInput(
              error: FlutterError(
                code: "SPEECH_DENIED",
                message: "Izin pengenalan suara ditolak. Aktifkan di Pengaturan iPhone > CatatUang > Pengenalan Suara.",
                details: nil
              )
            )
            return
          }

          AVAudioSession.sharedInstance().requestRecordPermission { [weak self] micGranted in
            DispatchQueue.main.async {
              guard let self = self else { return }
              guard micGranted else {
                self.finishVoiceInput(
                  error: FlutterError(
                    code: "MIC_DENIED",
                    message: "Izin mikrofon ditolak. Aktifkan di Pengaturan iPhone > CatatUang > Mikrofon.",
                    details: nil
                  )
                )
                return
              }
              self.beginAudioRecognition(localeId: localeId)
            }
          }
        }
      }
    }
  }

  private func beginAudioRecognition(localeId: String) {
    guard pendingVoiceResult != nil else { return }
    let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeId)) ?? SFSpeechRecognizer()
    guard let speechRec = recognizer, speechRec.isAvailable else {
      finishVoiceInput(
        error: FlutterError(
          code: "SPEECH_UNAVAILABLE",
          message: "Layanan pengenalan suara sedang tidak tersedia di perangkat ini.",
          details: nil
        )
      )
      return
    }
    self.speechRecognizer = speechRec

    do {
      let audioSession = AVAudioSession.sharedInstance()
      try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
      try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

      let engine = AVAudioEngine()
      let request = SFSpeechAudioBufferRecognitionRequest()
      request.shouldReportPartialResults = true
      if #available(iOS 13.0, *) {
        request.requiresOnDeviceRecognition = false
      }

      let inputNode = engine.inputNode
      let format = inputNode.outputFormat(forBus: 0)
      guard format.sampleRate > 0, format.channelCount > 0 else {
        finishVoiceInput(
          error: FlutterError(
            code: "AUDIO_FORMAT",
            message: "Mikrofon tidak dapat diakses saat ini.",
            details: nil
          )
        )
        return
      }

      inputNode.removeTap(onBus: 0)
      inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
        request.append(buffer)
      }

      engine.prepare()
      try engine.start()

      self.audioEngine = engine
      self.recognitionRequest = request

      self.voiceMaxTimer?.invalidate()
      self.voiceMaxTimer = Timer.scheduledTimer(withTimeInterval: 12.0, repeats: false) { [weak self] _ in
        self?.finishVoiceInput(error: nil)
      }

      self.recognitionTask = speechRec.recognitionTask(with: request) { [weak self] recResult, recError in
        DispatchQueue.main.async {
          guard let self = self else { return }
          if let recResult = recResult {
            let text = recResult.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
              self.latestVoiceTranscript = text
              self.channel?.invokeMethod("onVoicePartial", arguments: text)
              self.voiceSilenceTimer?.invalidate()
              self.voiceSilenceTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: false) { [weak self] _ in
                self?.finishVoiceInput(error: nil)
              }
            }
            if recResult.isFinal {
              self.finishVoiceInput(error: nil)
              return
            }
          }
          if let recError = recError {
            if !self.latestVoiceTranscript.isEmpty {
              self.finishVoiceInput(error: nil)
            } else if self.pendingVoiceResult != nil {
              self.finishVoiceInput(
                error: FlutterError(
                  code: "VOICE_ERROR",
                  message: recError.localizedDescription,
                  details: nil
                )
              )
            }
          }
        }
      }
    } catch {
      finishVoiceInput(
        error: FlutterError(
          code: "AUDIO_ERROR",
          message: "Gagal menyalakan mikrofon: \(error.localizedDescription)",
          details: nil
        )
      )
    }
  }

  private func finishVoiceInput(error: FlutterError?) {
    voiceSilenceTimer?.invalidate()
    voiceSilenceTimer = nil
    voiceMaxTimer?.invalidate()
    voiceMaxTimer = nil

    if let engine = audioEngine {
      if engine.isRunning {
        engine.stop()
      }
      engine.inputNode.removeTap(onBus: 0)
    }
    audioEngine = nil

    recognitionRequest?.endAudio()
    recognitionRequest = nil

    recognitionTask?.cancel()
    recognitionTask = nil

    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)

    guard let callback = pendingVoiceResult else { return }
    pendingVoiceResult = nil

    if let error = error {
      callback(error)
    } else {
      let cleaned = latestVoiceTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
      callback(cleaned.isEmpty ? nil : cleaned)
    }
    latestVoiceTranscript = ""
  }

  private func scheduleDailyReminder(enabled: Bool, hour: Int, minute: Int, title: String, body: String) {
    let center = UNUserNotificationCenter.current()
    let dailyId = "catatuang_daily_reminder"
    center.removePendingNotificationRequests(withIdentifiers: [dailyId])
    guard enabled else { return }

    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default

    var comps = DateComponents()
    comps.hour = max(0, min(23, hour))
    comps.minute = max(0, min(59, minute))
    let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
    let req = UNNotificationRequest(identifier: dailyId, content: content, trigger: trigger)
    center.add(req)
  }

  private func scheduleOneShotReminders(items: [[String: Any]]) {
    let center = UNUserNotificationCenter.current()
    center.getPendingNotificationRequests { pending in
      let oldIds = pending.map { $0.identifier }.filter { $0.hasPrefix("catatuang_due_") }
      if !oldIds.isEmpty {
        center.removePendingNotificationRequests(withIdentifiers: oldIds)
      }
      let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
      for item in items.prefix(40) {
        guard let triggerMs = (item["triggerEpochMs"] as? NSNumber)?.int64Value,
              triggerMs > nowMs
        else { continue }
        let rawId = (item["id"] as? String) ?? UUID().uuidString
        let title = (item["title"] as? String) ?? "CatatUang"
        let body = (item["body"] as? String) ?? ""

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let fireDate = Date(timeIntervalSince1970: TimeInterval(triggerMs) / 1000.0)
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let req = UNNotificationRequest(identifier: "catatuang_due_\(rawId)", content: content, trigger: trigger)
        center.add(req)
      }
    }
  }

  private func cancelAllReminders() {
    let center = UNUserNotificationCenter.current()
    center.getPendingNotificationRequests { pending in
      let ids = pending.map { $0.identifier }.filter {
        $0 == "catatuang_daily_reminder" || $0.hasPrefix("catatuang_due_")
      }
      if !ids.isEmpty {
        center.removePendingNotificationRequests(withIdentifiers: ids)
      }
    }
  }

  private func activeWindow() -> UIWindow? {
    let scenes = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .filter { $0.activationState == .foregroundActive }
    if let key = scenes.first?.windows.first(where: { $0.isKeyWindow }) {
      return key
    }
    return scenes.first?.windows.first
  }

  private func topViewController() -> UIViewController? {
    var top = activeWindow()?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }

  private func presentImagePicker(source: String, result: @escaping FlutterResult) {
    DispatchQueue.main.async {
      guard let presenter = self.topViewController() else {
        result(FlutterError(code: "NO_VC", message: "Tidak dapat membuka layar iOS", details: nil))
        return
      }

      let picker = UIImagePickerController()
      picker.delegate = self
      if source == "camera" && UIImagePickerController.isSourceTypeAvailable(.camera) {
        picker.sourceType = .camera
      } else if UIImagePickerController.isSourceTypeAvailable(.photoLibrary) {
        picker.sourceType = .photoLibrary
      } else {
        result(FlutterError(code: "UNAVAILABLE", message: "Kamera/Galeri tidak tersedia", details: nil))
        return
      }

      self.pendingReceiptResult = result
      presenter.present(picker, animated: true)
    }
  }

  func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
    picker.dismiss(animated: true)
    pendingReceiptResult?(nil)
    pendingReceiptResult = nil
  }

  func imagePickerController(
    _ picker: UIImagePickerController,
    didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
  ) {
    picker.dismiss(animated: true)
    guard
      let image = info[.originalImage] as? UIImage,
      let cgImage = image.cgImage
    else {
      pendingReceiptResult?(FlutterError(code: "NO_IMAGE", message: "Gambar nota tidak terbaca", details: nil))
      pendingReceiptResult = nil
      return
    }

    let callback = pendingReceiptResult
    pendingReceiptResult = nil

    DispatchQueue.global(qos: .userInitiated).async {
      let request = VNRecognizeTextRequest { req, error in
        if let error = error {
          DispatchQueue.main.async {
            callback?(FlutterError(code: "OCR_ERROR", message: error.localizedDescription, details: nil))
          }
          return
        }
        let observations = (req.results as? [VNRecognizedTextObservation]) ?? []
        let lines = observations.compactMap { $0.topCandidates(1).first?.string }
        DispatchQueue.main.async {
          callback?(lines.joined(separator: "\n"))
        }
      }
      request.recognitionLevel = .accurate
      request.usesLanguageCorrection = true
      request.recognitionLanguages = ["id-ID", "en-US"]

      let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
      do {
        try handler.perform([request])
      } catch {
        DispatchQueue.main.async {
          callback?(FlutterError(code: "OCR_FAILED", message: error.localizedDescription, details: nil))
        }
      }
    }
  }

  private func startWebAuth(url: URL, callbackScheme: String, result: @escaping FlutterResult) {
    DispatchQueue.main.async {
      let session = ASWebAuthenticationSession(
        url: url,
        callbackURLScheme: callbackScheme
      ) { [weak self] callbackURL, error in
        self?.webAuthSession = nil
        if let error = error {
          if let asErr = error as? ASWebAuthenticationSessionError,
             asErr.code == .canceledLogin {
            result(nil)
          } else {
            result(FlutterError(code: "AUTH_ERROR", message: error.localizedDescription, details: nil))
          }
          return
        }
        result(callbackURL?.absoluteString)
      }
      session.presentationContextProvider = self
      session.prefersEphemeralWebBrowserSession = false
      self.webAuthSession = session
      session.start()
    }
  }

  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    return activeWindow() ?? ASPresentationAnchor()
  }
}
