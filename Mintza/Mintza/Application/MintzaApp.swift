//
//  MintzaApp.swift
//  Mintza
//
//  Created by etudiant on 23/10/2026.
//

import SwiftUI
import GoogleSignIn

@main
struct MintzaApp: App {

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { GIDSignIn.sharedInstance.handle($0) }
        }
    }
}
