//
//  ComputerControlTools.swift
//  leanring-buddy
//
//  LLM tool definitions and handlers for computer control.
//  Provides structured tool calling interface for AI to control the computer.
//

import Foundation
import CoreGraphics
import AppKit

/// Tool definitions for computer control
struct ComputerControlTools {

    // MARK: - Tool Definitions

    /// All available computer control tools
    // MARK: - System Tools

    // Screenshot tool - commented out to prevent overuse in tool loops
    /*
    static let takeScreenshotTool: [String: Any] = [
        "name": "take_screenshot",
        "description": "Take a screenshot and save it to the user's Desktop. Use this when the user asks to capture the screen, take a screenshot, or save what's on screen.",
        "parameters": [
            "type": "object",
            "properties": [
                "filename": [
                    "type": "string",
                    "description": "Optional filename for the screenshot (without extension). Defaults to 'Screenshot-YYYY-MM-DD-HH-MM-SS.png'"
                ]
            ]
        ]
    ]
    */

    static let allTools: [[String: Any]] = [
        // Mouse tools
        mouseClickTool,
        mouseDoubleClickTool,
        mouseDragTool,
        mouseScrollTool,

        // Keyboard tools
        keyboardTypeTool,
        keyboardPressKeyTool,
        keyboardShortcutTool,

        // Application tools
        launchApplicationTool,
        switchApplicationTool,
        closeApplicationTool,
        listApplicationsTool,

        // Window tools
        listWindowsTool,
        focusWindowTool,
        moveWindowTool,
        resizeWindowTool

        // Screenshot tool removed to prevent overuse
        // takeScreenshotTool
    ]

    // MARK: - Mouse Tools

    static let mouseClickTool: [String: Any] = [
        "name": "click_mouse",
        "description": "Click the mouse at specified coordinates. Use this to click buttons, links, or UI elements.",
        "parameters": [
            "type": "object",
            "properties": [
                "x": [
                    "type": "number",
                    "description": "X coordinate on screen (in pixels)"
                ],
                "y": [
                    "type": "number",
                    "description": "Y coordinate on screen (in pixels)"
                ],
                "button": [
                    "type": "string",
                    "enum": ["left", "right", "middle"],
                    "description": "Mouse button to click",
                    "default": "left"
                ]
            ],
            "required": ["x", "y"]
        ]
    ]

    static let mouseDoubleClickTool: [String: Any] = [
        "name": "double_click_mouse",
        "description": "Double-click the mouse at specified coordinates. Use this to open files or folders.",
        "parameters": [
            "type": "object",
            "properties": [
                "x": [
                    "type": "number",
                    "description": "X coordinate on screen (in pixels)"
                ],
                "y": [
                    "type": "number",
                    "description": "Y coordinate on screen (in pixels)"
                ]
            ],
            "required": ["x", "y"]
        ]
    ]

    static let mouseDragTool: [String: Any] = [
        "name": "drag_mouse",
        "description": "Drag from one point to another. Use this to move windows, select text, or drag and drop items.",
        "parameters": [
            "type": "object",
            "properties": [
                "start_x": [
                    "type": "number",
                    "description": "Starting X coordinate"
                ],
                "start_y": [
                    "type": "number",
                    "description": "Starting Y coordinate"
                ],
                "end_x": [
                    "type": "number",
                    "description": "Ending X coordinate"
                ],
                "end_y": [
                    "type": "number",
                    "description": "Ending Y coordinate"
                ]
            ],
            "required": ["start_x", "start_y", "end_x", "end_y"]
        ]
    ]

    static let mouseScrollTool: [String: Any] = [
        "name": "scroll",
        "description": "Scroll the page or window. Positive deltaY scrolls down, negative scrolls up.",
        "parameters": [
            "type": "object",
            "properties": [
                "delta_x": [
                    "type": "integer",
                    "description": "Horizontal scroll amount (positive = right, negative = left)",
                    "default": 0
                ],
                "delta_y": [
                    "type": "integer",
                    "description": "Vertical scroll amount (positive = down, negative = up)"
                ]
            ],
            "required": ["delta_y"]
        ]
    ]

    // MARK: - Keyboard Tools

    static let keyboardTypeTool: [String: Any] = [
        "name": "type_text",
        "description": "Type text at the current cursor position. Use this to enter text into fields, documents, or search boxes.",
        "parameters": [
            "type": "object",
            "properties": [
                "text": [
                    "type": "string",
                    "description": "Text to type"
                ]
            ],
            "required": ["text"]
        ]
    ]

    static let keyboardPressKeyTool: [String: Any] = [
        "name": "press_key",
        "description": "Press a special key like Enter, Tab, Escape, or Arrow keys.",
        "parameters": [
            "type": "object",
            "properties": [
                "key": [
                    "type": "string",
                    "enum": ["return", "tab", "escape", "delete", "space", "up", "down", "left", "right"],
                    "description": "Key to press"
                ]
            ],
            "required": ["key"]
        ]
    ]

    static let keyboardShortcutTool: [String: Any] = [
        "name": "press_shortcut",
        "description": "Press a keyboard shortcut like Cmd+C (copy), Cmd+V (paste), Cmd+Z (undo).",
        "parameters": [
            "type": "object",
            "properties": [
                "shortcut": [
                    "type": "string",
                    "enum": ["copy", "paste", "cut", "undo", "redo", "select_all", "save", "quit", "close_window", "new_window", "new_tab"],
                    "description": "Keyboard shortcut to press"
                ]
            ],
            "required": ["shortcut"]
        ]
    ]

    // MARK: - Application Tools

    static let launchApplicationTool: [String: Any] = [
        "name": "launch_application",
        "description": "Launch an application by name. Examples: 'Safari', 'Terminal', 'TextEdit'.",
        "parameters": [
            "type": "object",
            "properties": [
                "name": [
                    "type": "string",
                    "description": "Application name or bundle identifier"
                ]
            ],
            "required": ["name"]
        ]
    ]

    static let switchApplicationTool: [String: Any] = [
        "name": "switch_application",
        "description": "Switch to (activate) an already running application.",
        "parameters": [
            "type": "object",
            "properties": [
                "name": [
                    "type": "string",
                    "description": "Application name"
                ]
            ],
            "required": ["name"]
        ]
    ]

    static let closeApplicationTool: [String: Any] = [
        "name": "close_application",
        "description": "Close (quit) an application.",
        "parameters": [
            "type": "object",
            "properties": [
                "name": [
                    "type": "string",
                    "description": "Application name"
                ]
            ],
            "required": ["name"]
        ]
    ]

    static let listApplicationsTool: [String: Any] = [
        "name": "list_applications",
        "description": "List all currently running applications.",
        "parameters": [
            "type": "object",
            "properties": [:]
        ]
    ]

    // MARK: - Window Tools

    static let listWindowsTool: [String: Any] = [
        "name": "list_windows",
        "description": "List all visible windows on screen with their positions and sizes.",
        "parameters": [
            "type": "object",
            "properties": [:]
        ]
    ]

    static let focusWindowTool: [String: Any] = [
        "name": "focus_window",
        "description": "Focus (bring to front) a specific window by its ID.",
        "parameters": [
            "type": "object",
            "properties": [
                "window_id": [
                    "type": "integer",
                    "description": "Window ID from list_windows"
                ]
            ],
            "required": ["window_id"]
        ]
    ]

    static let moveWindowTool: [String: Any] = [
        "name": "move_window",
        "description": "Move a window to a new position.",
        "parameters": [
            "type": "object",
            "properties": [
                "window_id": [
                    "type": "integer",
                    "description": "Window ID from list_windows"
                ],
                "x": [
                    "type": "number",
                    "description": "New X position"
                ],
                "y": [
                    "type": "number",
                    "description": "New Y position"
                ]
            ],
            "required": ["window_id", "x", "y"]
        ]
    ]

    static let resizeWindowTool: [String: Any] = [
        "name": "resize_window",
        "description": "Resize a window to new dimensions.",
        "parameters": [
            "type": "object",
            "properties": [
                "window_id": [
                    "type": "integer",
                    "description": "Window ID from list_windows"
                ],
                "width": [
                    "type": "number",
                    "description": "New width in pixels"
                ],
                "height": [
                    "type": "number",
                    "description": "New height in pixels"
                ]
            ],
            "required": ["window_id", "width", "height"]
        ]
    ]

    // MARK: - Tool Handler

    /// Execute a tool call
    @MainActor
    static func handleToolCall(name: String, parameters: [String: Any]) async throws -> String {
        // Route search tools to SearchTools handler
        if name == "web_search" {
            return try await SearchTools.handleSearchToolCall(name: name, parameters: parameters)
        }

        // Handle computer control tools
        let manager = ComputerControlManager.shared

        // Ensure computer control is enabled for control tools
        if !manager.isEnabled {
            throw ComputerControlError.permissionDenied("Computer control must be enabled first")
        }

        switch name {
        // Mouse tools
        case "click_mouse":
            let x = parameters["x"] as! Double
            let y = parameters["y"] as! Double
            let button = MouseButton(rawValue: parameters["button"] as? String ?? "left") ?? .left
            try await manager.click(at: CGPoint(x: x, y: y), button: button)
            return "Clicked \(button.rawValue) button at (\(Int(x)), \(Int(y)))"

        case "double_click_mouse":
            let x = parameters["x"] as! Double
            let y = parameters["y"] as! Double
            try await manager.doubleClick(at: CGPoint(x: x, y: y))
            return "Double-clicked at (\(Int(x)), \(Int(y)))"

        case "drag_mouse":
            let startX = parameters["start_x"] as! Double
            let startY = parameters["start_y"] as! Double
            let endX = parameters["end_x"] as! Double
            let endY = parameters["end_y"] as! Double
            try await manager.drag(from: CGPoint(x: startX, y: startY),
                                  to: CGPoint(x: endX, y: endY))
            return "Dragged from (\(Int(startX)), \(Int(startY))) to (\(Int(endX)), \(Int(endY)))"

        case "scroll":
            let deltaX = parameters["delta_x"] as? Int32 ?? 0
            let deltaY = parameters["delta_y"] as! Int32
            try await manager.scroll(deltaX: deltaX, deltaY: deltaY)
            return "Scrolled by (\(deltaX), \(deltaY))"

        // Keyboard tools
        case "type_text":
            let text = parameters["text"] as! String
            try await manager.type(text)
            return "Typed: \(text)"

        case "press_key":
            let keyString = parameters["key"] as! String
            let key = keyCodeFromString(keyString)
            try await manager.pressKey(key)
            return "Pressed key: \(keyString)"

        case "press_shortcut":
            let shortcut = parameters["shortcut"] as! String
            let combination = keyCombinationFromString(shortcut)
            try await manager.pressKeyCombination(combination)
            return "Pressed shortcut: \(shortcut)"

        // Application tools
        case "launch_application":
            let name = parameters["name"] as! String
            let app = try await manager.launchApplication(name)
            return "Launched \(app.name)"

        case "switch_application":
            let name = parameters["name"] as! String
            try await manager.switchToApplication(name)
            return "Switched to \(name)"

        case "close_application":
            let name = parameters["name"] as! String
            try await manager.closeApplication(name)
            return "Closed \(name)"

        case "list_applications":
            let apps = try await manager.listRunningApplications()
            let appList = apps.map { "\($0.name) (\($0.bundleIdentifier ?? "unknown"))" }.joined(separator: ", ")
            return "Running applications: \(appList)"

        // Window tools
        case "list_windows":
            let windows = try await manager.listWindows()
            let windowList = windows.map {
                "ID:\($0.id) - \($0.title ?? "Untitled") [\($0.ownerName ?? "Unknown")] at (\(Int($0.bounds.origin.x)), \(Int($0.bounds.origin.y))) size \(Int($0.bounds.width))x\(Int($0.bounds.height))"
            }.joined(separator: "\n")
            return "Windows:\n\(windowList)"

        case "focus_window":
            let windowID = CGWindowID(parameters["window_id"] as! Int)
            try await manager.focusWindow(id: windowID)
            return "Focused window \(windowID)"

        case "move_window":
            let windowID = CGWindowID(parameters["window_id"] as! Int)
            let x = parameters["x"] as! Double
            let y = parameters["y"] as! Double
            try await manager.moveWindow(id: windowID, to: CGPoint(x: x, y: y))
            return "Moved window \(windowID) to (\(Int(x)), \(Int(y)))"

        case "resize_window":
            let windowID = CGWindowID(parameters["window_id"] as! Int)
            let width = parameters["width"] as! Double
            let height = parameters["height"] as! Double
            try await manager.resizeWindow(id: windowID, to: CGSize(width: width, height: height))
            return "Resized window \(windowID) to \(Int(width))x\(Int(height))"

        // System Tools
        case "take_screenshot":
            let filename = parameters["filename"] as? String
            let path = try await takeScreenshot(filename: filename)
            return "Screenshot saved to: \(path)"

        default:
            throw ComputerControlError.operationFailed("Unknown tool: \(name)")
        }
    }

    // MARK: - Helper Methods

    private static func keyCodeFromString(_ string: String) -> KeyCode {
        switch string.lowercased() {
        case "return": return .returnKey
        case "tab": return .tab
        case "escape": return .escape
        case "delete": return .delete
        case "space": return .space
        case "up": return .upArrow
        case "down": return .downArrow
        case "left": return .leftArrow
        case "right": return .rightArrow
        default: return .returnKey
        }
    }

    private static func keyCombinationFromString(_ string: String) -> KeyCombination {
        switch string.lowercased() {
        case "copy": return .copy
        case "paste": return .paste
        case "cut": return .cut
        case "undo": return .undo
        case "redo": return .redo
        case "select_all": return .selectAll
        case "save": return .save
        case "quit": return .quit
        case "close_window": return .closeWindow
        case "new_window": return .newWindow
        case "new_tab": return .newTab
        default: return .copy
        }
    }

    // MARK: - Screenshot Helper

    private static func takeScreenshot(filename: String?) async throws -> String {
        // Generate filename
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd-HH-mm-ss"
        let timestamp = dateFormatter.string(from: Date())
        let finalFilename = filename ?? "Screenshot-\(timestamp)"

        // Get Desktop path
        let desktopPath = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Desktop")
        let filePath = desktopPath
            .appendingPathComponent(finalFilename)
            .appendingPathExtension("png")

        // Capture main screen
        guard let screen = NSScreen.main else {
            throw ComputerControlError.operationFailed("No screen available")
        }

        guard let cgImage = CGWindowListCreateImage(
            screen.frame,
            .optionOnScreenOnly,
            kCGNullWindowID,
            [.bestResolution, .boundsIgnoreFraming]
        ) else {
            throw ComputerControlError.operationFailed("Failed to capture screenshot")
        }

        // Convert to NSImage and save
        let nsImage = NSImage(cgImage: cgImage, size: screen.frame.size)

        guard let tiffData = nsImage.tiffRepresentation,
              let bitmapImage = NSBitmapImageRep(data: tiffData),
              let pngData = bitmapImage.representation(using: .png, properties: [:]) else {
            throw ComputerControlError.operationFailed("Failed to convert screenshot to PNG")
        }

        try pngData.write(to: filePath)

        return filePath.path
    }
}
