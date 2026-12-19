import SwiftUI

@main
@MainActor
struct NetworkSpeedApplication: App {
    private var modelState = State(wrappedValue: NetworkSpeedModel())
    private var model: NetworkSpeedModel { modelState.wrappedValue }

    var body: some Scene {
        MenuBarExtra {
            DetailView(model: model)
                .onAppear {
                    model.loginItemManager.refresh()
                    model.start()
                }
        } label: {
            MenuBarLabel(model: model)
                .task { model.start() }
        }
        .menuBarExtraStyle(.menu)
    }
}
