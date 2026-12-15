import OrcaPetCore
import SwiftUI

/// The pet: an original chubby orange tabby, drawn from plain shapes.
/// Animates itself; `CatDrawing` does the drawing for one moment in time.
struct CatView: View {
    let mood: PetMood
    /// Seconds between redraws; nil pauses the animation (see `PetModel.frameInterval`).
    let frameInterval: TimeInterval?

    var body: some View {
        // When paused the interval is never used; 1 is only a placeholder.
        TimelineView(.animation(minimumInterval: frameInterval ?? 1, paused: frameInterval == nil)) { context in
            CatDrawing(mood: mood, time: context.date.timeIntervalSinceReferenceDate)
        }
    }
}

/// Draws the cat at time `time` (seconds). Pure function of its inputs, so it
/// can also be rendered to an image.
struct CatDrawing: View {
    let mood: PetMood
    let time: Double

    /// Logical canvas the drawing is authored in; scaled to the view size.
    static let canvas = CGSize(width: 140, height: 150)

    private enum Palette {
        static let fur = Color(red: 0.96, green: 0.62, blue: 0.26)
        static let stripe = Color(red: 0.82, green: 0.42, blue: 0.13)
        static let cream = Color(red: 1.0, green: 0.93, blue: 0.80)
        static let pink = Color(red: 0.97, green: 0.62, blue: 0.66)
        static let ink = Color(red: 0.24, green: 0.16, blue: 0.12)
        static let sign = Color.white
        static let signText = Color(red: 0.85, green: 0.25, blue: 0.18)
        /// The bot badge: blue, so it reads apart from the white sign and its red count.
        static let badge = Color(red: 0.20, green: 0.42, blue: 0.85)
    }

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / Self.canvas.width, size.height / Self.canvas.height)
            context.translateBy(
                x: (size.width - Self.canvas.width * scale) / 2,
                y: (size.height - Self.canvas.height * scale) / 2
            )
            context.scaleBy(x: scale, y: scale)
            draw(in: &context)
        }
        .saturation(mood == .offline ? 0 : 1)
        .opacity(mood == .offline ? 0.75 : 1)
    }

    private var isAwake: Bool { mood != .napping }

    private func draw(in context: inout GraphicsContext) {
        // Bounce while alerting, slow breathing while napping.
        let bounce: CGFloat
        let breathe: CGFloat
        switch mood {
        case .alert:
            bounce = -CGFloat(abs(sin(time * 5.0))) * 10
            breathe = 1
        case .napping:
            bounce = 0
            breathe = 1 + CGFloat(sin(time * 1.6)) * 0.025
        case .offline:
            bounce = 0
            breathe = 1
        }

        // Ground shadow stays put and shrinks as the cat jumps.
        let shadowWidth = 78 + bounce * 1.5
        context.fill(
            Path(ellipseIn: CGRect(x: 70 - shadowWidth / 2, y: 136, width: shadowWidth, height: 8)),
            with: .color(.black.opacity(0.12))
        )

        var cat = context
        cat.translateBy(x: 0, y: bounce)
        // Breathing scales around the cat's feet.
        cat.translateBy(x: 70, y: 138)
        cat.scaleBy(x: 1 / breathe, y: breathe)
        cat.translateBy(x: -70, y: -138)

        drawTail(in: &cat)
        drawBody(in: &cat)
        drawHead(in: &cat)
        if let text = mood.signText {
            drawSign(text, in: &cat)
        } else {
            drawRestingPaws(in: &cat)
            drawSleepZ(in: &context)
        }
    }

    private func drawTail(in context: inout GraphicsContext) {
        let sway = CGFloat(sin(time * (isAwake ? 4.0 : 1.2))) * (isAwake ? 6 : 3)
        var tail = Path()
        tail.move(to: CGPoint(x: 100, y: 124))
        tail.addCurve(
            to: CGPoint(x: 122 + sway, y: 84),
            control1: CGPoint(x: 128, y: 126),
            control2: CGPoint(x: 130 + sway, y: 100)
        )
        context.stroke(tail, with: .color(Palette.fur), style: StrokeStyle(lineWidth: 11, lineCap: .round))
        // Two rings and a cream tip.
        for offset in [CGFloat(0.45), 0.7] {
            let ring = tail.trimmedPath(from: offset, to: offset + 0.06)
            context.stroke(ring, with: .color(Palette.stripe), style: StrokeStyle(lineWidth: 11, lineCap: .butt))
        }
        context.stroke(
            tail.trimmedPath(from: 0.9, to: 1),
            with: .color(Palette.cream),
            style: StrokeStyle(lineWidth: 11, lineCap: .round)
        )
    }

    private func drawBody(in context: inout GraphicsContext) {
        let body = Path(ellipseIn: CGRect(x: 30, y: 88, width: 80, height: 52))
        context.fill(body, with: .color(Palette.fur))
        // Back stripes, clipped to the body.
        var striped = context
        striped.clip(to: body)
        for x in [CGFloat(34), 46, 94, 106] {
            striped.fill(
                Path(roundedRect: CGRect(x: x - 3, y: 86, width: 6, height: 18), cornerRadius: 3),
                with: .color(Palette.stripe)
            )
        }
        context.fill(Path(ellipseIn: CGRect(x: 48, y: 100, width: 44, height: 36)), with: .color(Palette.cream))
        // Back feet.
        for x in [CGFloat(38), 86] {
            context.fill(Path(ellipseIn: CGRect(x: x, y: 128, width: 18, height: 11)), with: .color(Palette.fur))
        }
    }

    private func drawHead(in context: inout GraphicsContext) {
        // Ears, slightly rounded triangles.
        for flip in [CGFloat(-1), 1] {
            var ear = Path()
            ear.move(to: CGPoint(x: 70 + flip * 14, y: 42))
            ear.addQuadCurve(to: CGPoint(x: 70 + flip * 30, y: 20), control: CGPoint(x: 70 + flip * 20, y: 28))
            ear.addQuadCurve(to: CGPoint(x: 70 + flip * 36, y: 54), control: CGPoint(x: 70 + flip * 38, y: 34))
            ear.closeSubpath()
            context.fill(ear, with: .color(Palette.fur))
            var inner = Path()
            inner.move(to: CGPoint(x: 70 + flip * 19, y: 42))
            inner.addLine(to: CGPoint(x: 70 + flip * 29, y: 28))
            inner.addLine(to: CGPoint(x: 70 + flip * 32, y: 48))
            inner.closeSubpath()
            context.fill(inner, with: .color(Palette.pink))
        }

        let head = Path(ellipseIn: CGRect(x: 30, y: 34, width: 80, height: 64))
        context.fill(head, with: .color(Palette.fur))

        // Forehead: three short stripes; cheeks: two whisker-pad stripes each side.
        var striped = context
        striped.clip(to: head)
        for (x, height) in [(CGFloat(62), CGFloat(12)), (70, 15), (78, 12)] {
            striped.fill(
                Path(roundedRect: CGRect(x: x - 2.5, y: 33, width: 5, height: height), cornerRadius: 2.5),
                with: .color(Palette.stripe)
            )
        }
        for flip in [CGFloat(-1), 1] {
            for y in [CGFloat(62), 70] {
                let x = flip < 0 ? CGFloat(28) : 98
                striped.fill(
                    Path(roundedRect: CGRect(x: x, y: y, width: 14, height: 4), cornerRadius: 2),
                    with: .color(Palette.stripe)
                )
            }
        }

        // Muzzle, blush, nose, mouth.
        context.fill(Path(ellipseIn: CGRect(x: 54, y: 66, width: 32, height: 22)), with: .color(Palette.cream))
        for x in [CGFloat(40), 88] {
            context.fill(Path(ellipseIn: CGRect(x: x, y: 70, width: 12, height: 7)), with: .color(Palette.pink.opacity(0.7)))
        }
        var nose = Path()
        nose.move(to: CGPoint(x: 66, y: 69))
        nose.addLine(to: CGPoint(x: 74, y: 69))
        nose.addLine(to: CGPoint(x: 70, y: 74))
        nose.closeSubpath()
        context.fill(nose, with: .color(Palette.pink))
        var mouth = Path()
        mouth.move(to: CGPoint(x: 70, y: 74))
        mouth.addQuadCurve(to: CGPoint(x: 64, y: 78), control: CGPoint(x: 69, y: 79))
        mouth.move(to: CGPoint(x: 70, y: 74))
        mouth.addQuadCurve(to: CGPoint(x: 76, y: 78), control: CGPoint(x: 71, y: 79))
        context.stroke(mouth, with: .color(Palette.ink), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))

        drawEyes(in: &context)
    }

    private func drawEyes(in context: inout GraphicsContext) {
        let centers = [CGPoint(x: 55, y: 60), CGPoint(x: 85, y: 60)]
        if isAwake {
            // Blink briefly every few seconds.
            let blinking = time.truncatingRemainder(dividingBy: 3.7) < 0.12
            for center in centers {
                if blinking {
                    var line = Path()
                    line.move(to: CGPoint(x: center.x - 5, y: center.y))
                    line.addLine(to: CGPoint(x: center.x + 5, y: center.y))
                    context.stroke(line, with: .color(Palette.ink), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                } else {
                    context.fill(
                        Path(ellipseIn: CGRect(x: center.x - 5, y: center.y - 6.5, width: 10, height: 13)),
                        with: .color(Palette.ink)
                    )
                    context.fill(
                        Path(ellipseIn: CGRect(x: center.x - 2.5, y: center.y - 4.5, width: 4, height: 4)),
                        with: .color(.white)
                    )
                }
            }
        } else {
            // Closed, contented eyes.
            for center in centers {
                var arc = Path()
                arc.move(to: CGPoint(x: center.x - 6, y: center.y - 1))
                arc.addQuadCurve(to: CGPoint(x: center.x + 6, y: center.y - 1), control: CGPoint(x: center.x, y: center.y + 5))
                context.stroke(arc, with: .color(Palette.ink), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            }
        }
    }

    private func drawRestingPaws(in context: inout GraphicsContext) {
        for x in [CGFloat(50), 76] {
            context.fill(Path(ellipseIn: CGRect(x: x, y: 126, width: 16, height: 11)), with: .color(Palette.cream))
        }
    }

    private func drawSign(_ text: String, in context: inout GraphicsContext) {
        let rect = CGRect(x: 44, y: 94, width: 52, height: 34)
        context.fill(Path(roundedRect: rect.offsetBy(dx: 0, dy: 2), cornerRadius: 6), with: .color(.black.opacity(0.12)))
        context.fill(Path(roundedRect: rect, cornerRadius: 6), with: .color(Palette.sign))
        context.stroke(Path(roundedRect: rect, cornerRadius: 6), with: .color(Palette.stripe), lineWidth: 2)
        let label = Text(text)
            .font(.system(size: text.count > 2 ? 17 : 22, weight: .heavy, design: .rounded))
            .foregroundColor(Palette.signText)
        context.draw(label, at: CGPoint(x: rect.midX, y: rect.midY + 1))
        if let badge = mood.badgeText {
            drawBadge(badge, at: CGPoint(x: rect.maxX - 2, y: rect.minY + 2), in: &context)
        }
        // Both front paws grip the bottom corners of the sign.
        for x in [CGFloat(38), 86] {
            let paw = CGRect(x: x, y: 116, width: 16, height: 13)
            context.fill(Path(ellipseIn: paw), with: .color(Palette.fur))
            context.fill(Path(ellipseIn: paw.insetBy(dx: 3, dy: 3).offsetBy(dx: 0, dy: 1.5)), with: .color(Palette.cream))
        }
    }

    /// The bots' Needs you count: a small round badge on the sign's top-right
    /// corner, a capsule when the count has more than one digit.
    private func drawBadge(_ text: String, at center: CGPoint, in context: inout GraphicsContext) {
        let height: CGFloat = 18
        let width = max(height, CGFloat(text.count) * 7 + 8)
        let rect = CGRect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height)
        let shape = Path(roundedRect: rect, cornerRadius: height / 2)
        context.fill(shape, with: .color(Palette.badge))
        context.stroke(shape, with: .color(.white), lineWidth: 1.5)
        let label = Text(text)
            .font(.system(size: 11, weight: .heavy, design: .rounded))
            .foregroundColor(.white)
        context.draw(label, at: CGPoint(x: rect.midX, y: rect.midY))
    }

    private func drawSleepZ(in context: inout GraphicsContext) {
        for index in 0..<2 {
            let phase = (time * 0.5 + Double(index) * 0.5).truncatingRemainder(dividingBy: 1)
            let point = CGPoint(x: 112 + phase * 14, y: 40 - phase * 30)
            let z = Text("z")
                .font(.system(size: 11 + phase * 7, weight: .bold, design: .rounded))
                .foregroundColor(Palette.ink.opacity(1 - phase))
            context.draw(z, at: point)
        }
    }
}
