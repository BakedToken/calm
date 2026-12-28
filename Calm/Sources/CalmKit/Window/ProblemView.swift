import SwiftUI

/// What's shown in place of a page that didn't open.
struct ProblemView: View {
    let problem: PageProblem
    /// The words to offer a search for, if any.
    let search: String?
    let retry: () -> Void
    let searchFor: (String) -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text(problem.title).font(.title2.weight(.semibold))
            Text(problem.detail).foregroundStyle(.secondary)
            HStack {
                Button("Try again", action: retry)
                if let search {
                    Button("Search for “\(search)”") { searchFor(search) }
                }
            }
        }
        .multilineTextAlignment(.center)
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
