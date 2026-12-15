import OrcaPetCore
import SwiftUI

struct PetRootView: View {
    @ObservedObject var model: PetModel

    var body: some View {
        CatView(mood: model.mood, frameInterval: model.frameInterval)
            .help(model.mood.statusText)
    }
}
