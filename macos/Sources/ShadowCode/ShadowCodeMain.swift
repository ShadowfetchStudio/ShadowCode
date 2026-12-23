import ShadowCodeApp
import ShadowCodeKit
import SwiftUI

/// The program's entry point. A start that must not happen (see `AppPaths.standard`) ends
/// here with one line, before SwiftUI and AppKit exist.
@main
enum ShadowCodeLauncher {
    @MainActor static func main() {
        AppBootstrap.checkStart()
        ShadowCodeApp.main()
    }
}

struct ShadowCodeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var launch: Result<AppModel, StartupFailure>

    init() {
#if SHADOWCODE_ROOM_PROBE
        _launch = State(initialValue: .success(RoomProbe.model()))
#else
        _launch = State(initialValue: AppBootstrap.makeModel())
#endif
    }

    var body: some Scene {
        Window("ShadowCode", id: "main") {
            switch launch {
            case .failure(let problem):
                StartupFailureView(problem)
            case .success(let model):
                RootView()
                    .environment(model)
                    .task {
                        delegate.model = model
                        AppearanceChoice.restore()
                        await model.start()
                        if let problem = model.startupFailure {
                            // A later bootstrap error must also remove workspace commands.
                            // The delegate retains the coordinator for an orderly shutdown.
                            launch = .failure(problem)
                        } else {
                            QuickChatSettings.apply(model: model)
                            MenuBarController.shared.update(model: model)
                        }
#if SHADOWCODE_ROOM_PROBE
                        await RoomProbe.run(model)
#endif
                    }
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
        .commands {
            if case .success(let model) = launch { ShadowCodeCommands(model: model) }
        }

        Settings {
            if case .success(let model) = launch { SettingsView().environment(model) }
            else { Text("Reopen your library before changing settings.").padding() }
        }

    }
}
