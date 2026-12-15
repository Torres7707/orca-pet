import AppKit
import OrcaPetCore
import SwiftUI

/// Renders the cat in each mood to PNG files, for docs and visual checks.
@MainActor
enum Snapshot {
    static func render(to directory: String) -> Bool {
        let moods: [(String, PetMood)] = [
            ("napping", .napping),
            ("alert", .alert(agents: 3, botItems: 0)),
            ("alert-bots", .alert(agents: 0, botItems: 2)),
            ("alert-both", .alert(agents: 3, botItems: 12)),
            ("offline", .offline),
        ]
        let url = URL(fileURLWithPath: directory, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        for (name, mood) in moods {
            let view = CatDrawing(mood: mood, time: 0.35)
                .frame(width: CatDrawing.canvas.width * 2, height: CatDrawing.canvas.height * 2)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            guard let image = renderer.nsImage,
                  let tiff = image.tiffRepresentation,
                  let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
            else { return false }
            do {
                try png.write(to: url.appendingPathComponent("cat-\(name).png"))
            } catch {
                FileHandle.standardError.write(Data("snapshot failed: \(error)\n".utf8))
                return false
            }
        }
        return true
    }
}
