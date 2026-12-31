#if DEBUG
import SweetWalkCore
import SwiftUI

/// What comes up in place of Apple's browser on a staged board: where it would have gone, and the way back. It never opens anything.
struct StandInPage: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Button { dismiss() } label: { Text("Done").frame(minWidth: 60, minHeight: 48).contentShape(.rect) }
            Text(url.absoluteString).font(.headline)
            Spacer()
        }
        .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(.white).foregroundStyle(.black)
    }
    /// The one in place of Square's. It can be paid on, and its time can run out. After that nothing here closes it: the app does.
    @MainActor static func pay(on page: Checkout, says: @escaping @MainActor (RunnerPay.State) -> Void) async {
        await Outside.visit { close in let sheet = UIHostingController(rootView: StandInTill(page: page, says: says, close: close)); sheet.modalPresentationStyle = .fullScreen; return sheet }
    }
    /// The one in place of the phone's own: the number, and the words if it's a message. Only "Send" sends it.
    @MainActor static func ask(at page: Page, _ words: String) async -> Bool {
        var isSent = false
        await Outside.visit { close in let sheet = UIHostingController(rootView: StandInDialer(page: page, words: words) { isSent = $0; close() }); sheet.modalPresentationStyle = .fullScreen; return sheet }
        return isSent
    }
    @MainActor static func open(_ url: URL) { let sheet = UIHostingController(rootView: StandInPage(url: url)); sheet.modalPresentationStyle = .fullScreen; Outside.lay(sheet) }
}

struct StandInDialer: View {
    let page: Page, words: String, ends: @MainActor (Bool) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Button { ends(!page.isText) } label: { Text(verbatim: page.isText ? "Cancel" : "Hang up").frame(minWidth: 60, minHeight: 48).contentShape(.rect) }
            Text(page.url.absoluteString).font(.headline)
            if page.isText { Text(words); Button { ends(true) } label: { Text(verbatim: "Send").frame(minWidth: 60, minHeight: 48).contentShape(.rect) } }
            Spacer()
        }
        .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(.white).foregroundStyle(.black)
    }
}

struct StandInTill: View {
    let page: Checkout
    let says: @MainActor (RunnerPay.State) -> Void, close: @MainActor () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Button { close() } label: { Text(verbatim: "Done").frame(minWidth: 60, minHeight: 48).contentShape(.rect) }
            Text(page.url.absoluteString).font(.headline)
            Button { says(.paid) } label: { Text(verbatim: "Pay").frame(minWidth: 60, minHeight: 48).contentShape(.rect) }
            Button { says(.late) } label: { Text(verbatim: "Expire").frame(minWidth: 60, minHeight: 48).contentShape(.rect) }
            Spacer()
        }
        .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(.white).foregroundStyle(.black)
    }
}

/// What comes up in place of a sheet of Apple's: what it was asked for, and its two ways out.
struct StandInSheet: View {
    let title, text, yes: String
    let say: @MainActor (Bool) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Button { say(false) } label: { Text(verbatim: "Cancel").frame(minWidth: 60, minHeight: 48).contentShape(.rect) }
                Spacer()
                Button { say(true) } label: { Text(verbatim: yes).frame(minWidth: 60, minHeight: 48).contentShape(.rect) }
            }
            Text(title).font(.headline)
            Text(text)
            Spacer()
        }
        .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(.white).foregroundStyle(.black)
    }
    @MainActor static func offer(_ title: String, _ text: String, yes: String) async -> Bool {
        await withCheckedContinuation { answer in
            weak var up: UIViewController?
            let sheet = UIHostingController(rootView: StandInSheet(title: title, text: text, yes: yes) { did in up?.dismiss(animated: true); answer.resume(returning: did) })
            up = sheet; sheet.modalPresentationStyle = .fullScreen; Outside.lay(sheet)
        }
    }
}
/// The one for the calendar, with what it would be filled in with. Nobody's calendar is opened.
enum StandInEvent { @MainActor static func offer(_ entry: Entry) async -> Bool { await StandInSheet.offer(entry.title, [entry.place, entry.note].joined(separator: "\n"), yes: "Add") } }
#endif
