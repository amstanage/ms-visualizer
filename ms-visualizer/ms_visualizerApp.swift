//
//  ms_visualizerApp.swift
//  ms-visualizer
//
//  Created by Alex Stanage on 3/13/26.
//

import SwiftUI

@main
struct ms_visualizerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 500, minHeight: 250)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 800, height: 400)
    }
}
