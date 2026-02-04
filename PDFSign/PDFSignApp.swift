//
//  PDFSignApp.swift
//  PDFSign
//
//  PDF 서명 및 주석 앱 - 일회성 결제, 구독 없음
//

import SwiftUI

@main
struct PDFSignApp: App {
    @StateObject private var pdfManager = PDFManager()
    @StateObject private var signatureManager = SignatureManager()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(pdfManager)
                .environmentObject(signatureManager)
        }
    }
}
