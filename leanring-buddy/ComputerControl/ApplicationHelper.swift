//
//  ApplicationHelper.swift
//  leanring-buddy
//
//  Provides application management functionality.
//  Handles launching, switching, and querying applications.
//

import Foundation
import AppKit
import CoreGraphics

/// Helper class for application control operations
@MainActor
final class ApplicationHelper: ApplicationControlProtocol, @unchecked Sendable {

    // MARK: - Properties

    /// Shared instance for convenience
    static let shared = ApplicationHelper()

    /// Timeout for application launch (in seconds)
    private let launchTimeout: TimeInterval = 10.0

    // MARK: - Initialization

    init() {}

    // MARK: - ApplicationControlProtocol Implementation

    func launchApplication(name: String) async throws -> AppInfo {
        // Try to find application by name or bundle ID
        guard let appURL = findApplicationURL(name: name) else {
            throw ComputerControlError.applicationNotFound(name)
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true

        return try await withCheckedThrowingContinuation { continuation in
            NSWorkspace.shared.openApplication(at: appURL, configuration: configuration) { app, error in
                if let error = error {
                    continuation.resume(throwing: ComputerControlError.operationFailed("Failed to launch \(name): \(error.localizedDescription)"))
                    return
                }

                guard let app = app else {
                    continuation.resume(throwing: ComputerControlError.operationFailed("Application launched but not found: \(name)"))
                    return
                }

                let appInfo = AppInfo(
                    name: app.localizedName ?? name,
                    bundleIdentifier: app.bundleIdentifier,
                    processIdentifier: app.processIdentifier,
                    isActive: app.isActive,
                    isHidden: app.isHidden
                )

                print("🚀 ApplicationHelper: Launched \(appInfo.name)")
                continuation.resume(returning: appInfo)
            }
        }
    }

    func switchToApplication(name: String) async throws {
        // Find the running application
        guard let app = findRunningApplication(name: name) else {
            throw ComputerControlError.applicationNotFound(name)
        }

        // Activate the application
        let success = app.activate(options: .activateIgnoringOtherApps)

        guard success else {
            throw ComputerControlError.operationFailed("Failed to activate \(name)")
        }

        print("🔄 ApplicationHelper: Switched to \(app.localizedName ?? name)")
    }

    func closeApplication(name: String) async throws {
        // Find the running application
        guard let app = findRunningApplication(name: name) else {
            throw ComputerControlError.applicationNotFound(name)
        }

        // Try to terminate gracefully first
        let terminated = app.terminate()

        if !terminated {
            // Force quit if graceful termination fails
            let forceQuit = app.forceTerminate()
            guard forceQuit else {
                throw ComputerControlError.operationFailed("Failed to close \(name)")
            }
        }

        print("❌ ApplicationHelper: Closed \(app.localizedName ?? name)")
    }

    func listRunningApplications() async throws -> [AppInfo] {
        let runningApps = NSWorkspace.shared.runningApplications

        // Filter out background apps and system processes
        let userApps = runningApps.filter { app in
            app.activationPolicy == .regular
        }

        let appInfos = userApps.map { app in
            AppInfo(
                name: app.localizedName ?? "Unknown",
                bundleIdentifier: app.bundleIdentifier,
                processIdentifier: app.processIdentifier,
                isActive: app.isActive,
                isHidden: app.isHidden
            )
        }

        print("📋 ApplicationHelper: Listed \(appInfos.count) running applications")
        return appInfos
    }

    func getFrontmostApplication() async throws -> AppInfo? {
        guard let frontApp = NSWorkspace.shared.frontmostApplication else {
            return nil
        }

        return AppInfo(
            name: frontApp.localizedName ?? "Unknown",
            bundleIdentifier: frontApp.bundleIdentifier,
            processIdentifier: frontApp.processIdentifier,
            isActive: frontApp.isActive,
            isHidden: frontApp.isHidden
        )
    }

    // MARK: - Private Helper Methods

    /// Find application URL by name or bundle ID
    private func findApplicationURL(name: String) -> URL? {
        // Try as bundle ID first
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: name) {
            return url
        }

        // Try as application name
        let appName = name.hasSuffix(".app") ? name : "\(name).app"

        // Search in common locations
        let searchPaths = [
            "/Applications",
            "/System/Applications",
            "~/Applications"
        ]

        for path in searchPaths {
            let expandedPath = NSString(string: path).expandingTildeInPath
            let appPath = "\(expandedPath)/\(appName)"

            if FileManager.default.fileExists(atPath: appPath) {
                return URL(fileURLWithPath: appPath)
            }
        }

        // Use Spotlight to search
        if let url = findApplicationUsingSpotlight(name: name) {
            return url
        }

        return nil
    }

    /// Find application using Spotlight
    private func findApplicationUsingSpotlight(name: String) -> URL? {
        let query = NSMetadataQuery()
        query.predicate = NSPredicate(format: "kMDItemContentType == 'com.apple.application-bundle' AND kMDItemFSName LIKE[c] %@", "*\(name)*")
        query.searchScopes = [
            NSMetadataQueryLocalComputerScope
        ]

        query.start()

        // Wait briefly for results
        Thread.sleep(forTimeInterval: 0.5)
        query.stop()

        guard let result = query.results.first as? NSMetadataItem,
              let path = result.value(forAttribute: NSMetadataItemPathKey) as? String else {
            return nil
        }

        return URL(fileURLWithPath: path)
    }

    /// Find a running application by name or bundle ID
    private func findRunningApplication(name: String) -> NSRunningApplication? {
        let runningApps = NSWorkspace.shared.runningApplications

        // Try exact bundle ID match
        if let app = runningApps.first(where: { $0.bundleIdentifier == name }) {
            return app
        }

        // Try name match (case-insensitive)
        if let app = runningApps.first(where: {
            $0.localizedName?.lowercased() == name.lowercased()
        }) {
            return app
        }

        // Try partial name match
        if let app = runningApps.first(where: {
            $0.localizedName?.lowercased().contains(name.lowercased()) == true
        }) {
            return app
        }

        return nil
    }
}
