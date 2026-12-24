import AVFoundation
import Flutter
import UIKit
import UserNotifications
import Vision

/// Finds body joints with Apple's Vision framework, on the device. No picture is saved or sent.
final class PoseCamera: NSObject, FlutterStreamHandler, AVCaptureVideoDataOutputSampleBufferDelegate {
  static let shared = PoseCamera()
  let session = AVCaptureSession()
  private let queue = DispatchQueue(label: "deltoid.pose")
  private let request = VNDetectHumanBodyPoseRequest()
  private var sink: FlutterEventSink?
  private var ready = false

  private static let joints: [(VNHumanBodyPoseObservation.JointName, String)] = [
    (.nose, "nose"), (.leftShoulder, "shoulderL"), (.rightShoulder, "shoulderR"), (.leftElbow, "elbowL"), (.rightElbow, "elbowR"), (.leftWrist, "wristL"), (.rightWrist, "wristR"),
    (.leftHip, "hipL"), (.rightHip, "hipR"), (.leftKnee, "kneeL"), (.rightKnee, "kneeR"), (.leftAnkle, "ankleL"), (.rightAnkle, "ankleR"),
  ]

  func register(with registrar: FlutterPluginRegistrar) {
    registrar.register(CameraViews(), withId: "deltoid/camera")
    FlutterEventChannel(name: "deltoid/pose", binaryMessenger: registrar.messenger()).setStreamHandler(self)
    FlutterMethodChannel(name: "deltoid/camera", binaryMessenger: registrar.messenger()).setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "start": self?.start(result)
      case "stop":
        self?.queue.async { self?.session.stopRunning() }
        result(nil)
      default: result(FlutterMethodNotImplemented)
      }
    }
    FlutterMethodChannel(name: "deltoid/alarm", binaryMessenger: registrar.messenger()).setMethodCallHandler { call, result in
      guard call.method == "set", let a = call.arguments as? [String: Any] else { return result(FlutterMethodNotImplemented) }
      Self.setAlarm(a)
      result(nil)
    }
  }

  private func start(_ result: @escaping FlutterResult) {
    AVCaptureDevice.requestAccess(for: .video) { ok in
      guard ok else { return DispatchQueue.main.async { result("Allow the camera for Deltoid in Settings, then try again.") } }
      self.queue.async {
        let fault = self.ready ? nil : self.prepare()
        if fault == nil { self.session.startRunning() }
        DispatchQueue.main.async { result(fault) }
      }
    }
  }

  private func prepare() -> String? {
    guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front), let input = try? AVCaptureDeviceInput(device: camera) else { return "No camera was found." }
    let output = AVCaptureVideoDataOutput()
    output.alwaysDiscardsLateVideoFrames = true
    output.setSampleBufferDelegate(self, queue: queue)
    session.beginConfiguration()
    defer { session.commitConfiguration() }
    session.sessionPreset = .vga640x480
    guard session.canAddInput(input), session.canAddOutput(output) else { return "The camera is busy in another app." }
    session.addInput(input)
    session.addOutput(output)
    if let c = output.connection(with: .video), c.isVideoOrientationSupported { c.videoOrientation = .portrait }
    ready = true
    return nil
  }

  func captureOutput(_ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from connection: AVCaptureConnection) {
    guard let image = CMSampleBufferGetImageBuffer(buffer) else { return }
    let w = Double(CVPixelBufferGetWidth(image)), h = Double(CVPixelBufferGetHeight(image))
    try? VNImageRequestHandler(cvPixelBuffer: image).perform([request])
    var points: [String: [Double]] = [:]
    if let body = request.results?.first {
      for (joint, name) in Self.joints {
        guard let p = try? body.recognizedPoint(joint), p.confidence > 0.1 else { continue }
        points[name] = [Double(p.location.x) * w, (1 - Double(p.location.y)) * h, min(1, Double(p.confidence) * 1.5)]
      }
    }
    let t = Int(CMSampleBufferGetPresentationTimeStamp(buffer).seconds * 1000)
    DispatchQueue.main.async { self.sink?(["w": w, "h": h, "t": t, "p": points]) }
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  /// Five notices, a minute apart, on each chosen day. Tapping one opens the app, which then rings.
  private static func setAlarm(_ a: [String: Any]) {
    let center = UNUserNotificationCenter.current()
    let ids = (1...7).flatMap { d in (0..<5).map { "alarm-\(d)-\($0)" } }
    center.removePendingNotificationRequests(withIdentifiers: ids)
    guard a["on"] as? Bool == true, let hour = a["hour"] as? Int, let minute = a["minute"] as? Int, let days = a["days"] as? [Int] else { return }
    center.requestAuthorization(options: [.alert, .sound]) { ok, _ in
      guard ok else { return }
      for day in days {
        for n in 0..<5 {
          let total = hour * 60 + minute + n
          var when = DateComponents()
          when.weekday = (day + (total >= 1440 ? 1 : 0)) % 7 + 1 // Apple counts from Sunday = 1
          when.hour = total / 60 % 24
          when.minute = total % 60
          let note = UNMutableNotificationContent()
          note.title = "Time to get up"
          note.body = "Open Deltoid and do your reps."
          note.sound = .default
          center.add(UNNotificationRequest(identifier: "alarm-\(day)-\(n)", content: note, trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: true)))
        }
      }
    }
  }
}

private final class CameraViews: NSObject, FlutterPlatformViewFactory {
  func create(withFrame frame: CGRect, viewIdentifier id: Int64, arguments args: Any?) -> FlutterPlatformView { CameraView(frame: frame) }
}

private final class CameraView: NSObject, FlutterPlatformView {
  private final class Preview: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
  }

  private let preview: Preview
  init(frame: CGRect) {
    preview = Preview(frame: frame)
    let layer = preview.layer as! AVCaptureVideoPreviewLayer
    layer.session = PoseCamera.shared.session
    layer.videoGravity = .resizeAspectFill
  }

  func view() -> UIView { preview }
}
