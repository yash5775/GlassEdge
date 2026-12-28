import SwiftUI

/// The two things to do before GlassEdge works. It goes away after the first slide.
struct SetupGuide: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            step(
                1, Access.isAddedByHand ? "Let GlassEdge control your Mac" : "Allow Accessibility",
                Access.isAddedByHand
                    ? "It presses the volume and brightness keys for you and moves windows."
                    : "GlassEdge presses the volume and brightness keys for you. macOS asks for your permission first.",
                isDone: model.hasAccess, isNext: !model.hasAccess
            )
            if !model.hasAccess {
                VStack(alignment: .leading, spacing: 10) {
                    Button(
                        model.hasAskedForAccess || Access.isAddedByHand ? "Open System Settings" : "Continue",
                        action: model.requestAccess
                    )
                    .buttonStyle(.borderedProminent)
                    if Access.isAddedByHand { addingByHand }
                }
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

    /// macOS offers two buttons, and the one it suggests isn't enough for GlassEdge.
    private var addingByHand: some View {
        VStack(alignment: .leading, spacing: 6) {
            if model.access == .someApps {
                Text("GlassEdge may only control a few apps now. Select it in the list and click **−** to start again.")
            }
            Text("There, click **+** and choose GlassEdge.")
            Text("Then click **Override System Protections**. “Choose Apps” isn’t enough.")
            Text("macOS shows all that an app with this access could do. GlassEdge uses it only for your slides, swipes and shortcuts.")
                .foregroundStyle(Color.detail)
        }
        .font(.subheadline)
        .fixedSize(horizontal: false, vertical: true)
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
