import SwiftUI

// The one moment a Rectangle user is looking at this app and does not yet know
// their setup can come with them.
//
// The import button lives on the Shortcuts page, which is where it belongs and
// also where nobody goes first. Somebody arriving from Rectangle lands on Home,
// and nothing there said the button existed — so the offer comes to them, on
// the page they are already on, and only when there is actually a Rectangle
// setup on this Mac to take.
//
// Shown once. Taking it or turning it down both settle it for good, because an
// offer that returns every launch is an advert.

struct RectangleOffer: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(.homeRectangleTitle)
                    .font(.system(size: 14, weight: .medium))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                HelpButton(
                    subject: String(localized: .homeRectangleTitle), topics: [HelpTopic(text: .homeRectangleDetail)])
            }
            FlowLayout(spacing: 12) {
                Button(String(localized: .homeRectangleTake)) { model.actions?.importFromRectangle() }
                    .buttonStyle(.chip)
                Button(String(localized: .homeRectangleNotNow)) { model.actions?.dismissRectangleOffer() }
                    .buttonStyle(.homeLink)
                // The rest of the story: the URL scheme, and which keys are
                // deliberately not taken.
                Button(String(localized: .homeRectangleMore)) { model.selectedPage = "shortcuts" }
                    .buttonStyle(.homeLink)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .card()
    }
}
