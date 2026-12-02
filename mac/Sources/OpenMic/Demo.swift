import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// Renders the README demo GIF offscreen: tap the key, speak, tap again, the transcript is pasted.
/// Every frame is drawn from a time value, so the result is the same on every run.
@MainActor
enum Demo {
    static let fps = 15.0
    static let length = 8.0
    static let size = CGSize(width: 880, height: 520)

    // Storyboard, in seconds.
    static let pressStart = 1.0
    static let pressStop = 4.4
    static let pasteAt = 5.4
    static let pillGone = 7.0

    static let transcript = "Hi Sarah, the launch plan looks great. Let's ship the beta on Monday and send the announcement Tuesday morning. I'll draft the post tonight."

    static func render(to url: URL) {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString,
                                                          Int(length * fps), nil) else { return }
        CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        let frameProps = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1 / fps]] as CFDictionary
        for i in 0..<Int(length * fps) {
            let r = ImageRenderer(content: DemoScene(t: Double(i) / fps).frame(width: size.width, height: size.height))
            r.scale = 1.5
            if let img = r.cgImage { CGImageDestinationAddImage(dest, img, frameProps) }
        }
        CGImageDestinationFinalize(dest)
        print("wrote \(url.path)")
    }
}

private struct DemoScene: View {
    let t: Double

    private var phase: String {
        switch t {
        case ..<Demo.pressStart: return "idle"
        case ..<Demo.pressStop: return "listening"
        case ..<Demo.pasteAt: return "transcribing"
        case ..<Demo.pillGone: return "pasted"
        default: return "done"
        }
    }
    private var pasted: Bool { t >= Demo.pasteAt }

    var body: some View {
        ZStack {
            Color(red: 0.08, green: 0.08, blue: 0.1)
            VStack(spacing: 0) {
                compose.padding(.top, 36)
                Spacer()
                ZStack {
                    if phase != "idle" && phase != "done" { pill.transition(.identity) }
                }
                .frame(height: 50)
                hint.padding(.top, 18).padding(.bottom, 26)
            }
        }
        .environment(\.colorScheme, .dark)
    }

    // MARK: compose window

    private var compose: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                ForEach([Color.red, .yellow, .green], id: \.self) { Circle().fill($0.opacity(0.85)).frame(width: 12, height: 12) }
                Spacer()
                Text("New Message").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
                Spacer()
                Color.clear.frame(width: 52, height: 12)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            Divider().overlay(Color.white.opacity(0.08))
            field("To:", "Sarah Miller")
            field("Subject:", "Launch plan")
            Group {
                if pasted {
                    (Text(Demo.transcript) + Text(caretOn ? "|" : " ").foregroundColor(Brand.violet))
                } else {
                    Text(caretOn ? "|" : " ").foregroundColor(Brand.violet)
                }
            }
            .font(.system(size: 17)).lineSpacing(5).foregroundStyle(.white.opacity(0.92))
            .frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading)
            .padding(18)
            .background(pasted && t < Demo.pasteAt + 0.6 ? Brand.violet.opacity(0.12 * (1 - (t - Demo.pasteAt) / 0.6)) : .clear)
        }
        .frame(width: 720)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(white: 0.16)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.08)))
    }

    private var caretOn: Bool { Int(t * 2) % 2 == 0 }

    private func field(_ label: String, _ value: String) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(label).foregroundStyle(.white.opacity(0.45))
                Text(value).foregroundStyle(.white.opacity(0.9))
                Spacer()
            }
            .font(.system(size: 14))
            .padding(.horizontal, 18).padding(.vertical, 10)
            Divider().overlay(Color.white.opacity(0.08))
        }
    }

    // MARK: pill, drawn like the real one from the time value

    private var pill: some View {
        HStack(spacing: 12) {
            switch phase {
            case "listening":
                Circle().fill(Color.red).frame(width: 8, height: 8).opacity(0.75 + 0.25 * sin(t * 4))
                LiveBars(levels: levels, height: 24)
                Text(Format.clock(t - Demo.pressStart))
                    .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.9))
            case "transcribing":
                HStack(spacing: 2.5) {
                    ForEach(0..<7, id: \.self) { i in
                        Capsule().fill(Brand.gradient).frame(width: 3, height: 5 + 11 * (0.5 + 0.5 * sin(t * 6 - Double(i) * 0.7)))
                    }
                }
                .frame(height: 18)
                Text("Transcribing").font(.system(size: 15, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.9))
            default:
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).font(.system(size: 18))
                Text("Pasted").font(.system(size: 15, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.9))
            }
        }
        .padding(.horizontal, 18)
        .frame(height: 46)
        .background(
            Capsule().fill(Color.black.opacity(0.85))
                .overlay(Capsule().strokeBorder(.white.opacity(0.16)))
        )
        .scaleEffect(pop)
    }

    /// Short spring-like pop when the pill appears.
    private var pop: CGFloat {
        let since = t - Demo.pressStart
        return since < 0.25 ? 0.8 + 0.2 * since / 0.25 : 1
    }

    /// Speech-like levels: a few syllable bursts that move along the bars.
    private var levels: [CGFloat] {
        (0..<AudioMeter.barCount).map { i in
            let x = Double(i)
            let speech = 0.5 + 0.5 * sin(t * 9 + x * 0.9) * sin(t * 2.3 + x * 0.35)
            let pause = (sin(t * 1.7) > 0.85) ? 0.25 : 1.0
            return CGFloat(min(1, 0.12 + 0.8 * speech * pause))
        }
    }

    // MARK: key hint

    private var hint: some View {
        let pressed = abs(t - Demo.pressStart) < 0.18 || abs(t - Demo.pressStop) < 0.18
        let caption: String = {
            switch phase {
            case "idle": return "Tap Right Option to dictate"
            case "listening": return "Speak, then tap again"
            case "transcribing": return "ChatGPT transcribes"
            default: return "Pasted where your cursor is"
            }
        }()
        return HStack(spacing: 12) {
            Text("Right ⌥")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(pressed ? AnyShapeStyle(Brand.gradient) : AnyShapeStyle(Color.white.opacity(0.1))))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.white.opacity(0.2)))
                .scaleEffect(pressed ? 0.94 : 1)
            Text(caption).font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.7))
        }
    }
}
