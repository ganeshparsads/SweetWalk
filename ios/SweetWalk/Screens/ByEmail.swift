import SweetWalkCore
import SweetWalkDesign
import SwiftUI

// Signing in with an email address, on two boards: the address, and then the code that went there. Nobody has a password here. What they do is up to `AccountBook`, and the address is in here for as long as the boards are up and nowhere else on this device.

/// Where the code should go.
struct AddressBoard: View {
    @Binding var typed: String
    let book: AccountBook, model: StallModel
    /// A code is there, or on its way.
    let sent: @MainActor (String) -> Void
    /// What they typed when they asked for a code and it wasn't an address. It says so until they change it.
    @State private var odd: String?
    var body: some View {
        Hoarding(least: 110) { SignText(lines: [say("BY"), say("EMAIL")], spoken: say("By email")) } panel: {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 14) {
                    PillField(label: say("Your email address"), example: say("Your email address"), text: $typed, takes: .email, goes: true, opens: typed.isEmpty, done: go)
                    if odd != nil, odd == typed { Text(model.words.isNoAddress).aside().bold() } else if let failed = book.failed { WentWrong(failed: failed, model: model) } else { Text(model.words.getsACode).sentence() }
                    Button(say("Send the code"), action: go).buttonStyle(PaintedButton()).disabled(typed.isBlank || book.underWay != nil)
                }
                .staysAboveTheKeyboard("address", while: typed, painted: typed)
                Text(model.words.addressStays).aside()
            }
        }
    }
    private func go() {
        guard let address = MailAddress.written(typed) else { odd = typed; AccessibilityNotification.Announcement(model.words.isNoAddress).post(); return }
        Task { if await book.sends(to: address) { sent(address) } }
    }
}

/// The six digits that went there. iOS reads them out of the message and offers them above the keyboard.
struct CodeBoard: View {
    let address: String, book: AccountBook, model: StallModel
    let done, another: @MainActor () -> Void
    @State private var code = ""
    var body: some View {
        Hoarding(least: 110) { SignText(lines: [say("CHECK"), say("YOUR EMAIL")], spoken: say("Check your email")) } panel: {
            VStack(alignment: .leading, spacing: 14) {
                Text(model.words.isOnItsWay(to: address)).sentence()
                VStack(alignment: .leading, spacing: 14) {
                    PillField(label: say("The code"), example: say("Six digits"), text: $code, takes: .code, goes: true, opens: true, done: go)
                    if let failed = book.failed { WentWrong(failed: failed, model: model) }
                    Button(say("Sign in"), action: go).buttonStyle(PaintedButton()).disabled(!MailAddress.isCode(code) || book.underWay != nil)
                }
                .staysAboveTheKeyboard("code", while: code, painted: code)
                VStack(spacing: 4) {
                    Button(say("Send another code")) { Task { code = ""; _ = await book.sends(to: address) } }.buttonStyle(PaintedButton(quiet: true)).disabled(book.justWritten == address || book.underWay != nil)
                    Button(say("Use another address"), action: another).buttonStyle(PlainButton()).disabled(book.underWay != nil)
                }
                Text(model.words.anotherAfter).aside()
            }
        }
        // Whatever else is copied along with it, only the digits count, and no more than there are.
        .onChange(of: code) { let digits = String(code.filter { ("0"..."9").contains($0) }.prefix(6)); if digits != code { code = digits } }
    }
    private func go() {
        guard MailAddress.isCode(code) else { return }
        Task { if await book.types(code, from: address) { done() } else if book.failed != nil { code = "" } }
    }
}
