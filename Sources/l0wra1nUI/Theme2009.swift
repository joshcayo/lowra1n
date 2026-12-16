//
//  Theme2009.swift
//  l0wra1nUI
//
//  2009 iPhone OS skeuomorphic theme system
//  Leather, brushed metal, glossy buttons, stitching, wood grain
//

import SwiftUI

// MARK: - Color Palette (iPhone OS 2/3 era)

extension Color {
    // Leather tones
    static let leatherDark = Color(red: 0.18, green: 0.14, blue: 0.10)
    static let leatherMedium = Color(red: 0.25, green: 0.19, blue: 0.13)
    static let leatherLight = Color(red: 0.32, green: 0.24, blue: 0.16)
    static let leatherStitch = Color(red: 0.12, green: 0.09, blue: 0.06)

    // Brushed metal
    static let brushedDark = Color(red: 0.35, green: 0.35, blue: 0.37)
    static let brushedMid = Color(red: 0.55, green: 0.55, blue: 0.57)
    static let brushedLight = Color(red: 0.72, green: 0.72, blue: 0.74)
    static let brushedHighlight = Color(red: 0.85, green: 0.85, blue: 0.87)
    static let brushedShadow = Color(red: 0.25, green: 0.25, blue: 0.27)

    // Classic blue (iPhone OS selection)
    static let classicBlue = Color(red: 0.0, green: 0.48, blue: 1.0)
    static let classicBlueDark = Color(red: 0.0, green: 0.35, blue: 0.75)
    static let classicBlueGlow = Color(red: 0.0, green: 0.6, blue: 1.0).opacity(0.6)

    // Glossy button gradients
    static let glossyTop = Color(red: 0.95, green: 0.95, blue: 0.97)
    static let glossyMid = Color(red: 0.75, green: 0.75, blue: 0.78)
    static let glossyBottom = Color(red: 0.55, green: 0.55, blue: 0.58)

    // Red (delete/destructive)
    static let classicRed = Color(red: 0.9, green: 0.15, blue: 0.15)
    static let classicRedGlow = Color(red: 1.0, green: 0.3, blue: 0.3).opacity(0.6)

    // Wood grain (for settings panels)
    static let woodDark = Color(red: 0.35, green: 0.25, blue: 0.15)
    static let woodMid = Color(red: 0.48, green: 0.35, blue: 0.22)
    static let woodLight = Color(red: 0.62, green: 0.48, blue: 0.32)

    // Paper/notes
    static let paperYellow = Color(red: 0.98, green: 0.95, blue: 0.82)
    static let paperLines = Color(red: 0.8, green: 0.75, blue: 0.6).opacity(0.4)
    static let paperText = Color(red: 0.15, green: 0.12, blue: 0.08)

    // Text
    static let textOnLeather = Color(red: 0.95, green: 0.92, blue: 0.85)
    static let textOnMetal = Color(red: 0.1, green: 0.1, blue: 0.12)
    static let textOnBlue = Color.white
    static let textSubtle = Color(red: 0.65, green: 0.6, blue: 0.55)
}

// MARK: - Gradients

struct Gradients2009 {
    // Leather background with subtle gradient
    static let leatherBackground = LinearGradient(
        colors: [.leatherDark, .leatherMedium, .leatherDark],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )

    // Brushed metal navigation bar
    static let brushedMetalBar = LinearGradient(
        colors: [.brushedLight, .brushedMid, .brushedDark, .brushedMid, .brushedLight],
        startPoint: .top, endPoint: .bottom
    )

    // Glossy button (enabled)
    static let glossyButton = LinearGradient(
        colors: [.glossyTop, .glossyMid, .glossyBottom],
        startPoint: .top, endPoint: .bottom
    )

    // Glossy button pressed
    static let glossyButtonPressed = LinearGradient(
        colors: [.glossyBottom, .glossyMid, .glossyTop],
        startPoint: .top, endPoint: .bottom
    )

    // Blue selection/button
    static let blueButton = LinearGradient(
        colors: [Color(red: 0.2, green: 0.6, blue: 1.0), .classicBlue, .classicBlueDark],
        startPoint: .top, endPoint: .bottom
    )

    // Blue pressed
    static let blueButtonPressed = LinearGradient(
        colors: [.classicBlueDark, .classicBlue, Color(red: 0.2, green: 0.6, blue: 1.0)],
        startPoint: .top, endPoint: .bottom
    )

    // Red destructive button
    static let redButton = LinearGradient(
        colors: [Color(red: 1.0, green: 0.4, blue: 0.4), .classicRed, Color(red: 0.7, green: 0.1, blue: 0.1)],
        startPoint: .top, endPoint: .bottom
    )

    // Wood panel
    static let woodPanel = LinearGradient(
        colors: [.woodLight, .woodMid, .woodDark, .woodMid, .woodLight],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )

    // Paper background
    static let paperBackground = LinearGradient(
        colors: [.paperYellow, Color(red: 0.95, green: 0.92, blue: 0.78)],
        startPoint: .top, endPoint: .bottom
    )
}

// MARK: - Texture Overlays

struct LeatherTexture: ViewModifier {
    let intensity: Double
    func body(content: Content) -> some View {
        content
            .overlay(
                Canvas { context, size in
                    // Simulate leather grain with noise
                    for _ in 0..<Int(size.width * size.height * 0.0008 * intensity) {
                        let x = Double.random(in: 0..<size.width)
                        let y = Double.random(in: 0..<size.height)
                        let r = Double.random(in: -0.03...0.03)
                        let rect = CGRect(x: x, y: y, width: 1, height: 1)
                        context.fill(Path(rect), with: .color(Color.black.opacity(r + 0.02)))
                    }
                }
                .blendMode(.overlay)
                .allowsHitTesting(false)
            )
    }
}

struct BrushedMetalTexture: ViewModifier {
    func body(content: Content) -> some View {
        content
            .overlay(
                Canvas { context, size in
                    // Horizontal brush strokes
                    for y in stride(from: 0, to: size.height, by: 2) {
                        let opacity = Double.random(in: -0.04...0.04)
                        let rect = CGRect(x: 0, y: y, width: size.width, height: 1)
                        context.fill(Path(rect), with: .color(Color.white.opacity(opacity + 0.02)))
                    }
                }
                .blendMode(.overlay)
                .allowsHitTesting(false)
            )
    }
}

struct Stitching: ViewModifier {
    let edges: Edge.Set
    func body(content: Content) -> some View {
        content
            .overlay(
                GeometryReader { geo in
                    Path { path in
                        let dash: CGFloat = 6
                        let gap: CGFloat = 4
                        let inset: CGFloat = 2

                        if edges.contains(.top) {
                            var x: CGFloat = inset
                            while x < geo.size.width - inset {
                                path.move(to: CGPoint(x: x, y: inset))
                                path.addLine(to: CGPoint(x: min(x + dash, geo.size.width - inset), y: inset))
                                x += dash + gap
                            }
                        }
                        if edges.contains(.bottom) {
                            var x: CGFloat = inset
                            while x < geo.size.width - inset {
                                path.move(to: CGPoint(x: x, y: geo.size.height - inset))
                                path.addLine(to: CGPoint(x: min(x + dash, geo.size.width - inset), y: geo.size.height - inset))
                                x += dash + gap
                            }
                        }
                        if edges.contains(.leading) {
                            var y: CGFloat = inset
                            while y < geo.size.height - inset {
                                path.move(to: CGPoint(x: inset, y: y))
                                path.addLine(to: CGPoint(x: inset, y: min(y + dash, geo.size.height - inset)))
                                y += dash + gap
                            }
                        }
                        if edges.contains(.trailing) {
                            var y: CGFloat = inset
                            while y < geo.size.height - inset {
                                path.move(to: CGPoint(x: geo.size.width - inset, y: y))
                                path.addLine(to: CGPoint(x: geo.size.width - inset, y: min(y + dash, geo.size.height - inset)))
                                y += dash + gap
                            }
                        }
                    }
                    .stroke(.leatherStitch, style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [6, 4]))
                }
                .allowsHitTesting(false)
            )
    }
}

// MARK: - View Extensions

extension View {
    func leatherBackground(intensity: Double = 1.0) -> some View {
        self.background(Gradients2009.leatherBackground)
            .modifier(LeatherTexture(intensity: intensity))
    }

    func brushedMetal() -> some View {
        self.background(Gradients2009.brushedMetalBar)
            .modifier(BrushedMetalTexture())
    }

    func woodPanel() -> some View {
        self.background(Gradients2009.woodPanel)
    }

    func paperBackground() -> some View {
        self.background(Gradients2009.paperBackground)
            .overlay(
                Canvas { context, size in
                    // Paper lines
                    for y in stride(from: 40, to: size.height, by: 32) {
                        let rect = CGRect(x: 20, y: y, width: size.width - 40, height: 0.5)
                        context.fill(Path(rect), with: .color(.paperLines))
                    }
                    // Red margin line
                    let marginRect = CGRect(x: 60, y: 0, width: 1, height: size.height)
                    context.fill(Path(marginRect), with: .color(Color.red.opacity(0.4)))
                }
                .allowsHitTesting(false)
            )
    }

    func stitched(_ edges: Edge.Set = .all) -> some View {
        self.modifier(Stitching(edges: edges))
    }

    // Classic 2009 glossy button style
    func glossyButton(isPressed: Bool = false, tint: ButtonTint = .silver) -> some View {
        self
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(tint.gradient(isPressed: isPressed))
                    .overlay(
                        // Top gloss highlight
                        RoundedRectangle(cornerRadius: 8)
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.4), Color.clear],
                                    startPoint: .top, endPoint: .bottom
                                )
                            )
                            .padding(1)
                            .mask(RoundedRectangle(cornerRadius: 8).stroke(lineWidth: 1))
                    )
                    .overlay(
                        // Subtle inner shadow
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.black.opacity(0.2), lineWidth: 0.5)
                    )
                    .shadow(color: .black.opacity(0.3), radius: isPressed ? 1 : 3, x: 0, y: isPressed ? 1 : 2)
            )
            .scaleEffect(isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.1), value: isPressed)
    }

    // Blue iPhone OS style button
    func classicBlueButton(isPressed: Bool = false) -> some View {
        self
            .font(.system(size: 17, weight: .semibold))
            .foregroundColor(.textOnBlue)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isPressed ? Gradients2009.blueButtonPressed : Gradients2009.blueButton)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.3), Color.clear],
                                    startPoint: .top, endPoint: .center
                                )
                            )
                            .padding(1)
                            .mask(RoundedRectangle(cornerRadius: 10).stroke(lineWidth: 1))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
                    )
                    .shadow(color: .classicBlueGlow, radius: isPressed ? 2 : 6, x: 0, y: 0)
                    .shadow(color: .black.opacity(0.3), radius: isPressed ? 1 : 3, x: 0, y: isPressed ? 1 : 2)
            )
            .scaleEffect(isPressed ? 0.96 : 1.0)
            .animation(.easeOut(duration: 0.08), value: isPressed)
    }

    func classicRedButton(isPressed: Bool = false) -> some View {
        self
            .font(.system(size: 17, weight: .semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isPressed ? Gradients2009.redButton.reversed() : Gradients2009.redButton)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.3), Color.clear],
                                    startPoint: .top, endPoint: .center
                                )
                            )
                            .padding(1)
                            .mask(RoundedRectangle(cornerRadius: 10).stroke(lineWidth: 1))
                    )
                    .shadow(color: .classicRedGlow, radius: isPressed ? 2 : 6, x: 0, y: 0)
                    .shadow(color: .black.opacity(0.3), radius: isPressed ? 1 : 3, x: 0, y: isPressed ? 1 : 2)
            )
            .scaleEffect(isPressed ? 0.96 : 1.0)
            .animation(.easeOut(duration: 0.08), value: isPressed)
    }
}

// MARK: - Button Tint Variants

enum ButtonTint {
    case silver, dark, blue, red

    func gradient(isPressed: Bool) -> AnyShapeStyle {
        switch self {
        case .silver:
            return AnyShapeStyle(isPressed ? Gradients2009.glossyButtonPressed : Gradients2009.glossyButton)
        case .dark:
            return AnyShapeStyle(LinearGradient(
                colors: isPressed ?
                    [Color(red: 0.2, green: 0.2, blue: 0.22), Color(red: 0.35, green: 0.35, blue: 0.37)] :
                    [Color(red: 0.55, green: 0.55, blue: 0.58), Color(red: 0.35, green: 0.35, blue: 0.37), Color(red: 0.2, green: 0.2, blue: 0.22)],
                startPoint: .top, endPoint: .bottom
            ))
        case .blue:
            return AnyShapeStyle(isPressed ? Gradients2009.blueButtonPressed : Gradients2009.blueButton)
        case .red:
            return AnyShapeStyle(isPressed ? Gradients2009.redButton.reversed() : Gradients2009.redButton)
        }
    }
}

// MARK: - 2009 Style Components

/// Classic iPhone OS navigation bar
struct NavigationBar2009<Title: View, Leading: View, Trailing: View>: View {
    let title: Title
    let leading: Leading
    let trailing: Trailing

    init(@ViewBuilder title: () -> Title,
         @ViewBuilder leading: () -> Leading = { EmptyView() },
         @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title()
        self.leading = leading()
        self.trailing = trailing()
    }

    var body: some View {
        HStack {
            leading
            Spacer()
            title
                .font(.system(size: 20, weight: .bold, design: .default))
                .foregroundColor(.textOnMetal)
                .shadow(color: .white.opacity(0.4), radius: 0, x: 0, y: 1)
            Spacer()
            trailing
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
        .brushedMetal()
        .overlay(
            // Bottom highlight line
            Rectangle()
                .fill(Color.white.opacity(0.3))
                .frame(height: 0.5),
            alignment: .bottom
        )
        .overlay(
            // Top shadow
            Rectangle()
                .fill(Color.black.opacity(0.1))
                .frame(height: 1),
            alignment: .top
        )
    }
}

/// Rounded leather panel (like Settings groups)
struct LeatherPanel<Content: View>: View {
    let content: Content
    let stitchEdges: Edge.Set

    init(stitchEdges: Edge.Set = .all, @ViewBuilder content: () -> Content) {
        self.content = content()
        self.stitchEdges = stitchEdges
    }

    var body: some View {
        content
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Gradients2009.leatherBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.black.opacity(0.4), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.5), radius: 8, x: 0, y: 4)
            )
            .modifier(LeatherTexture(intensity: 0.8))
            .stitched(stitchEdges)
    }
}

/// Glossy table cell (like Settings rows)
struct GlossyCell<Content: View>: View {
    let content: Content
    let action: (() -> Void)?
    @State private var isPressed = false

    init(action: (() -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.content = content()
        self.action = action
    }

    var body: some View {
        Button(action: { action?() }) {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
        }
        .buttonStyle(PlainButtonStyle())
        .background(
            RoundedRectangle(cornerRadius: 0)
                .fill(isPressed ? Color.classicBlue.opacity(0.3) : Color.clear)
                .overlay(
                    // Subtle gloss top
                    LinearGradient(
                        colors: [Color.white.opacity(0.1), Color.clear],
                        startPoint: .top, endPoint: .bottom
                    )
                )
        )
        .contentShape(Rectangle())
        .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity,
                            pressing: { pressing in isPressed = pressing },
                            perform: {})
        .overlay(
            // Bottom separator
            Rectangle()
                .fill(Color.black.opacity(0.15))
                .frame(height: 0.5),
            alignment: .bottom
        )
    }
}

/// Icon grid item with 2009 style
struct IconGridItem: View {
    let name: String
    let image: Image?
    let isSelected: Bool
    let action: () -> Void

    @State private var isPressed = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18)
                        .fill(Gradients2009.glossyButton)
                        .frame(width: 80, height: 80)
                        .overlay(
                            RoundedRectangle(cornerRadius: 18)
                                .stroke(Color.white.opacity(0.3), lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.3), radius: isPressed ? 1 : 4, x: 0, y: isPressed ? 1 : 2)

                    if let image = image {
                        image
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 52, height: 52)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    } else {
                        Image(systemName: "square.grid.2x2")
                            .font(.system(size: 28, weight: .medium))
                            .foregroundColor(.textOnMetal.opacity(0.5))
                    }

                    if isSelected {
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(.classicBlue, lineWidth: 3)
                            .shadow(color: .classicBlueGlow, radius: 4)
                    }
                }
                .scaleEffect(isPressed ? 0.92 : 1.0)

                Text(name)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.textOnLeather)
                    .lineLimit(1)
                    .frame(width: 88)
            }
        }
        .buttonStyle(PlainButtonStyle())
        .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity,
                            pressing: { pressing in isPressed = pressing },
                            perform: {})
        .animation(.easeOut(duration: 0.08), value: isPressed)
    }
}

/// Progress bar with 2009 blue gloss
struct ProgressBar2009: View {
    let progress: Double // 0-1

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.black.opacity(0.3))
                    .frame(height: 10)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
                    )

                RoundedRectangle(cornerRadius: 6)
                    .fill(Gradients2009.blueButton)
                    .frame(width: geo.size.width * progress, height: 10)
                    .overlay(
                        LinearGradient(
                            colors: [Color.white.opacity(0.4), Color.clear],
                            startPoint: .top, endPoint: .bottom
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    )
                    .shadow(color: .classicBlueGlow, radius: 3)
                    .animation(.easeOut(duration: 0.3), value: progress)
            }
        }
        .frame(height: 10)
    }
}

/// Classic activity indicator (spinning gear/radial)
struct ActivityIndicator2009: View {
    @State private var rotation = 0.0
    let size: CGFloat

    init(size: CGFloat = 24) { self.size = size }

    var body: some View {
        Circle()
            .trim(from: 0, to: 0.7)
            .stroke(
                AngularGradient(
                    colors: [.classicBlue, .classicBlue.opacity(0.2)],
                    center: .center
                ),
                style: StrokeStyle(lineWidth: 3, lineCap: .round)
            )
            .frame(width: size, height: size)
            .rotationEffect(.degrees(rotation))
            .onAppear {
                withAnimation(.linear(duration: 1).repeatForever(autoreverses: false)) {
                    rotation = 360
                }
            }
    }
}

/// Alert/dialog with 2009 style
struct Alert2009<Content: View>: View {
    let title: String
    let message: String?
    let content: Content
    let primaryButton: (String, () -> Void)?
    let secondaryButton: (String, () -> Void)?

    init(title: String, message: String? = nil,
         @ViewBuilder content: () -> Content = { EmptyView() },
         primaryButton: (String, () -> Void)? = nil,
         secondaryButton: (String, () -> Void)? = nil) {
        self.title = title
        self.message = message
        self.content = content()
        self.primaryButton = primaryButton
        self.secondaryButton = secondaryButton
    }

    var body: some View {
        VStack(spacing: 0) {
            // Title bar
            Text(title)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.textOnMetal)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .brushedMetal()

            // Content
            VStack(spacing: 16) {
                if let message = message {
                    Text(message)
                        .font(.system(size: 15))
                        .foregroundColor(.textOnLeather)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                }

                content
                    .padding(.horizontal, 20)

                // Buttons
                HStack(spacing: 10) {
                    if let secondary = secondaryButton {
                        Button(action: secondary.1) {
                            Text(secondary.0)
                                .font(.system(size: 17, weight: .semibold))
                        }
                        .classicBlueButton()
                    }

                    if let primary = primaryButton {
                        Button(action: primary.1) {
                            Text(primary.0)
                                .font(.system(size: 17, weight: .bold))
                        }
                        .classicBlueButton()
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
            .padding(.top, 16)
            .frame(maxWidth: .infinity)
            .leatherBackground()
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.6), radius: 20, x: 0, y: 10)
        .padding(40)
    }
}