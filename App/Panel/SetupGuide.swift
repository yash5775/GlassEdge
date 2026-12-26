import SwiftUI

/// The two things to do before GlassEdge works. It goes away after the first slide.
struct SetupGuide: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            step(
                1, "Allow Accessibility",
                "GlassEdge presses the volume and brightness keys for you. macOS asks for your permission first.",
                isDone: model.hasAccess, isNext: !model.hasAccess
            )
            if !model.hasAccess {
                Button(model.hasAskedForAccess ? "Open System Settings" : "Continue", action: model.requestAccess)
                    .buttonStyle(.borderedProminent)
                    .padding(.leading, 34)
            }
            step(
                2, "Slide the right edge", "\(model.settings.slidesWithTwoFingers ? "Two fingers" : "One finger"), along the very edge of the trackpad. Up is louder.",
                isDone: false, isNext: model.hasAccess
            )
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surface()
    }

    private func step(_ number: Int, _ title: String, _ detail: String, isDone: Bool, isNext: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "\(number).circle.fill")
                .font(.system(size: 20))
                .foregroundStyle(isNext ? Color.accentColor : .detail)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.medium)
                if !isDone {
                    Text(detail).font(.subheadline).foregroundStyle(Color.detail).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title). \(isDone ? "Done" : detail)")
    }
}
