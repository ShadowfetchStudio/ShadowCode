import ShadowCodeApp
import ShadowCodeKit
import SwiftUI

@main
struct ShadowCodeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model: AppModel

    init() {
#if SHADOWCODE_ROOM_PROBE
        let model = RoomProbe.model()
#else
        let model = AppBootstrap.makeModel()
#endif
        _model = State(initialValue: model)
    }

    var body: some Scene {
        Window("ShadowCode", id: "main") {
            RootView()
                .environment(model)
                .task {
                    delegate.model = model
                    AppearanceChoice.restore()
                    await model.start()
                    QuickChatSettings.apply(model: model)
                    MenuBarController.shared.update(model: model)
#if SHADOWCODE_ROOM_PROBE
                    await RoomProbe.run(model)
#endif
                }
        }
        .defaultSize(width: 1180, height: 760)
        .defaultWindowPlacement { _, context in
            // Never open larger than the screen it opens on (a known 2.x problem on small displays).
            let visible = context.defaultDisplay.visibleRect
            let size = CGSize(width: min(1180, visible.width * 0.9), height: min(760, visible.height * 0.9))
            return WindowPlacement(size: size)
        }
        .windowResizability(.contentMinSize)
        .commands { ShadowCodeCommands(model: model) }

        Settings {
            SettingsView().environment(model)
        }

    }
}
