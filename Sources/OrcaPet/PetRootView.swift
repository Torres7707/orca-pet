import OrcaPetCore
import SwiftUI

struct PetRootView: View {
    @ObservedObject var model: PetModel

    var body: some View {
        CatView(mood: model.mood)
            .help(model.tooltip)
    }
}

extension PetModel {
    var tooltip: String {
        switch mood {
        case .napping: return "没有 agent 在等你 / No agents waiting"
        case .alert(let count): return "\(count) 个 agent 在等你 / \(count) waiting"
        case .offline: return "连不上 Orca / Can't reach Orca"
        }
    }
}
