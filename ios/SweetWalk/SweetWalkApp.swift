import SweetWalkCore
import SweetWalkDesign
import SwiftUI

@main struct SweetWalkApp: App {
    @State private var model = Self.start()
    @UIApplicationDelegateAdaptor private var nameTag: NameTag

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            Staged.root(model, ProcessInfo.processInfo.arguments)
            #else
            RootView(model: model)
            #endif
        }
        // While it's closed, iOS wakes it for this when it sees fit.
        .backgroundTask(.appRefresh(OnPhone.look)) { [model] in await model.lookByItself() }
    }
    /// A copy for trying things out can have one in memory, with `-health unasked`. A phone it's put on for a test isn't signed for the real one, and the question after a walk would never come up there.
    private static var health: (any Health)? {
        #if DEBUG
        if let book = Staged.health(ProcessInfo.processInfo.arguments) { return book }
        #endif
        return AppleHealth.mine
    }
    private static func start() -> StallModel {
        #if DEBUG
        if let staged = Staged.model(ProcessInfo.processInfo.arguments) { return staged }
        #endif
        let phone = OnPhone(), model = StallModel(vault: Vault(), portrait: Portrait(), phone: phone, health: health, shop: AppleShop.mine) { RealWorld(phone: phone, outside: Outside(print: $0)) }
        Listener.listen(for: model)
        Task { await Ringer.shared.getReady() }
        #if DEBUG
        #if targetEnvironment(simulator)
        Task { await phone.fillTheDay() }
        #endif
        if let wait = OnPhone.wakesItself { Task { let pocket = phone.linger(); defer { pocket.done() }; try? await Task.sleep(for: wait); await model.lookByItself() } }
        #endif
        return model
    }
}
