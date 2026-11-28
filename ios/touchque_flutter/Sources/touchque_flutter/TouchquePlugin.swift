//
//  TouchquePlugin.swift
//  touchque_flutter
//
//  Moves calls and events between Dart and TouchqueBridge, which does the work.
//

import Flutter
import UIKit
#if canImport(TouchqueBridge)
import TouchqueBridge // Swift Package Manager
#else
import Touchque // CocoaPods: one Touchque module
#endif

public final class TouchquePlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
    /// TouchqueBridge is one per app, but every Flutter engine (add-to-app,
    /// FlutterEngineGroup, a background task) registers its own plugin. Events
    /// go to each plugin whose Dart side listens, so a second engine cannot take
    /// them from the first. Weak: a plugin leaves with its engine. Main thread only.
    private static let listening = NSHashTable<TouchquePlugin>.weakObjects()
    private var sink: FlutterEventSink?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let plugin = TouchquePlugin()
        registrar.addMethodCallDelegate(plugin, channel: FlutterMethodChannel(name: "com.touchque/sdk", binaryMessenger: registrar.messenger()))
        FlutterEventChannel(name: "com.touchque/sdk/events", binaryMessenger: registrar.messenger()).setStreamHandler(plugin)
        DispatchQueue.main.async {
            TouchqueBridge.shared.emit = { name, body in
                var event = body
                event["type"] = name
                for plugin in TouchquePlugin.listening.allObjects { plugin.sink?(event) }
            }
        }
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let arguments = call.arguments as? [String: Any] ?? [:]
        Task { @MainActor in
            do {
                let value = try await TouchqueBridge.shared.call(call.method, arguments)
                result(value is NSNull ? nil : value)
            } catch let error as TouchqueBridgeError {
                result(FlutterError(code: error.code, message: error.message, details: nil))
            } catch {
                result(FlutterError(code: "unknown", message: error.localizedDescription, details: nil))
            }
        }
    }

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        sink = events
        Self.listening.add(self)
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        sink = nil
        Self.listening.remove(self)
        return nil
    }
}
